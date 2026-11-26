import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fishing_competition/core/theme/app_theme.dart';
import 'package:fishing_competition/core/widgets/app_tappable.dart';

/// 위젯 테스트 공용 래퍼. 앱 테마를 씌워 실제 렌더 조건과 맞춘다.
Widget wrap(Widget child, {Size? size}) => MaterialApp(
      theme: AppTheme.darkTheme,
      home: Scaffold(
        body: Center(
          child: size == null
              ? child
              : SizedBox(width: size.width, height: size.height, child: child),
        ),
      ),
    );

void main() {
  // Transform.scale 은 z 축 배율이 1.0 이라 getMaxScaleOnAxis() 는 축소 시에도
  // 항상 1.0 을 돌려준다. x 축 배율(storage[0])로 비교해야 의미가 있다.
  group('탭', () {
    testWidgets('탭하면 onTap 이 호출된다', (tester) async {
      var taps = 0;
      await tester.pumpWidget(wrap(AppTappable(
        onTap: () => taps++,
        child: const Text('눌러'),
      )));

      await tester.tap(find.text('눌러'));
      await tester.pumpAndSettle();

      expect(taps, 1);
    });

    testWidgets('길게 누르면 onLongPress 가 호출된다', (tester) async {
      var longs = 0;
      await tester.pumpWidget(wrap(AppTappable(
        onLongPress: () => longs++,
        child: const Text('눌러'),
      )));

      await tester.longPress(find.text('눌러'));
      await tester.pumpAndSettle();

      expect(longs, 1);
    });
  });

  group('비활성 — 한 곳에서 정의해 앱 전체에 적용된다', () {
    testWidgets('enabled false 면 탭해도 onTap 이 호출되지 않는다', (tester) async {
      var taps = 0;
      await tester.pumpWidget(wrap(AppTappable(
        enabled: false,
        onTap: () => taps++,
        child: const Text('눌러'),
      )));

      await tester.tap(find.text('눌러'));
      await tester.pumpAndSettle();

      expect(taps, 0);
    });

    testWidgets('onTap 이 null 이면 비활성이다', (tester) async {
      await tester.pumpWidget(wrap(const AppTappable(
        onTap: null,
        child: Text('눌러'),
      )));

      final opacity = tester.widget<Opacity>(
        find.ancestor(of: find.text('눌러'), matching: find.byType(Opacity)).first,
      );
      expect(opacity.opacity, 0.45);
    });

    testWidgets('활성이면 불투명도가 1.0 이다', (tester) async {
      await tester.pumpWidget(wrap(AppTappable(
        onTap: () {},
        child: const Text('눌러'),
      )));

      final opacity = tester.widget<Opacity>(
        find.ancestor(of: find.text('눌러'), matching: find.byType(Opacity)).first,
      );
      expect(opacity.opacity, 1.0);
    });
  });

  group('눌림 — Material 리플 대신 scale + 오버레이', () {
    testWidgets('Material InkWell 을 쓰지 않는다 — 리플은 기본 앱 신호다', (tester) async {
      await tester.pumpWidget(wrap(AppTappable(
        onTap: () {},
        child: const Text('눌러'),
      )));

      expect(find.byType(InkWell), findsNothing);
      expect(find.byType(InkResponse), findsNothing);
    });

    testWidgets('누르는 동안 scale 이 1.0 미만으로 줄어든다', (tester) async {
      await tester.pumpWidget(wrap(AppTappable(
        onTap: () {},
        child: const Text('눌러'),
      )));

      final gesture = await tester.startGesture(tester.getCenter(find.text('눌러')));
      // 120ms: tapDown 지연(kPressTimeout 100ms) 경과 → 애니메이션 시작.
      // 60ms 추가: AppDurations.instant 동안 실제로 줄어들 시간을 준다.
      await tester.pump(const Duration(milliseconds: 120));
      await tester.pump(const Duration(milliseconds: 60));

      final t = tester.widget<Transform>(
        find.ancestor(of: find.text('눌러'), matching: find.byType(Transform)).first,
      );
      expect(t.transform.storage[0], lessThan(1.0));

      await gesture.up();
      await tester.pumpAndSettle();
    });

    testWidgets('떼면 scale 이 1.0 으로 돌아온다', (tester) async {
      await tester.pumpWidget(wrap(AppTappable(
        onTap: () {},
        child: const Text('눌러'),
      )));

      final gesture = await tester.startGesture(tester.getCenter(find.text('눌러')));
      await tester.pump(const Duration(milliseconds: 120));
      await tester.pump(const Duration(milliseconds: 60));
      final pressed = tester.widget<Transform>(
        find.ancestor(of: find.text('눌러'), matching: find.byType(Transform)).first,
      );
      expect(pressed.transform.storage[0], lessThan(1.0)); // 복귀 전제: 실제로 줄어든 상태
      await gesture.up();
      await tester.pumpAndSettle();

      final t = tester.widget<Transform>(
        find.ancestor(of: find.text('눌러'), matching: find.byType(Transform)).first,
      );
      expect(t.transform.storage[0], closeTo(1.0, 0.001));
    });

    testWidgets('비활성이면 눌러도 scale 이 변하지 않는다', (tester) async {
      await tester.pumpWidget(wrap(const AppTappable(
        onTap: null,
        child: Text('눌러'),
      )));

      final gesture = await tester.startGesture(tester.getCenter(find.text('눌러')));
      await tester.pump(const Duration(milliseconds: 120));

      final t = tester.widget<Transform>(
        find.ancestor(of: find.text('눌러'), matching: find.byType(Transform)).first,
      );
      expect(t.transform.storage[0], closeTo(1.0, 0.001));

      await gesture.up();
      await tester.pumpAndSettle();
    });
  });

  group('최소 히트영역 44×44 — 작은 아이콘도 누를 수 있어야 한다', () {
    testWidgets('12×12 자식도 탭 영역이 44×44 이상이다', (tester) async {
      await tester.pumpWidget(wrap(AppTappable(
        onTap: () {},
        child: const SizedBox(width: 12, height: 12),
      )));

      final size = tester.getSize(find.byType(AppTappable));
      expect(size.width, greaterThanOrEqualTo(44.0));
      expect(size.height, greaterThanOrEqualTo(44.0));
    });

    testWidgets('44 보다 큰 자식은 그대로 둔다 — 레이아웃을 왜곡하지 않는다', (tester) async {
      await tester.pumpWidget(wrap(AppTappable(
        onTap: () {},
        child: const SizedBox(width: 200, height: 60),
      )));

      final size = tester.getSize(find.byType(AppTappable));
      expect(size.width, 200.0);
      expect(size.height, 60.0);
    });

    testWidgets('minHitSize 0 이면 확장하지 않는다 — 리스트 로우처럼 전체폭인 경우', (tester) async {
      await tester.pumpWidget(wrap(AppTappable(
        onTap: () {},
        minHitSize: 0,
        child: const SizedBox(width: 12, height: 12),
      )));

      final size = tester.getSize(find.byType(AppTappable));
      expect(size.width, 12.0);
      expect(size.height, 12.0);
    });

    testWidgets('자식 영역 밖(히트영역 안)을 눌러도 onTap 이 호출된다', (tester) async {
      var taps = 0;
      await tester.pumpWidget(wrap(AppTappable(
        onTap: () => taps++,
        child: const SizedBox(width: 12, height: 12),
      )));

      // 중심에서 18px 벗어난 지점 — 자식(12px) 밖, 히트영역(44px) 안
      final center = tester.getCenter(find.byType(AppTappable));
      await tester.tapAt(center + const Offset(18, 18));
      await tester.pumpAndSettle();

      expect(taps, 1);
    });
  });

  group('레이아웃·피드백 회귀', () {
    testWidgets('타이트 제약을 보존한다 — 내용에 맞춰 줄어드는 자식이 전체폭을 채운다',
        (tester) async {
      final childKey = GlobalKey();
      await tester.pumpWidget(MaterialApp(
        theme: AppTheme.darkTheme,
        home: Scaffold(
          body: Align(
            alignment: Alignment.topLeft,
            child: SizedBox(
              width: 300,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  AppTappable(
                    minHitSize: 0,
                    onTap: () {},
                    child: DecoratedBox(
                      key: childKey,
                      decoration: const BoxDecoration(color: Colors.red),
                      child: const Padding(
                        padding: EdgeInsets.all(8),
                        child: Text('짧은 글'),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ));

      expect(tester.getSize(find.byKey(childKey)).width, 300.0);
    });

    testWidgets('히트영역 확장은 자식을 늘리지 않는다 — 12×12 는 44×44 안에서 12×12',
        (tester) async {
      final childKey = GlobalKey();
      await tester.pumpWidget(wrap(AppTappable(
        onTap: () {},
        child: SizedBox(key: childKey, width: 12, height: 12),
      )));

      expect(tester.getSize(find.byType(AppTappable)), const Size(44, 44));
      expect(tester.getSize(find.byKey(childKey)), const Size(12, 12));
    });

    testWidgets('빠른 탭에도 눌림이 화면에 그려진다', (tester) async {
      await tester.pumpWidget(wrap(AppTappable(
        onTap: () {},
        child: const Text('눌러'),
      )));

      await tester.tap(find.text('눌러'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 30));

      final t = tester.widget<Transform>(
        find.ancestor(of: find.text('눌러'), matching: find.byType(Transform)).first,
      );
      expect(t.transform.storage[0], lessThan(1.0));

      await tester.pumpAndSettle();
      final after = tester.widget<Transform>(
        find.ancestor(of: find.text('눌러'), matching: find.byType(Transform)).first,
      );
      expect(after.transform.storage[0], closeTo(1.0, 0.001));
    });

    testWidgets('누른 채로 비활성이 되어도 뗀 뒤 눌림이 풀린다', (tester) async {
      Widget build(bool enabled) => wrap(AppTappable(
            enabled: enabled,
            onTap: () {},
            child: const Text('눌러'),
          ));

      await tester.pumpWidget(build(true));
      final gesture = await tester.startGesture(tester.getCenter(find.text('눌러')));
      await tester.pump(const Duration(milliseconds: 120));
      await tester.pump(const Duration(milliseconds: 60));

      await tester.pumpWidget(build(false));
      await gesture.up();
      await tester.pumpAndSettle();

      final t = tester.widget<Transform>(
        find.ancestor(of: find.text('눌러'), matching: find.byType(Transform)).first,
      );
      expect(t.transform.storage[0], closeTo(1.0, 0.001));
    });
  });

  group('비활성 접근성·히트 테스트', () {
    testWidgets('비활성은 시맨틱 탭 액션을 노출하지 않고, 활성은 노출한다', (tester) async {
      final handle = tester.ensureSemantics();

      await tester.pumpWidget(wrap(AppTappable(
        enabled: false,
        onTap: () {},
        child: const Text('눌러'),
      )));
      final disabled = tester.getSemantics(find.byType(AppTappable));
      expect(disabled.getSemanticsData().hasAction(SemanticsAction.tap), isFalse);

      await tester.pumpWidget(wrap(AppTappable(
        onTap: () {},
        child: const Text('눌러'),
      )));
      final enabled = tester.getSemantics(find.byType(AppTappable));
      expect(enabled.getSemanticsData().hasAction(SemanticsAction.tap), isTrue);

      handle.dispose();
    });

    testWidgets('비활성은 아래 위젯으로 탭을 흘리지 않는다 (opaque 유지)', (tester) async {
      var beneath = 0;
      var disabledTaps = 0;
      await tester.pumpWidget(wrap(Stack(
        children: [
          GestureDetector(
            onTap: () => beneath++,
            child: const SizedBox(width: 100, height: 100),
          ),
          AppTappable(
            enabled: false,
            minHitSize: 0,
            onTap: () => disabledTaps++,
            child: const SizedBox(width: 100, height: 100),
          ),
        ],
      )));

      await tester.tapAt(tester.getCenter(find.byType(AppTappable)));
      await tester.pumpAndSettle();

      expect(beneath, 0);
      expect(disabledTaps, 0);
    });
  });
}
