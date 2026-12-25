import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fishing_competition/features/feed/presentation/widgets/winter_snowfall.dart';

Widget wrap(Widget child, {bool stillMotion = false}) => MediaQuery(
      data: MediaQueryData(disableAnimations: stillMotion),
      child: Directionality(textDirection: TextDirection.ltr, child: child),
    );

/// 눈을 그리는 붓. 다시 그릴 때마다 듣는 이에게 알린다.
CustomPainter painterOf(WidgetTester tester) => tester
    .widget<CustomPaint>(find.descendant(
        of: find.byType(WinterSnowfall), matching: find.byType(CustomPaint)))
    .painter!;

void main() {
  group('움직임', () {
    testWidgets('보통은 눈이 내린다 — 화면에서 빠지면 멈춘다', (tester) async {
      await tester.pumpWidget(wrap(const SizedBox(
          width: 390, height: 150, child: WinterSnowfall())));
      expect(tester.hasRunningAnimations, isTrue);

      await tester.pumpWidget(wrap(const SizedBox()));
      expect(tester.hasRunningAnimations, isFalse);
    });

    // 피드는 가장 오래 머무는 화면이다. 화면이 1초에 120번 바뀌는 폰에서
    // 눈 때문에 120번씩 다시 그리면 보고만 있어도 폰이 계속 일한다.
    // 눈은 느리게 내려서 30번이면 눈으로는 차이가 없다.
    testWidgets('1초에 30번쯤만 다시 그린다 — 배터리를 아낀다', (tester) async {
      await tester.pumpWidget(wrap(const SizedBox(
          width: 390, height: 150, child: WinterSnowfall())));
      var repaints = 0;
      painterOf(tester).addListener(() => repaints++);

      for (var i = 0; i < 120; i++) {
        await tester.pump(const Duration(microseconds: 8333));
      }
      expect(repaints, inInclusiveRange(25, 40));
    });

    testWidgets('다른 화면에 가려져 있으면 다시 그리지 않는다', (tester) async {
      await tester.pumpWidget(wrap(const TickerMode(
          enabled: false,
          child: SizedBox(width: 390, height: 150, child: WinterSnowfall()))));
      var repaints = 0;
      painterOf(tester).addListener(() => repaints++);

      for (var i = 0; i < 60; i++) {
        await tester.pump(const Duration(milliseconds: 16));
      }
      expect(repaints, 0);
    });

    testWidgets('폰에서 움직임 줄이기를 켠 사람에게는 눈이 멈춰 있다', (tester) async {
      await tester.pumpWidget(wrap(
          const SizedBox(width: 390, height: 150, child: WinterSnowfall()),
          stillMotion: true));
      expect(tester.hasRunningAnimations, isFalse);
      expect(find.byType(CustomPaint), findsWidgets);
    });
  });

  testWidgets('눈이 위에 있어도 아래 버튼이 눌린다', (tester) async {
    var taps = 0;
    await tester.pumpWidget(wrap(Stack(children: [
      Positioned.fill(
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => taps++,
        ),
      ),
      const Positioned.fill(child: WinterSnowfall()),
    ])));

    await tester.tapAt(const Offset(100, 60));
    expect(taps, 1);
  });

  group('눈송이 위치', () {
    const size = Size(390, 150);
    const flake = SnowFlake(
        x: 0.5, y: 0.2, speed: 20, radius: 2, alpha: 0.8, sway: 0, swayHz: 0.3, phase: 0);

    test('시간이 지나면 아래로 내려간다', () {
      final a = snowflakePosition(flake, 0, size);
      final b = snowflakePosition(flake, 1, size);
      expect(b.dy - a.dy, closeTo(20, 1e-9));
      expect(b.dx, a.dx);
    });

    test('바닥을 지나면 다시 위에서 내려온다 — 한 바퀴 뒤 같은 자리', () {
      final span = size.height + 2 * snowMargin;
      final a = snowflakePosition(flake, 0, size);
      final b = snowflakePosition(flake, span / flake.speed, size);
      expect(b.dy, closeTo(a.dy, 1e-6));
      for (var t = 0.0; t < 20; t += 0.25) {
        final y = snowflakePosition(flake, t, size).dy;
        expect(y, inInclusiveRange(-snowMargin, size.height + snowMargin));
      }
    });

    test('위쪽에서는 또렷하고 맨 아래(탭 줄)로 가면 사라진다', () {
      expect(snowflakeFade(0, size.height), 1);
      expect(snowflakeFade(size.height * 0.5, size.height), 1);
      expect(snowflakeFade(size.height, size.height), 0);
      expect(snowflakeFade(size.height * 0.8, size.height),
          inExclusiveRange(0, 1));
    });

    test('눈송이 모양은 매번 같다 — 화면을 다시 열어도 갑자기 바뀌지 않는다', () {
      expect(winterFlakes, hasLength(greaterThan(10)));
      expect(winterFlakes.first, buildWinterFlakes().first);
    });
  });
}
