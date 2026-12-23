import 'package:flutter_test/flutter_test.dart';

import 'package:fishing_competition/features/league/presentation/screens/league_my_team_screen.dart';
import 'package:fishing_competition/features/league/presentation/screens/league_team_manage_screen.dart';

/// 팀 화면에서 팀 바꾸기가 실패했을 때의 한 줄.
///
/// 서버는 끝나는 시각부터 팀 바꾸기를 막는다(2026-12-22, 전에는 종료 뒤부터).
/// 그 사이 개설자가 팀 관리에서 배정을 바꾸면 서버가 한국어로 이유를 보낸다 —
/// 그 문장을 그대로 보여야지, 예외 글자 덩어리째 보이면 안 된다.
const _endLock = 'PostgrestException(message: 끝난 대회의 팀은 바꿀 수 없습니다., '
    'code: 23514, details: null, hint: null)';

void main() {
  test('끝나는 시각 뒤 막히면 서버가 보낸 이유를 그대로 — 내 팀 선택', () {
    expect(myTeamErrorText(_endLock), '끝난 대회의 팀은 바꿀 수 없습니다.');
  });

  test('끝나는 시각 뒤 막히면 서버가 보낸 이유를 그대로 — 팀 관리', () {
    expect(teamManageErrorText(_endLock), '끝난 대회의 팀은 바꿀 수 없습니다.');
  });

  test('알던 오류 이름은 지금처럼 바꿔 말한다', () {
    const full = 'PostgrestException(message: TEAM_FULL, code: P0001, '
        'details: null, hint: null)';
    expect(myTeamErrorText(full), '방금 정원이 찼습니다. 다른 팀을 골라주세요.');
    expect(teamManageErrorText(full), '방금 정원이 찼습니다. 다른 팀을 골라주세요.');
  });

  test('한국어 설명이 없으면 지금처럼', () {
    const other = 'PostgrestException(message: something broke, code: XX000, '
        'details: null, hint: null)';
    expect(myTeamErrorText(other), startsWith('처리에 실패했습니다:'));
    expect(teamManageErrorText(other), startsWith('처리에 실패했습니다:'));
  });
}
