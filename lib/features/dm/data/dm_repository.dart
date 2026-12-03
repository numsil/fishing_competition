import 'dart:async';

import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../auth/data/auth_repository.dart';

part 'dm_repository.g.dart';

/// 매물 카드 딥링크 마커. 메시지 본문에 심고 채팅 버블에서 카드로 렌더한다.
/// 리그 초대 링크(`https://nakstar.app/league/{id}`)와 동일 계열 포맷.
String marketItemLink(String itemId) => 'https://nakstar.app/market/$itemId';

/// 차단된 사용자에게 DM 시도 시 던지는 예외. UI 에서 친절한 메시지로 변환.
class DmBlockedException implements Exception {
  const DmBlockedException();
  @override
  String toString() => '차단한 사용자에게는 메시지를 보낼 수 없습니다';
}

class DmConversation {
  final String id;
  final String otherUserId;
  final String otherUsername;
  final String? otherAvatarUrl;
  final String? lastMessage;
  final DateTime lastMessageAt;
  final bool hasUnread;

  DmConversation({
    required this.id,
    required this.otherUserId,
    required this.otherUsername,
    this.otherAvatarUrl,
    this.lastMessage,
    required this.lastMessageAt,
    required this.hasUnread,
  });
}

class DmMessage {
  final String id;
  final String conversationId;
  final String senderId;
  final String content;
  final bool isRead;
  final DateTime createdAt;

  DmMessage({
    required this.id,
    required this.conversationId,
    required this.senderId,
    required this.content,
    required this.isRead,
    required this.createdAt,
  });

  factory DmMessage.fromJson(Map<String, dynamic> json) {
    return DmMessage(
      id: json['id'] as String,
      conversationId: json['conversation_id'] as String,
      senderId: json['sender_id'] as String,
      content: json['content'] as String,
      isRead: json['is_read'] as bool? ?? false,
      createdAt: DateTime.parse(json['created_at'] as String).toLocal(),
    );
  }
}

/// 두 묶음의 메시지를 시간순으로 합친다. 같은 id 는 하나만 남는다.
///
/// 구독과 조회가 동시에 돌기 때문에 **realtime 으로 온 새 메시지가 조회
/// 결과보다 먼저 도착할 수 있다.** 받은 순서대로 뒤에 붙이면 새 메시지가
/// 옛 메시지보다 위에 박힌다.
///
/// 시각이 같을 때는 id 로 순서를 고정한다 — 다시 읽어올 때마다 순서가
/// 뒤바뀌면 화면이 들썩인다.
List<DmMessage> mergedByTime(
  Iterable<DmMessage> a,
  Iterable<DmMessage> b,
) {
  final byId = <String, DmMessage>{};
  for (final m in a) {
    byId[m.id] = m;
  }
  for (final m in b) {
    byId[m.id] = m;
  }
  final out = byId.values.toList()
    ..sort((x, y) {
      final t = x.createdAt.compareTo(y.createdAt);
      return t != 0 ? t : x.id.compareTo(y.id);
    });
  return out;
}

/// 가진 메시지 중 가장 최근 시각. 하나도 없으면 null.
///
/// 재접속해서 다시 읽어올 때 **이 시각 뒤만** 읽는다. 대화 전체를 매번
/// 다시 내려받으면 egress 가 낭비된다.
DateTime? newestCreatedAt(Iterable<DmMessage> messages) {
  DateTime? newest;
  for (final m in messages) {
    if (newest == null || m.createdAt.isAfter(newest)) newest = m.createdAt;
  }
  return newest;
}

/// DM 채팅방에 문의 매물 컨텍스트를 실어 보내기 위한 표시용 값 객체.
/// marketplace 모델에 의존하지 않도록 원시값(문자열)만 담는다.
class DmPendingItem {
  final String itemId;
  final String title;
  final String priceLabel;
  final String? thumbnailUrl;
  const DmPendingItem({
    required this.itemId,
    required this.title,
    required this.priceLabel,
    this.thumbnailUrl,
  });
}

/// /dm/chat 라우트 extra: 대화방 + (선택) 문의 대기 매물.
/// pendingItem이 있으면 채팅방 입력창 위에 매물 미리보기 바를 띄운다.
class DmChatArgs {
  final DmConversation conversation;
  final DmPendingItem? pendingItem;
  const DmChatArgs({required this.conversation, this.pendingItem});
}

class DmRepository {
  final SupabaseClient _supabase;

  DmRepository(this._supabase);

  String? get _myId => _supabase.auth.currentUser?.id;

