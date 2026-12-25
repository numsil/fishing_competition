import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fishing_competition/core/presentation/widgets/winter_snowfall.dart';

Widget wrap(Widget child, {bool stillMotion = false}) => MediaQuery(
      data: MediaQueryData(disableAnimations: stillMotion),
      child: Directionality(textDirection: TextDirection.ltr, child: child),
    );

const header = SizedBox(width: 390, height: 150, child: WinterSnowfall());
const button = SizedBox(width: 68, height: 68, child: WinterSnowfall.button());

/// 눈을 그리는 붓들. 다시 그릴 때마다 듣는 이에게 알린다.
List<CustomPainter> paintersOf(WidgetTester tester) => tester
    .widgetList<CustomPaint>(find.descendant(
        of: find.byType(WinterSnowfall), matching: find.byType(CustomPaint)))
    .map((c) => c.painter!)
    .toList();

/// 120Hz 폰처럼 8ms 마다 한 장씩 1초 동안 그리고, 눈을 다시 그린 장 수를 센다.
Future<int> framesWithSnowIn1s(WidgetTester tester) async {
  var painted = false;
  for (final p in paintersOf(tester)) {
    p.addListener(() => painted = true);
  }
  var frames = 0;
  for (var i = 0; i < 120; i++) {
    painted = false;
    await tester.pump(const Duration(microseconds: 8333));
    if (painted) frames++;
  }
  return frames;
}

