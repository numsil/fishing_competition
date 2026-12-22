import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lucide_icons/lucide_icons.dart';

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

  testWidgets('보낸 사람을 모르면 종류를 제목으로 쓴다', (tester) async {
    // 탈퇴·삭제로 actor 조인이 비면 이름이 없다. 굵은 줄을 통째로 빼면
    // 한 줄짜리가 되어 다른 배너와 높이가 달라지고 허전하다.
    await tester.pumpWidget(_wrap(NotificationBanner(
        payload: _payload(actorName: ''), onTap: () {}, onDismiss: () {})));
    expect(find.text('새 쪽지'), findsOneWidget);
    expect(find.text('안녕하세요'), findsOneWidget);
    expect(find.text(''), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('블라인드 결과 공개: 보낸 사람을 모르면 "결과 공개", 트로피', (tester) async {
    await tester.pumpWidget(_wrap(NotificationBanner(
        payload: _payload(type: 'league_result', actorName: '', body: "'봄 배스'"),
        onTap: () {},
        onDismiss: () {})));
    expect(find.text('결과 공개'), findsOneWidget);
    expect(find.byIcon(LucideIcons.trophy), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('본문이 길어도 두 줄까지만 그린다', (tester) async {
    // 한 줄로 자르면 긴 쪽지가 거의 아무 말도 못 전한다. 세 줄부터는
    // 배너가 화면을 많이 가린다.
    final long = '가' * 400;
    await tester.pumpWidget(_wrap(NotificationBanner(
        payload: _payload(body: long), onTap: () {}, onDismiss: () {})));
    final text = tester.widget<Text>(find.text(long));
    expect(text.maxLines, 2);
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
