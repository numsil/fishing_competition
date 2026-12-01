import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:fishing_competition/core/notifications/notification_banner.dart';
import 'package:fishing_competition/core/theme/app_theme.dart';

BannerPayload _payload({
  String body = '안녕하세요',
  String actorName = '빌런',
  String type = 'dm',
}) =>
    BannerPayload(id: 'n1', type: type, body: body, actorName: actorName);

Widget _wrap(Widget child) => MaterialApp(
      theme: AppTheme.darkTheme,
      home: Scaffold(body: Align(alignment: Alignment.topCenter, child: child)),
    );

void main() {
  testWidgets('보낸 사람과 본문을 보여준다', (tester) async {
    await tester.pumpWidget(_wrap(NotificationBanner(
        payload: _payload(), onTap: () {}, onDismiss: () {})));
    expect(find.text('빌런'), findsOneWidget);
    expect(find.text('안녕하세요'), findsOneWidget);
  });

  testWidgets('보낸 사람이 없으면 이름 줄을 그리지 않는다', (tester) async {
    // 탈퇴·삭제로 actor 조인이 비면 이름이 없다. 빈칸이 뜨면 안 된다.
    await tester.pumpWidget(_wrap(NotificationBanner(
        payload: _payload(actorName: ''), onTap: () {}, onDismiss: () {})));
    expect(find.text('안녕하세요'), findsOneWidget);
    expect(find.text(''), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('본문이 길어도 한 줄로만 그린다', (tester) async {
    final long = '가' * 400;
    await tester.pumpWidget(_wrap(NotificationBanner(
        payload: _payload(body: long), onTap: () {}, onDismiss: () {})));
    final text = tester.widget<Text>(find.text(long));
    expect(text.maxLines, 1);
    expect(text.overflow, TextOverflow.ellipsis);
    expect(tester.takeException(), isNull);
  });

  testWidgets('탭하면 onTap 이 불린다', (tester) async {
    var tapped = false;
    await tester.pumpWidget(_wrap(NotificationBanner(
        payload: _payload(), onTap: () => tapped = true, onDismiss: () {})));
    await tester.tap(find.text('안녕하세요'));
    await tester.pumpAndSettle();
    expect(tapped, isTrue);
  });

  testWidgets('위로 쓸어 올리면 onDismiss 가 불린다', (tester) async {
    var dismissed = false;
    await tester.pumpWidget(_wrap(NotificationBanner(
        payload: _payload(), onTap: () {}, onDismiss: () => dismissed = true)));
    await tester.fling(find.text('안녕하세요'), const Offset(0, -300), 1000);
    await tester.pumpAndSettle();
    expect(dismissed, isTrue);
  });

  testWidgets('배너 — 다크', (tester) async {
    tester.view.physicalSize = const Size(390 * 3, 160 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(_wrap(NotificationBanner(
        payload: _payload(), onTap: () {}, onDismiss: () {})));
    await expectLater(find.byType(NotificationBanner),
        matchesGoldenFile('goldens/notification_banner.png'));
  });
}
