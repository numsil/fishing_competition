import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fishing_competition/features/league/data/league_live_sync.dart';
import 'package:fishing_competition/features/league/data/league_repository.dart';
import 'package:fishing_competition/features/my_league/data/my_league_repository.dart';

void main() {
  group('leagueStartedId', () {
    test('league_start 알림이면 리그 ID', () {
      expect(leagueStartedId({'type': 'league_start', 'target_id': 'L1'}), 'L1');
    });

    test('다른 알림은 무시', () {
      for (final t in ['dm', 'comment', 'follow', 'league_invite', 'league_approved']) {
        expect(leagueStartedId({'type': t, 'target_id': 'L1'}), isNull, reason: t);
      }
    });

    test('target_id 가 없거나 비면 무시', () {
      expect(leagueStartedId({'type': 'league_start'}), isNull);
      expect(leagueStartedId({'type': 'league_start', 'target_id': ''}), isNull);
      expect(leagueStartedId({}), isNull);
    });
  });

  test('시작된 리그의 상세·참가상태·참가여부·내 리그 목록을 무효화', () {
    final invalidated = <ProviderOrFamily>[];
    invalidateStartedLeague(invalidated.add, 'L1');
    expect(invalidated, [
      leagueDetailProvider('L1'),
      myParticipantStatusProvider('L1'),
      isJoinedProvider('L1'),
      myJoinedLeaguesProvider,
      // 목록까지 버려야 리그 탭과 상세가 어긋나지 않는다.
      leaguesProvider,
      myLeaguesProvider,
    ]);
    expect(invalidated, isNot(contains(leagueDetailProvider('L2'))));
  });

  group('리그 행이 바뀌었을 때', () {
    test('행에서 ID 를 읽는다', () {
      expect(leagueRowId({'id': 'L1', 'status': 'completed'}), 'L1');
      expect(leagueRowId({'id': ''}), isNull);
      expect(leagueRowId({}), isNull);
    });

    test('목록·상세·내 리그를 모두 버린다 — 한 곳만 버리면 어긋난다', () {
      final invalidated = <ProviderOrFamily>[];
      invalidateChangedLeague(invalidated.add, 'L1');
      expect(invalidated, [
        leaguesProvider,
        leagueDetailProvider('L1'),
        myJoinedLeaguesProvider,
        myLeaguesProvider,
      ]);
    });

    test('순위는 버리지 않는다 — 상태가 바뀌어도 기록은 그대로다', () {
      final invalidated = <ProviderOrFamily>[];
      invalidateChangedLeague(invalidated.add, 'L1');
      expect(invalidated, isNot(contains(leagueRankingProvider('L1'))));
    });
  });

  group('leagueApprovedId', () {
    test('league_approved 알림이면 리그 ID', () {
      expect(leagueApprovedId({'type': 'league_approved', 'target_id': 'L1'}), 'L1');
    });

    test('다른 알림·빈 ID 는 무시', () {
      expect(leagueApprovedId({'type': 'league_start', 'target_id': 'L1'}), isNull);
      expect(leagueApprovedId({'type': 'dm', 'target_id': 'L1'}), isNull);
      expect(leagueApprovedId({'type': 'league_approved', 'target_id': ''}), isNull);
    });
  });

  test('승인된 리그의 참가상태·참가여부·내 리그 목록을 무효화', () {
    final invalidated = <ProviderOrFamily>[];
    invalidateApprovedLeague(invalidated.add, 'L1');
    expect(invalidated, [
      myParticipantStatusProvider('L1'),
      isJoinedProvider('L1'),
      myJoinedLeaguesProvider,
    ]);
  });
}