  Future<List<DmConversation>> getConversations() async {
    final myId = _myId;
    if (myId == null) return [];

    // 차단한 사용자와의 대화는 목록에서 숨김
    final blockedIds = await AuthRepository(_supabase).getBlockedUserIds();
    final blockedSet = blockedIds.toSet();

    final data = await _supabase
        .from('conversations')
        .select(
          'id, user1_id, user2_id, last_message, last_message_at, '
          'unread_count_user1, unread_count_user2, '
          'user1_hidden_at, user2_hidden_at, '
          'user1:users!user1_id(id, username, avatar_url), '
          'user2:users!user2_id(id, username, avatar_url)',
        )
        .or('user1_id.eq.$myId,user2_id.eq.$myId')
        .order('last_message_at', ascending: false);

    final conversations = <DmConversation>[];
    for (final row in data as List) {
      final isUser1 = (row['user1_id'] as String) == myId;

      final hiddenAtStr = isUser1
          ? row['user1_hidden_at'] as String?
          : row['user2_hidden_at'] as String?;
      final lastMessageAt = DateTime.parse(row['last_message_at'] as String).toLocal();
      if (hiddenAtStr != null) {
        final hiddenAt = DateTime.parse(hiddenAtStr).toLocal();
        if (!lastMessageAt.isAfter(hiddenAt)) continue;
      }

      final otherUserId =
          isUser1 ? row['user2_id'] as String : row['user1_id'] as String;

      // 차단한 사용자와의 대화 숨김
      if (blockedSet.contains(otherUserId)) continue;

      final otherUser =
          (isUser1 ? row['user2'] : row['user1']) as Map<String, dynamic>?;
      if (otherUser == null) continue;

      final unreadCount = isUser1
          ? row['unread_count_user1'] as int
          : row['unread_count_user2'] as int;

      conversations.add(DmConversation(
        id: row['id'] as String,
        otherUserId: otherUserId,
        otherUsername: otherUser['username'] as String,
        otherAvatarUrl: otherUser['avatar_url'] as String?,
        lastMessage: row['last_message'] as String?,
        lastMessageAt: lastMessageAt,
        hasUnread: unreadCount > 0,
      ));
    }
    return conversations;
  }

  /// 두 유저 사이의 대화방 ID를 반환 (없으면 생성)
  /// user1_id < user2_id 순으로 항상 정렬해서 저장.
  /// 차단한 사용자에 대해서는 [DmBlockedException] 던짐.
  Future<String> getOrCreateConversation(String otherUserId) async {
    final myId = _myId;
    if (myId == null) throw Exception('로그인이 필요합니다');

    final blockedIds = await AuthRepository(_supabase).getBlockedUserIds();
    if (blockedIds.contains(otherUserId)) {
      throw const DmBlockedException();
    }

    final ids = [myId, otherUserId]..sort();
    final user1Id = ids[0];
    final user2Id = ids[1];

    final existing = await _supabase
        .from('conversations')
        .select('id')
        .eq('user1_id', user1Id)
        .eq('user2_id', user2Id)
        .maybeSingle();

    if (existing != null) return existing['id'] as String;

    final result = await _supabase
        .from('conversations')
        .insert({'user1_id': user1Id, 'user2_id': user2Id})
        .select('id')
        .single();

    return result['id'] as String;
  }

