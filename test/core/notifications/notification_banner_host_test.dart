import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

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
        home: const NotificationBannerHost(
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
