import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sign_in_with_apple/sign_in_with_apple.dart';

import 'package:fishing_competition/features/auth/data/auth_repository.dart';

/// 애플로 가입한 사람이 탈퇴할 때 애플 쪽 연결도 끊는다 (2026-12-18).
///
/// 애플 심사 기준 5.1.1(v): 애플 로그인을 쓰는 앱은 탈퇴 때 애플 서버에
/// 요청해 연결(토큰)을 끊어야 한다. 끊으려면 애플이 주는 일회용 코드가
/// 필요해서, 탈퇴 직전에 애플 확인 창을 한 번 더 띄운다.
///
/// 두 가지를 지킨다:
/// - 사용자가 애플 창을 닫으면 탈퇴도 멈춘다 — 마음을 바꾼 것이다.
/// - 애플 쪽이 실패해도 탈퇴는 끝까지 한다 — 애플도 "끊지 못해도 탈퇴
///   요청은 들어줘야 한다"고 적어 두었다.
void main() {
  group('탈퇴 전 애플 확인', () {
    test('확인되면 일회용 코드를 돌려준다', () async {
      final r = await requestAppleCodeForWithdrawal(
        () async => const AuthorizationCredentialAppleID(
          userIdentifier: 'apple-user',
          givenName: null,
          familyName: null,
          authorizationCode: 'CODE-1',
          email: null,
          identityToken: 'id-token',
          state: null,
        ),
      );
      expect(r.canceled, isFalse);
      expect(r.code, 'CODE-1');
    });

    test('사용자가 창을 닫으면 멈춘다', () async {
      final r = await requestAppleCodeForWithdrawal(
        () async => throw const SignInWithAppleAuthorizationException(
          code: AuthorizationErrorCode.canceled,
          message: '',
        ),
      );
      expect(r.canceled, isTrue);
      expect(r.code, isNull);
    });

    test('애플 쪽 실패는 코드 없이 탈퇴를 계속한다', () async {
      final r = await requestAppleCodeForWithdrawal(
        () async => throw const SignInWithAppleAuthorizationException(
          code: AuthorizationErrorCode.failed,
          message: '',
        ),
      );
      expect(r.canceled, isFalse,
          reason: '애플이 실패했다고 탈퇴를 막으면 안 된다');
      expect(r.code, isNull);
    });

    test('그 밖의 오류도 코드 없이 탈퇴를 계속한다', () async {
      final r = await requestAppleCodeForWithdrawal(
        () async => throw PlatformException(code: 'unknown'),
      );
      expect(r.canceled, isFalse);
      expect(r.code, isNull);
    });
  });

  group('탈퇴 순서', () {
    test('숨김 → 애플 연결 끊기 → 로그아웃 순서다', () async {
      final calls = <String>[];
      await runWithdrawal(
        softDelete: () async => calls.add('숨김'),
        revokeApple: () async => calls.add('애플'),
        signOut: () async => calls.add('로그아웃'),
      );
      expect(calls, ['숨김', '애플', '로그아웃']);
    });

    test('애플 연결 끊기가 실패해도 로그아웃까지 마친다', () async {
      final calls = <String>[];
      await runWithdrawal(
        softDelete: () async => calls.add('숨김'),
        revokeApple: () async => throw Exception('애플 서버 오류'),
        signOut: () async => calls.add('로그아웃'),
      );
      expect(calls, ['숨김', '로그아웃']);
    });

    test('애플 가입자가 아니면 끊기를 하지 않는다', () async {
      final calls = <String>[];
      await runWithdrawal(
        softDelete: () async => calls.add('숨김'),
        revokeApple: null,
        signOut: () async => calls.add('로그아웃'),
      );
      expect(calls, ['숨김', '로그아웃']);
    });

    test('숨김이 실패하면 애플 연결은 그대로 두고 오류를 알린다', () async {
      final calls = <String>[];
      await expectLater(
        runWithdrawal(
          softDelete: () async => throw Exception('네트워크'),
          revokeApple: () async => calls.add('애플'),
          signOut: () async => calls.add('로그아웃'),
        ),
        throwsException,
      );
      expect(calls, isEmpty,
          reason: '탈퇴가 안 됐는데 애플 연결만 끊기면 안 된다');
    });
  });

  group('애플이 붙은 계정인지', () {
    // 2026-12-19 실기기에서 찾았다: 구글로 만든 계정에 같은 이메일의 애플로
    // 로그인하면 수파베이스가 애플을 자동으로 붙인다. 처음 가입 수단(provider)은
    // google 그대로이고, 붙은 목록(providers)에만 apple 이 생긴다.
    test('애플로 처음 가입한 계정', () {
      expect(
        hasAppleProvider({'provider': 'apple', 'providers': ['apple']}),
        isTrue,
      );
    });

    test('구글로 만들고 애플을 나중에 붙인 계정', () {
      expect(
        hasAppleProvider({'provider': 'google', 'providers': ['google', 'apple']}),
        isTrue,
      );
    });

    test('이메일로 만들고 애플을 나중에 붙인 계정', () {
      expect(
        hasAppleProvider({'provider': 'email', 'providers': ['email', 'apple']}),
        isTrue,
      );
    });

    test('구글만 쓰는 계정은 아니다', () {
      expect(
        hasAppleProvider({'provider': 'google', 'providers': ['google']}),
        isFalse,
      );
    });

    test('정보가 비어 있으면 아니다', () {
      expect(hasAppleProvider({}), isFalse);
    });

    test('붙은 목록이 목록 모양이 아니면 아니다', () {
      expect(
        hasAppleProvider({'provider': 'google', 'providers': 'apple'}),
        isFalse,
      );
    });
  });
}