  // 초기 fetch + postgres_changes INSERT만 수신 → 전체 재전송 없음
  /// 대화의 메시지를 시간순으로 흘려보낸다.
  ///
  /// **두 번 읽는다: 바로 한 번, 구독이 붙은 뒤 또 한 번.**
  ///
  /// 전에는 `.subscribe()` 바로 뒤에 한 번만 읽었다. 그런데
  /// `.subscribe()` 는 완료를 기다리지 않고, Realtime 은 구독자가 없으면
  /// 스트림을 아예 끄고 다시 켜는 데 3초쯤 걸린다 (realtime 로그:
  /// "Stopping Postgres Changes streaming … no active subscriptions").
  /// 그 사이에 들어온 메시지는 조회에도 안 잡히고 (이미 끝났고) 구독에도
  /// 안 잡혀서 (아직 안 붙었고) 화면을 다시 열기 전까지 사라졌다.
  ///
  /// 그래서 구독이 붙은 뒤에 한 번 더 읽어 그 틈을 덮는다. 첫 조회를
  /// 구독 뒤로 **미루지는** 않는다 — 그러면 Realtime 이 식었을 때 빈
  /// 화면을 3초 봐야 한다.
  ///
  /// 재접속할 때도 같은 콜백이 다시 오므로, 백그라운드에 있던 동안 온
  /// 메시지를 자동으로 따라잡는다. 두 번째 이후의 조회는 **가진 것 뒤만**
  /// 읽는다 — 대화 전체를 매번 다시 내려받으면 egress 가 낭비된다.
  Stream<List<DmMessage>> streamMessages(String conversationId) {
    final controller = StreamController<List<DmMessage>>();
    var messages = <DmMessage>[];

    void publish(Iterable<DmMessage> incoming) {
      messages = mergedByTime(messages, incoming);
      if (!controller.isClosed) controller.add(List.of(messages));
    }

    Future<void> fetch() async {
      try {
        final since = newestCreatedAt(messages);
        var q = _supabase
            .from('messages')
            .select(
                'id, conversation_id, sender_id, content, is_read, created_at')
            .eq('conversation_id', conversationId);
        if (since != null) {
          // 같은 시각의 메시지를 놓치지 않으려고 경계를 포함한다.
          // 겹쳐 받아도 mergedByTime 이 중복을 지운다.
          q = q.gte('created_at', since.toUtc().toIso8601String());
        }
        final data = await q.order('created_at', ascending: true);
        publish((data as List)
            .map((e) => DmMessage.fromJson(e as Map<String, dynamic>)));
      } catch (e) {
        // 처음 읽기가 실패하면 보여줄 게 없으니 알린다. 따라잡기가 실패한
        // 것이면 이미 보여준 목록을 지우지 않는다 — 다음 재접속이나 새
        // 메시지에 다시 맞춰진다.
        if (messages.isEmpty && !controller.isClosed) controller.addError(e);
      }
    }

    final channel = _supabase
        .channel('messages_$conversationId')
        .onPostgresChanges(
          event: PostgresChangeEvent.insert,
          schema: 'public',
          table: 'messages',
          filter: PostgresChangeFilter(
            type: PostgresChangeFilterType.eq,
            column: 'conversation_id',
            value: conversationId,
          ),
          callback: (payload) {
            try {
              publish([DmMessage.fromJson(payload.newRecord)]);
            } catch (_) {}
          },
        )
        .subscribe((status, _) {
          if (status == RealtimeSubscribeStatus.subscribed) fetch();
        });

    fetch();

    controller.onCancel = () {
      _supabase.removeChannel(channel);
    };

    return controller.stream;
  }

  Future<DmMessage> sendMessage(String conversationId, String content) async {
    final myId = _myId;
    if (myId == null) throw Exception('로그인이 필요합니다');

    // 차단 체크: 대화 상대가 차단 목록에 있으면 차단 (차단 후 기존 대화창에서
    // 메시지 보내려는 케이스 차단).
    final convRow = await _supabase
        .from('conversations')
        .select('user1_id, user2_id')
        .eq('id', conversationId)
        .maybeSingle();
    if (convRow != null) {
      final otherId = (convRow['user1_id'] as String) == myId
          ? convRow['user2_id'] as String
          : convRow['user1_id'] as String;
      final blockedIds = await AuthRepository(_supabase).getBlockedUserIds();
      if (blockedIds.contains(otherId)) {
        throw const DmBlockedException();
      }
    }

    final row = await _supabase
        .from('messages')
        .insert({
          'conversation_id': conversationId,
          'sender_id': myId,
          'content': content,
        })
        .select('id, conversation_id, sender_id, content, is_read, created_at')
        .single();

    await _supabase.rpc('on_dm_sent', params: {
      'p_conv_id': conversationId,
      'p_sender_id': myId,
      'p_content': content,
    });

    return DmMessage.fromJson(row);
  }

  /// 매물 문의 카드를 메시지로 전송. content엔 마커 URL을 넣어 채팅 버블이 카드로
  /// 렌더하고, 목록 미리보기(last_message)엔 raw URL 대신 친화 텍스트('📦 제목')를 넣는다.
  Future<DmMessage> sendItemCard(
    String conversationId, {
    required String itemId,
    required String title,
  }) async {
    final myId = _myId;
    if (myId == null) throw Exception('로그인이 필요합니다');

    // 차단 체크(sendMessage와 동일 규칙): 카드 전송이 차단을 우회하지 않도록.
    final convRow = await _supabase
        .from('conversations')
        .select('user1_id, user2_id')
        .eq('id', conversationId)
        .maybeSingle();
    if (convRow != null) {
      final otherId = (convRow['user1_id'] as String) == myId
          ? convRow['user2_id'] as String
          : convRow['user1_id'] as String;
      final blockedIds = await AuthRepository(_supabase).getBlockedUserIds();
      if (blockedIds.contains(otherId)) {
        throw const DmBlockedException();
      }
    }

    final content = marketItemLink(itemId);
    final row = await _supabase
        .from('messages')
        .insert({
          'conversation_id': conversationId,
          'sender_id': myId,
          'content': content,
        })
        .select('id, conversation_id, sender_id, content, is_read, created_at')
        .single();

    // 목록 미리보기는 마커 URL이 아니라 친화 텍스트로 저장.
    await _supabase.rpc('on_dm_sent', params: {
      'p_conv_id': conversationId,
      'p_sender_id': myId,
      'p_content': '📦 $title',
    });

    return DmMessage.fromJson(row);
  }

