import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import 'package:fishing_competition/core/notifications/notification_banner.dart';
import 'package:fishing_competition/core/notifications/notification_banner_host.dart';
import 'package:fishing_competition/core/notifications/notification_banner_service.dart';
import 'package:fishing_competition/core/theme/app_theme.dart';

ProviderContainer _container() => ProviderContainer(
      overrides: [
        // 실시간 구독은 테스트에서 켜지 않는다. 띄우는 쪽만 본다.
        notificationBannerSyncProvider.overrideWithValue(null),
      ],
    );

Widget _wrapHost(ProviderContainer container) => UncontrolledProviderScope(
      container: container,
      child: MaterialApp(
        theme: AppTheme.darkTheme,
        home: NotificationBannerHost(
          router: GoRouter(routes: [GoRoute(path: "/", builder: (_, __) => const SizedBox())]),
          child: Scaffold(body: Center(child: Text('아래 화면'))),
        ),
      ),
    );

BannerPayload _p(String id, String body) =>
    BannerPayload(id: id, type: 'dm', body: body, actorName: '빌런');

void main() {
  testWidgets('payload 가 들어오면 배너가 뜬다', (tester) async {
    final c = _container();
    addTearDown(c.dispose);
    await tester.pumpWidget(_wrapHost(c));
    expect(find.byType(NotificationBanner), findsNothing);

    c.read(bannerPayloadProvider.notifier).state = _p('n1', '안녕');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.byType(NotificationBanner), findsOneWidget);
    expect(find.text('안녕'), findsOneWidget);
    // 아래 화면은 계속 보인다 — 배너가 화면을 가로채지 않는다.
    expect(find.text('아래 화면'), findsOneWidget);
  });

  testWidgets('4초 뒤 스스로 사라진다', (tester) async {
    final c = _container();
    addTearDown(c.dispose);
    await tester.pumpWidget(_wrapHost(c));

    c.read(bannerPayloadProvider.notifier).state = _p('n1', '안녕');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.byType(NotificationBanner), findsOneWidget);

    await tester.pump(const Duration(seconds: 4));
    await tester.pumpAndSettle();
    expect(find.byType(NotificationBanner), findsNothing);
  });

  testWidgets('쓸어 올려 닫으면 즉시 트리에서 빠진다', (tester) async {
    // 애니메이션으로 올리면서 220ms 동안 남겨 두면, 그 사이의 어떤
    // 리빌드에서도 "A dismissed Dismissible widget is still part of the
    // tree" 가 터진다.
    final c = _container();
    addTearDown(c.dispose);
    await tester.pumpWidget(_wrapHost(c));

    c.read(bannerPayloadProvider.notifier).state = _p('n1', '안녕');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.byType(NotificationBanner), findsOneWidget);

    await tester.fling(find.text('안녕'), const Offset(0, -300), 1000);
    await tester.pump();

    // 쓸어 올린 직후 다음 알림이 온다 — 흔한 일이다. 닫힌 Dismissible 이
    // 아직 트리에 있으면 이 리빌드에서 터진다.
    c.read(bannerPayloadProvider.notifier).state = _p('n2', '두 번째');
    await tester.pump();
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('두 번째'), findsOneWidget);
  });

  testWidgets('새 알림은 줄 서지 않고 앞의 것을 교체한다', (tester) async {
    final c = _container();
    addTearDown(c.dispose);
    await tester.pumpWidget(_wrapHost(c));

    c.read(bannerPayloadProvider.notifier).state = _p('n1', '첫 번째');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    c.read(bannerPayloadProvider.notifier).state = _p('n2', '두 번째');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.byType(NotificationBanner), findsOneWidget);
    expect(find.text('두 번째'), findsOneWidget);
    expect(find.text('첫 번째'), findsNothing);
  });
}
