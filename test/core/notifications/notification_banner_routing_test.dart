import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import 'package:fishing_competition/core/notifications/notification_banner.dart';
import 'package:fishing_competition/core/notifications/notification_banner_host.dart';
import 'package:fishing_competition/core/notifications/notification_banner_service.dart';
import 'package:fishing_competition/core/theme/app_theme.dart';

/// 프로덕션과 **같은 방식으로** 마운트해서 본다.
///
/// 앞선 호스트 테스트는 평범한 `MaterialApp(home:)` 으로 감쌌다. 그래서
/// 실제로는 라우터를 아예 찾을 수 없다는 사실(= 탭이 터지고, '보고 있는
/// 화면이면 안 띄움' 규칙이 죽어 있다는 사실)을 못 잡았다.
void main() {
  late GoRouter router;

  tearDown(() => router.dispose());

  Widget app(ProviderContainer c, {String initial = '/feed'}) {
    router = GoRouter(
      initialLocation: initial,
      routes: [
        GoRoute(
            path: '/feed',
            builder: (_, __) => const Scaffold(body: Text('피드'))),
        GoRoute(
            path: '/dm', builder: (_, __) => const Scaffold(body: Text('쪽지'))),
        GoRoute(
            path: '/post/:id',
            builder: (_, s) =>
                Scaffold(body: Text('글 ${s.pathParameters['id']}'))),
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

  ProviderContainer container() => ProviderContainer(overrides: [
        notificationBannerSyncProvider.overrideWithValue(null),
      ]);

  BannerPayload dm(String id) =>
      BannerPayload(id: id, type: 'dm', body: '안녕', actorName: '빌런');

  testWidgets('탭하면 그 화면으로 간다 — 터지지 않는다', (tester) async {
    final c = container();
    addTearDown(c.dispose);
    await tester.pumpWidget(app(c));
    await tester.pumpAndSettle();

    c.read(bannerPayloadProvider.notifier).state = dm('n1');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.byType(NotificationBanner), findsOneWidget);

    await tester.tap(find.text('안녕'));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(router.routerDelegate.currentConfiguration.uri.path, '/dm');
  });

  testWidgets('이미 그 화면을 보고 있으면 안 띄운다 — 라우터를 실제로 읽는다', (tester) async {
    final c = container();
    addTearDown(c.dispose);
    await tester.pumpWidget(app(c, initial: '/dm'));
    await tester.pumpAndSettle();

    c.read(bannerPayloadProvider.notifier).state = dm('n1');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.byType(NotificationBanner), findsNothing);
  });

  testWidgets('보고 있는 글의 댓글 알림은 안 띄운다', (tester) async {
    final c = container();
    addTearDown(c.dispose);
    await tester.pumpWidget(app(c, initial: '/post/p1'));
    await tester.pumpAndSettle();

    c.read(bannerPayloadProvider.notifier).state = BannerPayload(
        id: 'n2', type: 'comment', targetId: 'p1', body: '좋네요');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.byType(NotificationBanner), findsNothing);
  });

  testWidgets('다른 글을 보는 중이면 댓글 알림을 띄운다', (tester) async {
    final c = container();
    addTearDown(c.dispose);
    await tester.pumpWidget(app(c, initial: '/post/p9'));
    await tester.pumpAndSettle();

    c.read(bannerPayloadProvider.notifier).state = BannerPayload(
        id: 'n3', type: 'comment', targetId: 'p1', body: '좋네요');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.byType(NotificationBanner), findsOneWidget);
  });
}