  Future<void> markAsRead(String conversationId) async {
    final myId = _myId;
    if (myId == null) return;

    await _supabase
        .from('messages')
        .update({'is_read': true})
        .eq('conversation_id', conversationId)
        .neq('sender_id', myId)
        .eq('is_read', false);

    await _supabase.rpc('on_dm_read', params: {
      'p_conv_id': conversationId,
      'p_reader_id': myId,
    });
  }

  Future<void> hideConversation(String conversationId) async {
    final myId = _myId;
    if (myId == null) return;

    await _supabase.rpc('hide_conversation', params: {
      'p_conv_id': conversationId,
      'p_user_id': myId,
    });
  }
}

@riverpod
DmRepository dmRepository(DmRepositoryRef ref) {
  return DmRepository(Supabase.instance.client);
}

// Future → Stream: conversations 테이블 UPDATE 수신으로 목록 자동 갱신
@riverpod
Stream<List<DmConversation>> dmConversations(DmConversationsRef ref) {
  final myId = Supabase.instance.client.auth.currentUser?.id;
  if (myId == null) return Stream.value([]);

  final controller = StreamController<List<DmConversation>>.broadcast();
  final repo = ref.read(dmRepositoryProvider);

  Future<void> fetch() async {
    try {
      final convs = await repo.getConversations();
      if (!controller.isClosed) controller.add(convs);
    } catch (e) {
      if (!controller.isClosed) controller.addError(e);
    }
  }

  fetch();

  final channel = Supabase.instance.client
      .channel('conversations_list_$myId')
      .onPostgresChanges(
        event: PostgresChangeEvent.update,
        schema: 'public',
        table: 'conversations',
        callback: (payload) {
          final row = payload.newRecord;
          final u1 = row['user1_id'] as String?;
          final u2 = row['user2_id'] as String?;
          // 내가 포함된 대화방 업데이트만 처리
          if (u1 != myId && u2 != myId) return;
          fetch();
        },
      )
      .subscribe();

  ref.onDispose(() {
    controller.close();
    Supabase.instance.client.removeChannel(channel);
  });

  return controller.stream;
}

@riverpod
Stream<List<DmMessage>> dmMessages(DmMessagesRef ref, String conversationId) {
  return ref.watch(dmRepositoryProvider).streamMessages(conversationId);
}

// conversations UPDATE 이벤트 수신 시 payload로 내 대화방인지 먼저 확인 후 쿼리
// 쿼리 2개 → 1개(OR 조건)로 통합
@riverpod
Stream<bool> hasUnreadDms(HasUnreadDmsRef ref) {
  final myId = Supabase.instance.client.auth.currentUser?.id;
  if (myId == null) return Stream.value(false);

  final controller = StreamController<bool>.broadcast();

  Future<void> check() async {
    try {
      final supabase = Supabase.instance.client;
      final rows = await supabase
          .from('conversations')
          .select('user1_id, unread_count_user1, unread_count_user2')
          .or('user1_id.eq.$myId,user2_id.eq.$myId');
      final hasUnread = (rows as List).any((row) {
        final isUser1 = (row['user1_id'] as String) == myId;
        final count = isUser1
            ? (row['unread_count_user1'] as int? ?? 0)
            : (row['unread_count_user2'] as int? ?? 0);
        return count > 0;
      });
      if (!controller.isClosed) controller.add(hasUnread);
    } catch (_) {
      if (!controller.isClosed) controller.add(false);
    }
  }

  check();

  final channel = Supabase.instance.client
      .channel('unread_badge_$myId')
      .onPostgresChanges(
        event: PostgresChangeEvent.update,
        schema: 'public',
        table: 'conversations',
        callback: (payload) {
          final row = payload.newRecord;
          final u1 = row['user1_id'] as String?;
          final u2 = row['user2_id'] as String?;
          // 내가 포함된 대화방 변경만 처리
          if (u1 != myId && u2 != myId) return;
          check();
        },
      )
      .subscribe();

  ref.onDispose(() {
    controller.close();
    Supabase.instance.client.removeChannel(channel);
  });

  return controller.stream;
}
