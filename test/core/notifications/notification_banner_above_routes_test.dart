import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import 'package:fishing_competition/core/notifications/notification_banner.dart';
import 'package:fishing_competition/core/notifications/notification_banner_host.dart';
import 'package:fishing_competition/core/notifications/notification_banner_service.dart';
import 'package:fishing_competition/core/theme/app_theme.dart';

/// 배너가 **정말** 모든 것 위에 뜨는가.
///
/// 설계의 핵심 주장이다: MaterialApp.router 의 builder 가 받는 child 는
/// Navigator 이므로, 그 위에 Stack 으로 얹으면 셸 위에 띄운 전체화면과
/// 다이얼로그 위에서도 보인다. 글로만 적혀 있고 확인한 적은 없었다.
void main() {
  late GoRouter router;
  tearDown(() => router.dispose());

  ProviderContainer container() => ProviderContainer(overrides: [
        notificationBannerSyncProvider.overrideWithValue(null),
      ]);

  Widget app(ProviderContainer c) {
    router = GoRouter(
      initialLocation: '/feed',
      routes: [
        GoRoute(
          path: '/feed',
          builder: (_, __) => const Scaffold(body: Text('피드')),
        ),
      ],
    );
    return UncontrolledProviderScope(
      container: c,
      child: MaterialApp.router(
        theme: AppTheme.darkTheme,
        routerConfig: router,
        builder: (context, child) => NotificationBannerHost(
          router: router,
          child: child ?? const SizedBox.shrink(),
        ),
      ),
    );
  }

  BannerPayload dm() =>
      BannerPayload(id: 'n1', type: 'dm', body: '안녕', actorName: '빌런');

  Future<void> showBanner(WidgetTester tester, ProviderContainer c) async {
    c.read(bannerPayloadProvider.notifier).state = dm();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
  }

  testWidgets('전체화면을 띄운 위에서도 보인다', (tester) async {
    final c = container();
    addTearDown(c.dispose);
    await tester.pumpWidget(app(c));
    await tester.pumpAndSettle();

    // 조과 등록처럼 셸 위에 올리는 전체화면.
    final navigator = Navigator.of(
      tester.element(find.text('피드')),
      rootNavigator: true,
    );
    navigator.push(MaterialPageRoute<void>(
      fullscreenDialog: true,
      builder: (_) => const Scaffold(body: Text('조과 등록')),
    ));
    await tester.pumpAndSettle();
    expect(find.text('조과 등록'), findsOneWidget);

    await showBanner(tester, c);
    expect(find.byType(NotificationBanner), findsOneWidget);
  });

  testWidgets('전체화면이 떠 있을 때 탭하면 그 화면이 걷히고 이동한다', (tester) async {
    final c = container();
    addTearDown(c.dispose);
    await tester.pumpWidget(app(c));
    await tester.pumpAndSettle();

    Navigator.of(tester.element(find.text('피드')), rootNavigator: true)
        .push(MaterialPageRoute<void>(
      fullscreenDialog: true,
      builder: (_) => const Scaffold(body: Text('조과 등록')),
    ));
    await tester.pumpAndSettle();

    await showBanner(tester, c);
    await tester.tap(find.text('안녕'));
    await tester.pumpAndSettle();

    // 탭했는데 아직 '조과 등록' 이 덮여 있으면 아무 일도 안 일어난 것처럼
    // 보인다 — 사용자는 배너가 고장난 줄 안다.
    expect(find.text('조과 등록'), findsNothing);
  });

  testWidgets('다이얼로그 위에서도 보인다', (tester) async {
    final c = container();
    addTearDown(c.dispose);
    await tester.pumpWidget(app(c));
    await tester.pumpAndSettle();

    showDialog<void>(
      context: tester.element(find.text('피드')),
      builder: (_) => const AlertDialog(content: Text('확인할까요')),
    );
    await tester.pumpAndSettle();
    expect(find.text('확인할까요'), findsOneWidget);

    await showBanner(tester, c);
    expect(find.byType(NotificationBanner), findsOneWidget);
  });

  testWidgets('바닥 시트 위에서도 보인다', (tester) async {
    final c = container();
    addTearDown(c.dispose);
    await tester.pumpWidget(app(c));
    await tester.pumpAndSettle();

    showModalBottomSheet<void>(
      context: tester.element(find.text('피드')),
      builder: (_) => const SizedBox(height: 200, child: Text('시트')),
    );
    await tester.pumpAndSettle();
    expect(find.text('시트'), findsOneWidget);

    await showBanner(tester, c);
    expect(find.byType(NotificationBanner), findsOneWidget);
  });
}
