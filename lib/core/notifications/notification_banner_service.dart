import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../features/auth/data/auth_repository.dart';
import 'notification_banner.dart';

/// 지금 띄울 배너. null 이면 아무것도 안 떠 있다.
///
/// 구독이 넣고 호스트가 꺼내 쓴다. 호스트가 자기 상태로 들고 있지 않는
/// 이유: 구독은 앱 수명 동안 살아 있어야 하고(화면 전환과 무관), 호스트는
/// 위젯이라 다시 만들어질 수 있다.
final bannerPayloadProvider = StateProvider<BannerPayload?>((ref) => null);

/// 실시간 행을 [BannerPayload] 로. 필수 필드가 없으면 null.
///
/// 실시간 payload 에는 **조인이 따라오지 않는다.** 그래서 보낸 사람 이름과
/// 사진은 비워 둔다 — 그것들을 채우려면 행마다 유저를 한 번 더 조회해야
/// 하고, 배너는 본문만으로도 읽힌다.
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
          ref.read(bannerPayloadProvider.notifier).state = p;
        },
      )
      .subscribe();

  // 계정이 바뀌면 이 provider 가 다시 만들어지면서 옛 채널을 뗀다. 안 떼면
  // 이전 사용자 필터의 채널이 남아 남의 알림을 받는다.
  ref.onDispose(() => sb.removeChannel(channel));
});
