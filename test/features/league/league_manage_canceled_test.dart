import 'package:flutter_test/flutter_test.dart';

import 'package:fishing_competition/features/league/presentation/screens/league_manage_screen.dart';

/// 취소된 대회를 종료된 대회처럼 말하지 않는다.
///
/// 권한은 종료와 같게 다룬다 (심사·추방·삭제 불가) — 그래서
/// LeagueManageStatus 는 둘 다 `ended` 다. 하지만 **문구는 달라야 한다.**
/// 취소된 대회에 "종료되었습니다" 와 "최종 순위" 를 붙이면, 중간에 엎어진
/// 대회의 순위가 확정된 결과처럼 보인다.
void main() {
  group('leagueEndedNotice — 액션 영역 문구', () {
    test('종료는 종료라고 한다', () {
      expect(leagueEndedNotice(isCanceled: false), '대회가 종료되었습니다');
    });

    test('취소는 취소라고 한다', () {
      expect(leagueEndedNotice(isCanceled: true), '대회가 취소되었습니다');
    });
  });

  group('leagueManageRankingTabLabel — 순위 탭 이름', () {
    test('종료된 대회는 최종 순위다', () {
      expect(leagueManageRankingTabLabel(isCanceled: false), '최종 순위');
    });

    test('취소된 대회에는 확정된 결과가 없다', () {
      expect(leagueManageRankingTabLabel(isCanceled: true), '순위');
    });
  });

  // 2026-12-16: 인터넷이 안 되는 곳에서 찍은 조과가 아직 폰에 있을 수 있다.
  // 2026-12-22: 자동 종료 시각은 서버가 계산해 준 값으로 알린다(규칙이 바뀌어도 맞게).
  //             블라인드 리그는 종료하면 결과가 공개된다는 것도 알린다.
  group('leagueEndConfirmText — 아직 못 올린 참가자와 자동 종료를 알린다', () {
    final now = DateTime(2026, 12, 22, 15);
    const head = '대회를 종료하면 더 이상 조과를 등록할 수 없고\n최종 결과가 확정됩니다.\n\n'
        '인터넷이 안 되는 곳에서 찍어 아직 올리지 못한 참가자가 있을 수 있습니다.\n';
    const tail = '지금 종료하시겠습니까?';

    test('자동 종료 시각을 안다', () {
      expect(
        leagueEndConfirmText(
            autoEndAt: DateTime(2026, 12, 22, 23, 59), isBlind: false, now: now),
        '$head종료하지 않아도 오늘 23:59에 자동으로 종료됩니다.\n\n$tail',
      );
    });

    test('자동 종료 시각을 모른다', () {
      expect(
        leagueEndConfirmText(autoEndAt: null, isBlind: false, now: now),
        '$head종료하지 않아도 자동으로 종료됩니다.\n\n$tail',
      );
    });

    test('블라인드 리그는 결과 공개를 알린다', () {
      expect(
        leagueEndConfirmText(
            autoEndAt: DateTime(2026, 12, 22, 23, 59), isBlind: true, now: now),
        '$head종료하지 않아도 오늘 23:59에 자동으로 종료됩니다.\n\n'
        '블라인드 리그라서 종료하면 참가자에게 결과가 공개됩니다.\n\n$tail',
      );
    });

    test('자동 종료 시각이 이미 지났으면(예약 작업이 돌기 전) 곧', () {
      expect(
        leagueEndConfirmText(
            autoEndAt: DateTime(2026, 12, 22, 14, 59), isBlind: false, now: now),
        '$head종료하지 않아도 곧 자동으로 종료됩니다.\n\n$tail',
      );
    });

    test('블라인드 + 시각 모름', () {
      expect(
        leagueEndConfirmText(autoEndAt: null, isBlind: true, now: now),
        '$head종료하지 않아도 자동으로 종료됩니다.\n\n'
        '블라인드 리그라서 종료하면 참가자에게 결과가 공개됩니다.\n\n$tail',
      );
    });
  });
}
