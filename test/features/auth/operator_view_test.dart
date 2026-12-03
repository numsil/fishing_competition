import 'package:flutter_test/flutter_test.dart';

import 'package:fishing_competition/features/auth/data/auth_repository.dart';

/// 운영자 전용 메뉴(문의함)를 보일지 말지.
///
/// `isAdminUserProvider` 는 비동기라서 **첫 프레임에는 값이 없다.** 그걸
/// 그대로 "운영자 아님" 으로 읽으면 메뉴가 숨었다 나타난다. 게다가 그
/// provider 의 keepAlive 는 10분 뒤 닫히므로, 10분마다 다시 로딩부터
/// 시작해 또 깜빡인다 — 실제로 "보였다 안 보였다" 가 그것이다.
///
/// 계정 상태는 AuthRepository 에 정적 캐시가 있고 앱 시작 시 채워진다.
/// 아직 answer 가 없는 동안에는 그 캐시를 쓴다.
///
/// 모르면 **숨긴다.** 메뉴가 늦게 나타나는 것이, 일반 사용자에게 잠깐
/// 보이는 것보다 낫다. (서버 RPC 는 어차피 따로 거부한다 — 이 판단은
/// 보안 경계가 아니라 화면 힌트다.)
void main() {
  MyAccountStatus status({String? role}) => MyAccountStatus(
        status: 'active',
        isDeleted: false,
        role: role,
        isVerifier: false,
        locationAgreedAt: null,
        email: null,
      );

  test('답이 왔으면 그 답을 따른다', () {
    expect(isOperatorView(true, null), isTrue);
    expect(isOperatorView(false, null), isFalse);
  });

  test('답이 왔으면 캐시보다 우선한다', () {
    // 운영자에서 내려온 직후. 캐시가 아직 admin 이라도 새 답을 따른다.
    expect(isOperatorView(false, status(role: 'admin')), isFalse);
  });

  test('아직 답이 없으면 캐시를 쓴다 — 이게 깜빡임을 막는다', () {
    expect(isOperatorView(null, status(role: 'admin')), isTrue);
    expect(isOperatorView(null, status(role: 'user')), isFalse);
  });

  test('답도 캐시도 없으면 숨긴다', () {
    expect(isOperatorView(null, null), isFalse);
  });
}
