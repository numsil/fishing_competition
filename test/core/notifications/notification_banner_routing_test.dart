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
    // uri.path 는 베이스라 push 를 반영하지 않는다. 사용자가 실제로 보는
    // 화면으로 확인한다.
    expect(find.text('쪽지'), findsOneWidget);
  });

  testWidgets('쪽지함 목록에 있어도 새 쪽지는 띄운다', (tester) async {
    // 전에는 여기서 안 띄우는 것이 맞다고 보고 테스트까지 그렇게 적었다.
    // 틀렸다 — 목록에 있는 건 그 대화를 읽는 게 아니다. 실기기에서
    // 배너를 탭해 /dm 으로 간 뒤부터 쪽지 배너가 전부 삼켜졌다.
    final c = container();
    addTearDown(c.dispose);
    await tester.pumpWidget(app(c, initial: '/dm'));
    await tester.pumpAndSettle();

    c.read(bannerPayloadProvider.notifier).state = dm('n1');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.byType(NotificationBanner), findsOneWidget);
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

  testWidgets('탭해도 뒤로가기가 살아 있다', (tester) async {
    // /dm 은 ShellRoute 밖이라 go() 가 스택을 통째로 갈아치운다. 그러면
    // 돌아갈 곳이 없어져 **뒤로가기 자체가 먹지 않는다** — 실기기에서
    // 그랬다. 보던 화면 위에 얹어야 한다.
    final c = container();
    addTearDown(c.dispose);
    await tester.pumpWidget(app(c));
    await tester.pumpAndSettle();

    c.read(bannerPayloadProvider.notifier).state = dm('n1');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.text('안녕'));
    await tester.pumpAndSettle();

    expect(find.text('쪽지'), findsOneWidget);
    expect(router.canPop(), isTrue, reason: '보던 피드가 밑에 남아 있어야 한다');
  });

  testWidgets('배너에 Material 조상이 있다 — 노란 밑줄 방지', (tester) async {
    // Navigator 옆에 Stack 으로 얹으면 Material 조상이 없다. 그 안의
    // Text 는 Flutter 가 노란 이중선을 쳐서 그린다. 실기기에서 보였다.
    final c = container();
    addTearDown(c.dispose);
    await tester.pumpWidget(app(c));
    await tester.pumpAndSettle();

    c.read(bannerPayloadProvider.notifier).state = dm('n1');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    final banner = find.byType(NotificationBanner);
    expect(banner, findsOneWidget);
    expect(find.ancestor(of: banner, matching: find.byType(Material)),
        findsWidgets);
  });

  testWidgets('읽고 있는 그 대화의 쪽지는 안 띄운다', (tester) async {
    // 대화 화면이 열려 있으면 그 대화 id 를 provider 에 올린다. 경로만으로는
    // 어느 대화인지 알 수 없어서(모든 쪽지가 `/dm`) 이 값이 필요하다.
    final c = container();
    addTearDown(c.dispose);
    await tester.pumpWidget(app(c));
    await tester.pumpAndSettle();

    c.read(openDmConversationIdProvider.notifier).state = 'conv1';
    c.read(bannerPayloadProvider.notifier).state = BannerPayload(
      id: 'n1',
      type: 'dm',
      body: '안녕',
      targetId: 'conv1',
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.byType(NotificationBanner), findsNothing);
  });

  testWidgets('다른 대화를 읽는 중이면 띄운다', (tester) async {
    final c = container();
    addTearDown(c.dispose);
    await tester.pumpWidget(app(c));
    await tester.pumpAndSettle();

    c.read(openDmConversationIdProvider.notifier).state = 'conv1';
    c.read(bannerPayloadProvider.notifier).state = BannerPayload(
      id: 'n1',
      type: 'dm',
      body: '안녕',
      targetId: 'conv2',
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.byType(NotificationBanner), findsOneWidget);
  });
}