void main() {
  group('움직임', () {
    testWidgets('보통은 눈이 내린다 — 화면에서 빠지면 멈춘다', (tester) async {
      await tester.pumpWidget(wrap(header));
      expect(tester.hasRunningAnimations, isTrue);

      await tester.pumpWidget(wrap(const SizedBox()));
      expect(tester.hasRunningAnimations, isFalse);
    });

    // 피드는 가장 오래 머무는 화면이고, 가운데 버튼은 모든 화면에 있다.
    // 화면이 1초에 120번 바뀌는 폰에서 눈 때문에 120번씩 다시 그리면
    // 보고만 있어도 폰이 계속 일한다. 눈은 느리게 내려서 30번이면 충분하다.
    testWidgets('1초에 30번쯤만 다시 그린다 — 배터리를 아낀다', (tester) async {
      await tester.pumpWidget(wrap(header));
      expect(await framesWithSnowIn1s(tester), inInclusiveRange(25, 40));
    });

    testWidgets('피드 눈과 버튼 눈이 같은 순간에 함께 그려진다 — 둘이 있어도 더 자주 그리지 않는다',
        (tester) async {
      await tester.pumpWidget(wrap(const Column(children: [header, button])));
      expect(paintersOf(tester), hasLength(2));
      expect(await framesWithSnowIn1s(tester), inInclusiveRange(25, 40));
    });

    testWidgets('다른 화면에 가려져 있으면 다시 그리지 않는다', (tester) async {
      await tester.pumpWidget(
          wrap(const TickerMode(enabled: false, child: header)));
      expect(await framesWithSnowIn1s(tester), 0);
    });

    testWidgets('폰에서 움직임 줄이기를 켠 사람에게는 눈이 멈춰 있다', (tester) async {
      await tester.pumpWidget(
          wrap(const Column(children: [header, button]), stillMotion: true));
      expect(tester.hasRunningAnimations, isFalse);
      expect(paintersOf(tester), hasLength(2));
      expect(await framesWithSnowIn1s(tester), 0);
    });

    // 아이폰은 '동작 줄이기'를 위의 애니메이션 끄기 값이 아니라 따로
    // (reduceMotion) 알려 준다. 12/25 에 이것만 보지 않아 눈이 계속 내렸다.
    testWidgets('아이폰에서 동작 줄이기를 켠 사람에게도 눈이 멈춰 있다', (tester) async {
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(reduceMotion: true);
      addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);

      await tester.pumpWidget(wrap(const Column(children: [header, button])));
      expect(tester.hasRunningAnimations, isFalse);
      expect(await framesWithSnowIn1s(tester), 0);
    });

    testWidgets('보는 중에 동작 줄이기를 켜면 멈추고, 끄면 다시 내린다', (tester) async {
      addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
      await tester.pumpWidget(wrap(const Column(children: [header, button])));
      expect(await framesWithSnowIn1s(tester), inInclusiveRange(25, 40));

      tester.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(reduceMotion: true);
      await tester.pump();
      expect(await framesWithSnowIn1s(tester), 0);

      tester.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures();
      await tester.pump();
      expect(await framesWithSnowIn1s(tester), inInclusiveRange(25, 40));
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
      const Positioned(left: 0, top: 0, width: 68, height: 68,
          child: WinterSnowfall.button()),
    ])));

    await tester.tapAt(const Offset(100, 60));
    await tester.tapAt(const Offset(34, 34));
    expect(taps, 2);
  });

  test('다음 박자까지 남은 시간 — 1초를 30칸으로 나눈 칸의 끝까지', () {
    const beat = 33333;
    expect(snowBeat, const Duration(microseconds: beat));
    expect(untilNextSnowBeat(const Duration(milliseconds: 10)),
        const Duration(microseconds: beat - 10000));
    // 칸 끝에 딱 맞으면 다음 칸 끝까지 한 칸을 쉰다.
    expect(untilNextSnowBeat(const Duration(microseconds: beat * 7)),
        snowBeat);
  });

  group('피드 맨 위 눈송이', () {
    const size = Size(390, 150);
    const flake = SnowFlake(
        x: 0.5, y: 0.2, speed: 20, radius: 2, alpha: 0.8, sway: 0, swayHz: 0.3, phase: 0);

    test('시간이 지나면 아래로 내려간다', () {
      final a = headerSnow.position(flake, 0, size);
      final b = headerSnow.position(flake, 1, size);
      expect(b.dy - a.dy, closeTo(20, 1e-9));
      expect(b.dx, a.dx);
    });

    test('바닥을 지나면 다시 위에서 내려온다 — 한 바퀴 뒤 같은 자리', () {
      final margin = headerSnow.margin;
      final span = size.height + 2 * margin;
      final a = headerSnow.position(flake, 0, size);
      final b = headerSnow.position(flake, span / flake.speed, size);
      expect(b.dy, closeTo(a.dy, 1e-6));
      for (var t = 0.0; t < 20; t += 0.25) {
        final y = headerSnow.position(flake, t, size).dy;
        expect(y, inInclusiveRange(-margin, size.height + margin));
      }
    });

    test('위쪽에서는 또렷하고 맨 아래(탭 줄)로 가면 사라진다', () {
      expect(headerSnow.fade(0, size.height), 1);
      expect(headerSnow.fade(size.height * 0.5, size.height), 1);
      expect(headerSnow.fade(size.height, size.height), 0);
      expect(headerSnow.fade(size.height * 0.8, size.height),
          inExclusiveRange(0, 1));
    });

    test('눈송이 모양은 매번 같다 — 화면을 다시 열어도 갑자기 바뀌지 않는다', () {
      expect(headerSnow.flakes, hasLength(24));
      expect(headerSnow.flakes.first, buildHeaderFlakes().first);
    });

    // 12/25 사용자가 폰에서 보고 "좀 더 빨리" → 미리보기에서 2배를 골랐다.
    test('빠르기는 1초에 24~44pt — 처음(12~22)의 2배', () {
      for (final f in headerSnow.flakes) {
        expect(f.speed, inInclusiveRange(24, 44));
      }
    });
  });

  group('가운데 버튼 눈송이', () {
    const h = 68.0;

    test('아래 쌓인 눈에 닿으며 사라진다 — 그림의 쌓인 눈은 높이 82% 부터', () {
      expect(buttonSnow.fade(0, h), 1);
      expect(buttonSnow.fade(h * 0.5, h), 1);
      expect(buttonSnow.fade(h * 0.7, h), inExclusiveRange(0, 1));
      expect(buttonSnow.fade(h * 0.8, h), 0);
    });

    test('동그라미 가장자리에 붙지 않는다 — 버튼은 동그랗게 잘린다', () {
      for (final f in buttonSnow.flakes) {
        expect(f.x, inInclusiveRange(0.12, 0.88));
      }
    });

    test('10개이고 매번 같다', () {
      expect(buttonSnow.flakes, hasLength(10));
      expect(buttonSnow.flakes.first, buildButtonFlakes().first);
    });

    test('빠르기는 1초에 16~25pt — 처음(8~12.5)의 2배, 버튼을 3초쯤에 지나간다', () {
      for (final f in buttonSnow.flakes) {
        expect(f.speed, inInclusiveRange(16, 25));
      }
    });

    test('밝은 버튼 위에서도 보이게 눈송이에 옅은 테두리가 있다 — 피드는 어두워서 없다', () {
      expect(buttonSnow.halo, isTrue);
      expect(headerSnow.halo, isFalse);
    });
  });
}
