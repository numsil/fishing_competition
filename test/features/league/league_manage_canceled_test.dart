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
  test('leagueEndConfirmText — 아직 못 올린 참가자와 자동 종료를 알린다', () {
    expect(
      leagueEndConfirmText,
      '대회를 종료하면 더 이상 조과를 등록할 수 없고\n최종 결과가 확정됩니다.\n\n'
      '인터넷이 안 되는 곳에서 찍어 아직 올리지 못한 참가자가 있을 수 있습니다.\n'
      '종료하지 않아도 종료 시각 약 1시간 뒤 자동으로 종료됩니다.\n\n'
      '지금 종료하시겠습니까?',
    );
  });
}
