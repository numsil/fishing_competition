import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import 'package:fishing_competition/core/router/app_router.dart';
import 'package:fishing_competition/features/auth/data/auth_repository.dart';
import 'package:fishing_competition/features/auth/presentation/utils/withdraw_flow.dart';

/// 탈퇴 창 흐름 — 애플 가입자는 애플 확인을 먼저 받고 탈퇴한다 (2026-12-18).
///
/// 애플 확인은 **로그인 화면으로 넘어가기 전에** 받는다. 넘어간 뒤에 창을
/// 닫으면 탈퇴도 안 됐는데 로그인 화면에 서 있게 된다.
class _FakeAuth extends Fake implements AuthRepository {
  _FakeAuth({
    required this.apple,
    this.appleResult = (canceled: false, code: 'CODE-1'),
  });

  final bool apple;
  final AppleWithdrawalCode appleResult;
  int appleAsks = 0;
  final withdrawCalls = <String?>[];

  @override
  bool get isAppleAccount => apple;

  @override
  Future<AppleWithdrawalCode> appleCodeForWithdrawal() async {
    appleAsks++;
    return appleResult;
  }

  @override
  Future<void> withdraw({String? appleAuthorizationCode}) async {
    withdrawCalls.add(appleAuthorizationCode);
  }
}

Future<void> _pump(WidgetTester tester, _FakeAuth auth) async {
  final router = GoRouter(
    initialLocation: '/home',
    routes: [
      GoRoute(
        path: '/home',
        builder: (_, __) => Consumer(
          builder: (context, ref, _) => Scaffold(
            body: Center(
              child: TextButton(
                onPressed: () => showWithdrawFlow(context, ref),
                child: const Text('탈퇴하기'),
              ),
            ),
          ),
        ),
      ),
      GoRoute(
        path: AppRoutes.login,
        builder: (_, __) => const Scaffold(body: Text('로그인 화면')),
      ),
    ],
  );
  await tester.pumpWidget(ProviderScope(
    overrides: [authRepositoryProvider.overrideWithValue(auth)],
    child: MaterialApp.router(routerConfig: router),
  ));
  await tester.pumpAndSettle();
}

Future<void> _openDialog(WidgetTester tester) async {
  await tester.tap(find.text('탈퇴하기'));
  await tester.pumpAndSettle();
}

Future<void> _confirm(WidgetTester tester) async {
  await _openDialog(tester);
  await tester.enterText(find.byType(TextField), '탈퇴');
  await tester.pump();
  await tester.tap(find.widgetWithText(TextButton, '탈퇴'));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('애플 가입자는 애플 확인 뒤 그 코드로 탈퇴한다', (tester) async {
    final auth = _FakeAuth(apple: true);
    await _pump(tester, auth);
    await _confirm(tester);

    expect(auth.appleAsks, 1);
    expect(auth.withdrawCalls, ['CODE-1']);
    expect(find.text('로그인 화면'), findsOneWidget);
  });

  testWidgets('애플 확인 창을 닫으면 탈퇴하지 않고 그 자리에 남는다', (tester) async {
    final auth =
        _FakeAuth(apple: true, appleResult: (canceled: true, code: null));
    await _pump(tester, auth);
    await _confirm(tester);

    expect(auth.withdrawCalls, isEmpty);
    expect(find.text('탈퇴하기'), findsOneWidget);
    expect(find.text('로그인 화면'), findsNothing);
  });

  testWidgets('애플 쪽이 실패하면 코드 없이라도 탈퇴한다', (tester) async {
    final auth =
        _FakeAuth(apple: true, appleResult: (canceled: false, code: null));
    await _pump(tester, auth);
    await _confirm(tester);

    expect(auth.withdrawCalls, [null]);
    expect(find.text('로그인 화면'), findsOneWidget);
  });

  testWidgets('이메일 가입자는 애플 확인 없이 탈퇴한다', (tester) async {
    final auth = _FakeAuth(apple: false);
    await _pump(tester, auth);
    await _confirm(tester);

    expect(auth.appleAsks, 0);
    expect(auth.withdrawCalls, [null]);
  });

  testWidgets('애플 가입자에게만 확인 창이 한 번 더 뜬다고 미리 알린다', (tester) async {
    await _pump(tester, _FakeAuth(apple: true));
    await _openDialog(tester);
    expect(find.textContaining('애플 확인 창'), findsOneWidget);
  });

  testWidgets('이메일 가입자 탈퇴 창에는 애플 안내가 없다', (tester) async {
    await _pump(tester, _FakeAuth(apple: false));
    await _openDialog(tester);
    expect(find.textContaining('애플 확인 창'), findsNothing);
  });
}
