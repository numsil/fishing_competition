import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fishing_competition/features/league/data/league_live_sync.dart';
import 'package:fishing_competition/features/league/data/league_repository.dart';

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
    ]);
    expect(invalidated, isNot(contains(leagueDetailProvider('L2'))));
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
