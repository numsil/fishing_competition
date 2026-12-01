import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// 초대를 취소하면 검색 목록의 '초대됨' 도 풀려야 한다.
///
/// 로컬 집합(`_invited`)만 보고 표시하면, 보낸 초대를 취소해도 그 집합에는
/// 남아 **실수로 부른 사람을 다시 부를 수 없었다.** 기준은 서버의 보낸
/// 초대 목록이고, 로컬 집합은 그 목록이 오기 전의 빈틈만 메운다.
void main() {
  final src =
      File('lib/features/league/presentation/screens/league_invite_screen.dart')
          .readAsStringSync();

  test('표시의 기준이 서버의 보낸 초대 목록이다', () {
    expect(src, contains('_computeInvited'));
    // 대기중인 것만 '초대됨' 이다. 거절·수락된 것은 아니다.
    expect(src, contains("inv.status == 'pending'"));
  });

  test('취소하면 낙관적 표시도 거둔다', () {
    expect(src, contains('_invited.remove(inv.inviteeId)'));
  });

  test('오버레이에서 ref.watch 를 부르지 않는다', () {
    // overlayChildBuilder 는 오버레이 트리에서 돈다. 거기서 watch 하면
    // 본 화면의 생명주기와 어긋난다 — 그래서 build 에서 계산해 둔다.
    // 오버레이 **안에 들어가는** 위젯들은 각자 자기 ref 로 watch 해도
    // 된다. 여기서 보는 것은 _buildOverlay 메서드 본문뿐이다.
    final start = src.indexOf('Widget _buildOverlay(');
    expect(start, greaterThan(-1));
    final after = src.substring(start);
    final end = after.indexOf('\n  Widget ', 1);
    final body = end == -1 ? after : after.substring(0, end);
    expect(body.contains('ref.watch'), isFalse);
  });
}
