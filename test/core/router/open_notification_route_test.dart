import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import 'package:fishing_competition/core/router/open_notification_route.dart';

/// 알림·딥링크로 화면을 열 때 **뒤로가기가 살아 있어야 한다.**
///
/// `/dm` 과 `/notifications` 는 ShellRoute 밖이라 `go()` 로 열면 스택을
/// 통째로 갈아치운다. 그러면 돌아갈 곳이 없어 안드로이드에서 뒤로가기가
/// 앱을 꺼 버린다 — 실기기에서 그랬다.
void main() {
  late GoRouter router;
  tearDown(() => router.dispose());

  Future<void> mount(WidgetTester tester, String initial) async {
    router = GoRouter(
      initialLocation: initial,
      routes: [
        GoRoute(path: '/', builder: (_, __) => const Scaffold(body: Text('스플래시'))),
        GoRoute(
            path: '/login', builder: (_, __) => const Scaffold(body: Text('로그인'))),
        GoRoute(
            path: '/feed', builder: (_, __) => const Scaffold(body: Text('피드'))),
        GoRoute(
            path: '/dm', builder: (_, __) => const Scaffold(body: Text('쪽지'))),
      ],
    );
    await tester.pumpWidget(MaterialApp.router(routerConfig: router));
    await tester.pumpAndSettle();
  }

  testWidgets('앱을 쓰던 중이면 보던 화면 위에 얹는다 — 뒤로 나올 수 있게', (tester) async {
    await mount(tester, '/feed');

    openNotificationRoute(router, '/dm');
    await tester.pumpAndSettle();

    expect(find.text('쪽지'), findsOneWidget);
    expect(router.canPop(), isTrue);
  });

  testWidgets('스플래시에서 열면 얹지 않고 바꾼다', (tester) async {
    // 콜드 스타트로 알림을 탭한 경우. 스플래시 위에 얹으면 뒤로가기가
    // 스플래시로 돌아가 버린다.
    await mount(tester, '/');

    openNotificationRoute(router, '/dm');
    await tester.pumpAndSettle();

    expect(find.text('쪽지'), findsOneWidget);
    expect(router.canPop(), isFalse);
  });

  testWidgets('로그인 화면에서 열면 얹지 않고 바꾼다', (tester) async {
    await mount(tester, '/login');

    openNotificationRoute(router, '/dm');
    await tester.pumpAndSettle();

    expect(find.text('쪽지'), findsOneWidget);
    expect(router.canPop(), isFalse);
  });

  testWidgets('이미 그 화면이면 또 얹지 않는다', (tester) async {
    // 같은 알림을 두 번 탭하면 쪽지함이 두 장 쌓여 뒤로가기를 두 번 눌러야
    // 한다.
    await mount(tester, '/feed');

    openNotificationRoute(router, '/dm');
    await tester.pumpAndSettle();
    openNotificationRoute(router, '/dm');
    await tester.pumpAndSettle();

    expect(find.text('쪽지'), findsOneWidget);
    router.pop();
    await tester.pumpAndSettle();
    expect(find.text('피드'), findsOneWidget);
  });
}
