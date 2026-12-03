import 'package:flutter_test/flutter_test.dart';

import 'package:fishing_competition/features/auth/data/auth_repository.dart';

/// 로그인을 막아야 하는지 한 곳에서 판단한다.
///
/// 이 판단이 세 군데(auth_repository, splash_screen, main.dart)로 갈라져
/// 있었고, 세 곳 모두 **"계정 정보를 못 찾음"을 "정상"으로** 읽었다.
/// `get_my_account_status` 는 users 행이 없으면 0행을 주고, 저장소는 그것을
/// null 로 바꿔 돌려준다. 그 null 을 "막을 이유 없음" 으로 읽으면 users 행이
/// 없는 계정이 **로그인은 되는데 아무것도 못 하는** 상태로 들어온다.
///
/// 실제로 그 일이 있었다: 2026-12-03, `public.users` 행이 없는 테스트 계정이
/// 로그인에 성공했고, 프로필 화면이 "프로필을 불러오지 못했어요" 만 띄웠다.
/// 로그아웃 버튼이 그 화면의 메뉴 안에 있어서 계정을 바꿀 수조차 없었다.
///
/// null 이 "네트워크 실패" 와 섞이지 않는다는 점이 이 판단의 근거다 —
/// 저장소는 통신 실패 시 예외를 던지고, null 은 '행이 없다' 뿐이다.
void main() {
  MyAccountStatus status({String status = 'active', bool isDeleted = false}) =>
      MyAccountStatus(
        status: status,
        isDeleted: isDeleted,
        role: 'user',
        isVerifier: false,
        locationAgreedAt: null,
        email: 'a@b.com',
      );

  test('정상 계정은 막지 않는다', () {
    expect(blockReasonFor(status()), isNull);
  });

  test('계정 정보가 없으면 막는다', () {
    final reason = blockReasonFor(null);
    expect(reason, isNotNull,
        reason: '못 찾은 것과 괜찮은 것은 다르다 — 통과시키면 못 쓰는 상태로 갇힌다');
    expect(reason, contains('계정 정보'));
  });

  test('정지된 계정은 정지라고 말한다', () {
    expect(blockReasonFor(status(status: 'banned')), contains('정지'));
  });

  test('탈퇴한 계정은 탈퇴라고 말한다', () {
    expect(blockReasonFor(status(isDeleted: true)), contains('탈퇴'));
  });

  test('정지와 탈퇴가 겹치면 정지를 먼저 말한다', () {
    // 둘 다면 사용자가 할 수 있는 일(문의)이 있는 쪽을 알려주는 게 낫다.
    expect(blockReasonFor(status(status: 'banned', isDeleted: true)),
        contains('정지'));
  });
}
