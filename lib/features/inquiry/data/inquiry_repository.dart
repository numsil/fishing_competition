import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/constants/app_constants.dart';

part 'inquiry_repository.g.dart';

/// 운영자용 문의함.
///
/// 문의는 시드 관리자 계정으로 모이고, 운영자 본인 계정(`role = 'admin'`)은
/// 그 대화의 **참가자가 아니다.** conversations/messages 의 RLS 는
/// user1_id/user2_id 만 통과시키므로 평소 쪽지 경로로는 아예 보이지 않는다.
/// 그래서 전부 SECURITY DEFINER RPC 를 거친다.
///
/// 답장은 `NAKSTAR 관리자` 이름으로 나간다 — 사용자에게는 창구가 하나다.
class InquiryRepository {
  InquiryRepository(this._supabase);
  final SupabaseClient _supabase;

  Future<List<InquiryThread>> getThreads() async {
    final res = await _supabase.rpc('admin_inquiry_list');
    return (res as List).map((e) => InquiryThread.fromJson(e)).toList();
  }

  /// 메시지를 가져오면서 **읽음 처리까지** 한다. 서버가 한 번에 하므로
  /// 호출부가 읽음 처리를 잊을 수 없다 — 어드민 웹이 그걸 잊고 있었다.
  Future<List<InquiryMessage>> getMessages(String conversationId) async {
    final res = await _supabase
        .rpc('admin_inquiry_messages', params: {'p_conv_id': conversationId});
    return (res as List).map((e) => InquiryMessage.fromJson(e)).toList();
  }

  /// 메시지 저장과 대화방 갱신이 서버에서 한 트랜잭션이다. 중간에 끊겨
  /// 고아 메시지가 남는 상태가 존재할 수 없다.
  Future<void> reply(String conversationId, String content) async {
    await _supabase.rpc('admin_inquiry_reply', params: {
      'p_conv_id': conversationId,
      'p_content': content,
    });
  }
}

class InquiryThread {
  const InquiryThread({
    required this.conversationId,
    required this.userId,
    required this.username,
    this.avatarUrl,
    this.lastMessage,
    this.lastMessageAt,
    required this.unreadCount,
  });

  final String conversationId;
  final String userId;
  final String username;
  final String? avatarUrl;
  final String? lastMessage;
  final DateTime? lastMessageAt;
  final int unreadCount;

  bool get hasUnread => unreadCount > 0;

  factory InquiryThread.fromJson(Map<String, dynamic> json) => InquiryThread(
        conversationId: json['conversation_id'] as String,
        userId: json['user_id'] as String,
        username: json['username'] as String? ?? '알 수 없음',
        avatarUrl: json['avatar_url'] as String?,
        lastMessage: json['last_message'] as String?,
        lastMessageAt: json['last_message_at'] == null
            ? null
            : DateTime.parse(json['last_message_at'] as String).toLocal(),
        unreadCount: (json['unread_count'] as num?)?.toInt() ?? 0,
      );
}

class InquiryMessage {
  const InquiryMessage({
    required this.id,
    required this.senderId,
    required this.content,
    required this.createdAt,
  });

  final String id;
  final String senderId;
  final String content;
  final DateTime createdAt;

  /// 운영자(= 관리자 계정)가 보낸 것인가. 말풍선을 어느 쪽에 붙일지 정한다.
  bool get fromOperator => senderId == AppConstants.adminUserId;

  factory InquiryMessage.fromJson(Map<String, dynamic> json) => InquiryMessage(
        id: json['id'] as String,
        senderId: json['sender_id'] as String,
        content: json['content'] as String? ?? '',
        createdAt: DateTime.parse(json['created_at'] as String).toLocal(),
      );
}

@riverpod
InquiryRepository inquiryRepository(InquiryRepositoryRef ref) {
  return InquiryRepository(Supabase.instance.client);
}

@riverpod
Future<List<InquiryThread>> inquiryThreads(InquiryThreadsRef ref) {
  return ref.watch(inquiryRepositoryProvider).getThreads();
}

@riverpod
Future<List<InquiryMessage>> inquiryMessages(
  InquiryMessagesRef ref,
  String conversationId,
) {
  return ref.watch(inquiryRepositoryProvider).getMessages(conversationId);
}
