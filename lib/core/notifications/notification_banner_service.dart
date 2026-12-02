import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../features/auth/data/auth_repository.dart';
import '../../features/notifications/data/notification_repository.dart';
import 'notification_banner.dart';

/// 지금 띄울 배너. null 이면 아무것도 안 떠 있다.
///
/// 구독이 넣고 호스트가 꺼내 쓴다. 호스트가 자기 상태로 들고 있지 않는
/// 이유: 구독은 앱 수명 동안 살아 있어야 하고(화면 전환과 무관), 호스트는
/// 위젯이라 다시 만들어질 수 있다.
final bannerPayloadProvider = StateProvider<BannerPayload?>((ref) => null);

/// 지금 열려 있는 쪽지 대화의 id. 없으면 null.
///
/// 쪽지는 라우트가 `/dm` 하나뿐이라 **경로만으로는 어느 대화인지 알 수
/// 없다.** 대화 화면이 자기 id 를 여기 올려 두면, 읽고 있는 바로 그 대화의
/// 쪽지만 골라서 안 띄울 수 있다.
final openDmConversationIdProvider = StateProvider<String?>((ref) => null);

/// 실시간 행을 [BannerPayload] 로. 필수 필드가 없으면 null.
///
/// 실시간 payload 에는 **조인이 따라오지 않는다.** 보낸 사람은 여기서 비워
/// 두고, 배너를 띄운 뒤 [_fillActor] 가 채운다.
BannerPayload? payloadFromRow(Map<String, dynamic> row) {
  final id = row['id'];
  final type = row['type'];
  if (id is! String || type is! String) return null;

  return BannerPayload(
    id: id,
    type: type,
    body: row['body'] as String? ?? '',
    targetId: row['target_id'] as String?,
    actorId: row['actor_id'] as String?,
  );
}

/// 내 앞으로 꽂히는 알림 행을 듣고 [bannerPayloadProvider] 에 넣는다.
///
/// 서버는 DM·댓글·팔로우·리그 시작·참가 승인을 모두 `notifications` 에
/// 쓴다. 그래서 **채널 하나로 모든 종류가 덮인다.** 푸시 권한과도 무관하다
/// — 거부한 사람에게도 앱 안에서는 알려 준다.
///
/// `league_live_sync` 의 채널도 같은 테이블·같은 필터를 듣지만 거기에 얹지
/// 않았다. 배너는 앱 전체의 것이고, 그쪽은 리그 동기화 코드다. 채널 둘은
/// 같은 웹소켓으로 다중화되므로 연결이 늘지는 않는다.
final notificationBannerSyncProvider = Provider<void>((ref) {
  final myId = ref.watch(
        authStateProvider.select((a) => a.valueOrNull?.session?.user.id),
      ) ??
      ref.read(currentUserProvider)?.id;
  if (myId == null) return;

  // 끊겼다 붙으면 같은 행이 다시 올 수 있다. 직전에 띄운 것과 같으면
  // 무시한다 — 같은 알림이 두 번 내려오면 사용자는 두 번 온 줄 안다.
  String? lastShownId;

  final sb = Supabase.instance.client;
  final channel = sb
      .channel('notif_banner_$myId')
      .onPostgresChanges(
        event: PostgresChangeEvent.insert,
        schema: 'public',
        table: 'notifications',
        filter: PostgresChangeFilter(
          type: PostgresChangeFilterType.eq,
          column: 'user_id',
          value: myId,
        ),
        callback: (payload) {
          final p = payloadFromRow(payload.newRecord);
          if (p == null || p.id == lastShownId) return;
          lastShownId = p.id;
          debugPrint('[NotifBanner] 수신: ${p.type} ${p.id}');
          // 먼저 띄우고 이름은 뒤따라 채운다. 조회를 기다렸다 띄우면
          // 네트워크가 느릴 때 알림이 늦는다.
          ref.read(bannerPayloadProvider.notifier).state = p;
          _fillActor(ref, p);
        },
      )
      .subscribe();

  // 계정이 바뀌면 이 provider 가 다시 만들어지면서 옛 채널을 뗀다. 안 떼면
  // 이전 사용자 필터의 채널이 남아 남의 알림을 받는다.
  ref.onDispose(() => sb.removeChannel(channel));
});

/// 배너에 보낸 사람 이름·사진을 채운다.
///
/// 실시간 행에는 조인이 없어서 그대로 두면 **모든 배너**에 보낸 사람이 안
/// 나온다. 팔로우 알림은 본문이 '회원님을 팔로우하기 시작했습니다' 뿐이라
/// 누군지 알 수 없고, 쪽지도 누가 보냈는지 모른다.
///
/// 이미 다른 알림으로 바뀐 뒤면 덮어쓰지 않는다 — 늦게 온 이름이 새 배너의
/// 이름을 가로채면 안 된다.
Future<void> _fillActor(Ref ref, BannerPayload p) async {
  final actorId = p.actorId;
  if (actorId == null) return;
  try {
    final actor =
        await ref.read(notificationRepositoryProvider).fetchActor(actorId);
    if (actor == null || actor.username.isEmpty) return;

    final notifier = ref.read(bannerPayloadProvider.notifier);
    if (notifier.state?.id != p.id) return;
    notifier.state = p.copyWithActor(
      actorName: actor.username,
      actorAvatarUrl: actor.avatarUrl,
    );
  } catch (e) {
    // 이름을 못 채워도 배너는 이미 떠 있다. 본문은 보인다.
    debugPrint('[NotifBanner] 보낸 사람 조회 실패: $e');
  }
}
