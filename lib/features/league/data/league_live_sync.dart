import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../auth/data/auth_repository.dart';
import '../../my_league/data/my_league_repository.dart';
import 'league_repository.dart';

/// 리그 상태 변화를 앱 전체에 즉시 반영한다.
///
/// `leagues` 테이블은 Realtime 대상이 아니라서 상태 변경을 직접 받을 수 없다.
/// 대신 대회가 시작되면 서버 트리거(on_league_started)가 승인된 참가자 전원에게
/// `league_start` 알림(target_id = 리그 ID)을 만들고, `notifications` 는 이미
/// Realtime 대상이므로 그 알림을 "시작 신호"로 쓴다.
///
/// 이게 없으면 리그 상세가 5분 캐시에 남은 '모집중' 화면을 계속 보여 주고,
/// 카메라 대신 '참가 취소' 버튼이 떠서 참가자가 스스로 빠지는 사고가 난다
/// (2026-11-28 백곡지 미니게임).
///
/// 시작 말고도 종료·취소가 있고, 종료는 호스트가 누르지 않아도 서버
/// cron(auto-complete-leagues)이 처리한다. 알림은 시작 때만 오므로 그것만
/// 들으면 '종료했는데 아직 리그중' 이 5분 캐시가 끝날 때까지 남는다.
/// 그래서 `leagues` 테이블 자체도 Realtime 으로 듣는다 (마이그레이션
/// 20261130_realtime_leagues 에서 publication 에 추가).
///
/// MainScreen 이 watch 해서 로그인 동안 살아 있는다.
final leagueLiveSyncProvider = Provider<void>((ref) {
  final myId = ref.watch(
    authStateProvider.select((a) => a.valueOrNull?.session?.user.id),
  ) ?? ref.read(currentUserProvider)?.id;
  if (myId == null) return;

  final sb = Supabase.instance.client;
  final channel = sb
      .channel('league_live_$myId')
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
          final row = payload.newRecord;
          final started = leagueStartedId(row);
          if (started != null) {
            debugPrint('[LeagueLiveSync] 대회 시작 수신: $started');
            invalidateStartedLeague(ref.invalidate, started);
            return;
          }
          // 진행중 리그에 늦게 승인돼도 LIVE 바가 바로 뜨게.
          final approved = leagueApprovedId(row);
          if (approved != null) invalidateApprovedLeague(ref.invalidate, approved);
        },
      )
      .subscribe();

  // 리그 행이 바뀌면(시작·종료·취소·수정) 목록과 상세를 다시 받는다.
  // 누가 바꿨든 상관없다 — 내가 참가자가 아니어도 목록은 맞아야 한다.
  final leagueChannel = sb
      .channel('leagues_live_$myId')
      .onPostgresChanges(
        event: PostgresChangeEvent.update,
        schema: 'public',
        table: 'leagues',
        callback: (payload) {
          debugPrint(
              '[LeagueLiveSync] 리그 변경 수신: ${leagueRowId(payload.newRecord)}');
          invalidateOnLeagueRowChange(ref.invalidate, payload.newRecord);
        },
      )
      .subscribe();

  ref.onDispose(() {
    sb.removeChannel(channel);
    sb.removeChannel(leagueChannel);
  });
});

/// 리그 행에서 ID. 못 읽으면 null.
String? leagueRowId(Map<String, dynamic> row) {
  final id = row['id'];
  return id is String && id.isNotEmpty ? id : null;
}

/// 리그 행이 바뀌었을 때 버릴 캐시.
///
/// 상태가 바뀐 리그는 세 군데에 동시에 나온다 — 리그 목록, 그 상세,
/// 내 리그. 하나만 버리면 다른 쪽이 옛 상태를 계속 보여 준다.
/// 순위(무거운 RPC)는 버리지 않는다 — 상태가 바뀌어도 기록은 그대로다.
void invalidateChangedLeague(
  void Function(ProviderOrFamily provider) invalidate,
  String leagueId,
) {
  invalidate(leaguesProvider);
  invalidate(leagueDetailProvider(leagueId));
  invalidate(myJoinedLeaguesProvider);
  invalidate(myLeaguesProvider);
}

