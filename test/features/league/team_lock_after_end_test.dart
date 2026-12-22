import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:fishing_competition/features/league/presentation/widgets/league_my_team_banner.dart';

/// 끝난 대회의 팀은 바꿀 수 없다.
///
/// 팀 점수는 따로 저장하지 않고 개인 순위를 **현재** team_id 로 묶어
/// 더한다. 그래서 종료 뒤에 팀을 옮기면 **끝난 대회의 팀 순위가 바뀐다.**
/// 진 팀 사람이 이긴 팀으로 옮기면 자기 조과가 그 팀에 더해지고, 호스트는
/// 셔플 한 번으로 결과를 뒤집을 수 있었다.
void main() {
  group('내 팀 배너 — 끝난 대회에서는 안 보인다', () {
    test('종료되면 자율 선택이어도 안 보인다', () {
      expect(
        shouldShowMyTeamBanner(
          isSelfPick: true,
          isApprovedParticipant: true,
          isEnded: true,
        ),
        isFalse,
      );
    });

    test('진행 중이면 보인다 — 호스트가 잘못 배정한 것을 고쳐야 한다', () {
      expect(
        shouldShowMyTeamBanner(
          isSelfPick: true,
          isApprovedParticipant: true,
          isEnded: false,
        ),
        isTrue,
      );
    });

    test('기본값은 끝나지 않은 것 — 기존 호출부가 그대로 돈다', () {
      expect(
        shouldShowMyTeamBanner(isSelfPick: true, isApprovedParticipant: true),
        isTrue,
      );
    });
  });

  group('화면에서 팀 변경 경로를 막는다', () {
    test('팀 순위 탭이 종료 여부를 배너·팀 만들기에 함께 넘긴다', () {
      final src = File(
        'lib/features/league/presentation/widgets/league_team_ranking_tab.dart',
      ).readAsStringSync();
      // 끝남·취소뿐 아니라 끝나는 시각이 지난 때도 잠근다(2026-12-22) —
      // 서버가 그때부터 막는다. 규칙은 League.teamLocked 한 곳에 있다.
      expect(src, contains('league.teamLocked('));
      expect(src, contains('isEnded: isEnded'));
      // 팀 만들기 푸터도 같이 막혀야 한다 — 빈 팀이 생기는 것 자체는
      // 점수를 바꾸지 않지만, 끝난 대회에 팀을 더하는 것은 말이 안 된다.
      expect(src, contains('!isEnded && league.isSelfPick'));
    });

    test('호스트의 팀 관리 버튼이 종료 후 숨는다', () {
      final src = File(
        'lib/features/league/presentation/screens/league_manage_screen.dart',
      ).readAsStringSync();
      expect(
        src,
        contains('league.isTeamMode && status != LeagueManageStatus.ended'),
      );
    });
  });

  group('서버도 막는다', () {
    test('트리거 마이그레이션이 있다', () {
      // 앱만 숨기면 RPC 를 직접 부르는 길이 남는다. 팀 변경 RPC 네 개는
      // 리그 상태를 보지 않으므로, 트리거로 team_id 변경 자체를 막았다.
      final sql = File(
        'supabase/migrations/20261202010000_lock_teams_after_end.sql',
      ).readAsStringSync();
      expect(sql, contains('trg_lock_team_after_end'));
      expect(sql, contains("'completed', 'canceled'"));
      // 다른 컬럼 수정(종료 시 랭킹 보너스 적립)은 통과해야 한다.
      expect(sql, contains('NEW.team_id IS NOT DISTINCT FROM OLD.team_id'));
    });
  });
}