/// 블라인드 리그가 공개된 행인가 — 블라인드이고 끝났다.
///
/// 가린 동안 참가자에게는 순위가 비어 내려온다. 그 빈 순위가 캐시(5분)에
/// 남으면 공개된 뒤에도 빈 순위를 본다. 이전 상태는 받지 않으므로(옛 행 없음)
/// 끝난 블라인드 리그의 다른 수정에도 참이 되지만, 순위를 한 번 더 받을 뿐이다.
bool isRevealedBlindLeague(Map<String, dynamic> row) =>
    row['is_blind'] == true && row['status'] == 'completed';

/// 리그 행 변경 하나에 버릴 캐시 — Realtime 콜백 본문.
///
/// 평소에는 [invalidateChangedLeague] 만. 블라인드 리그가 공개되면 순위도
/// 버린다([isRevealedBlindLeague]).
void invalidateOnLeagueRowChange(
  void Function(ProviderOrFamily provider) invalidate,
  Map<String, dynamic> row,
) {
  final id = leagueRowId(row);
  if (id == null) return;
  invalidateChangedLeague(invalidate, id);
  if (isRevealedBlindLeague(row)) invalidate(leagueRankingProvider(id));
}

/// 당겨서 새로고침할 때 버릴 리그 목록 캐시.
///
/// 리그 목록은 세 군데에 나뉘어 있다 — 전체 목록, 내가 참가한 목록,
/// 내가 연 목록. 화면마다 보는 것이 달라서, 새로고침이 자기 화면 것만
/// 버리면 나머지는 옛 상태로 남는다.
///
/// 실제로 그랬다. '나의 리그' 새로고침이 `myLeaguesProvider` 만 버려서,
/// **하단 LIVE 바는 아무리 당겨도 안 내려갔다** — 바가 보는 것은
/// `myJoinedLeaguesProvider` 다.
void invalidateLeagueLists(
  void Function(ProviderOrFamily provider) invalidate,
) {
  invalidate(leaguesProvider);
  invalidate(myJoinedLeaguesProvider);
  invalidate(myLeaguesProvider);
}

/// 알림 행이 대회 시작 알림이면 리그 ID, 아니면 null.
String? leagueStartedId(Map<String, dynamic> row) =>
    _leagueIdOf(row, 'league_start');

/// 알림 행이 참가 승인 알림이면 리그 ID, 아니면 null.
String? leagueApprovedId(Map<String, dynamic> row) =>
    _leagueIdOf(row, 'league_approved');

String? _leagueIdOf(Map<String, dynamic> row, String type) {
  if (row['type'] != type) return null;
  final id = row['target_id'];
  return id is String && id.isNotEmpty ? id : null;
}

/// 참가 승인된 리그의 내 상태 캐시를 버린다.
void invalidateApprovedLeague(
  void Function(ProviderOrFamily provider) invalidate,
  String leagueId,
) {
  invalidate(myParticipantStatusProvider(leagueId));
  invalidate(isJoinedProvider(leagueId));
  invalidate(myJoinedLeaguesProvider);
}

/// 시작된 리그에 대해 상태가 바뀌는 캐시를 모두 버린다.
/// 순위(무거운 RPC)는 시작 직후 비어 있어 버리지 않는다.
void invalidateStartedLeague(
  void Function(ProviderOrFamily provider) invalidate,
  String leagueId,
) {
  invalidate(leagueDetailProvider(leagueId));
  invalidate(myParticipantStatusProvider(leagueId));
  invalidate(isJoinedProvider(leagueId));
  invalidate(myJoinedLeaguesProvider);
  // 목록도 같이 버린다. 상세만 고치면 리그 탭은 '모집중' 인 채로 남아
  // 들어가 보면 진행중이라 둘이 어긋난다.
  invalidate(leaguesProvider);
  invalidate(myLeaguesProvider);
}
