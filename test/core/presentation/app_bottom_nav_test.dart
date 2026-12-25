import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fishing_competition/core/presentation/widgets/app_bottom_nav.dart';
import 'package:fishing_competition/core/theme/app_colors.dart';
import 'package:fishing_competition/core/theme/app_text_styles.dart';
import 'package:fishing_competition/core/theme/app_theme.dart';
import 'package:fishing_competition/core/presentation/widgets/winter_snowfall.dart';
import 'package:fishing_competition/core/utils/winter_season.dart';
import 'package:fishing_competition/core/widgets/app_tappable.dart';

Widget wrap({
  int activeIndex = 0,
  void Function(int)? onTabTap,
  VoidCallback? onCenterTap,
  VoidCallback? onCenterLongPress,
}) =>
    MaterialApp(
      theme: AppTheme.darkTheme,
      home: Scaffold(
        body: Align(
          alignment: Alignment.bottomCenter,
          child: AppBottomNav(
            activeIndex: activeIndex,
            onTabTap: onTabTap ?? (_) {},
            onCenterTap: onCenterTap ?? () {},
            onCenterLongPress: onCenterLongPress,
          ),
        ),
      ),
    );

void main() {
  group('탭 4개 + 중앙 버튼', () {
    testWidgets('탭 0·1·3·4 와 중앙 버튼이 그려진다 — 2는 FAB 자리라 없다', (tester) async {
      await tester.pumpWidget(wrap());

      for (final i in [0, 1, 3, 4]) {
        expect(find.byKey(Key('bottom-nav-tab-$i')), findsOneWidget,
            reason: '탭 $i 가 없다');
      }
      expect(find.byKey(const Key('bottom-nav-tab-2')), findsNothing);
      expect(find.byKey(const Key('bottom-nav-center')), findsOneWidget);
    });

    testWidgets('탭을 누르면 그 인덱스로 콜백이 온다', (tester) async {
      final taps = <int>[];
      await tester.pumpWidget(wrap(onTabTap: taps.add));

      for (final i in [0, 1, 3, 4]) {
        await tester.tap(find.byKey(Key('bottom-nav-tab-$i')));
        await tester.pumpAndSettle();
      }
      expect(taps, [0, 1, 3, 4]);
    });

    testWidgets('중앙 버튼은 onCenterTap 을 부른다 — onTabTap 이 아니다', (tester) async {
      var center = 0;
      final taps = <int>[];
      await tester.pumpWidget(
          wrap(onTabTap: taps.add, onCenterTap: () => center++));

      await tester.tap(find.byKey(const Key('bottom-nav-center')));
      await tester.pumpAndSettle();

      expect(center, 1);
      expect(taps, isEmpty);
    });

    testWidgets('중앙 버튼을 길게 누르면 onCenterLongPress, onCenterTap 은 안 불린다',
        (tester) async {
      var center = 0;
      var long = 0;
      await tester.pumpWidget(wrap(
          onCenterTap: () => center++, onCenterLongPress: () => long++));

      await tester.longPress(find.byKey(const Key('bottom-nav-center')));
      await tester.pumpAndSettle();

      expect(long, 1);
      expect(center, 0);
    });

    testWidgets('길게 누르기 콜백이 없어도 탭은 그대로 된다', (tester) async {
      var center = 0;
      await tester.pumpWidget(wrap(onCenterTap: () => center++));

      await tester.tap(find.byKey(const Key('bottom-nav-center')));
      await tester.pumpAndSettle();

      expect(center, 1);
    });
  });

  group('탭 영역 — 아이콘 여백도 눌린다', () {
    testWidgets('탭의 히트 영역이 48 이상이다 — 아이콘만 눌리면 안 된다', (tester) async {
      await tester.pumpWidget(wrap());

      for (final i in [0, 1, 3, 4]) {
        final size = tester.getSize(find.byKey(Key('bottom-nav-tab-$i')));
        expect(size.height, greaterThanOrEqualTo(48.0),
            reason: '탭 $i 높이가 ${size.height} 다');
        expect(size.width, greaterThanOrEqualTo(48.0),
            reason: '탭 $i 너비가 ${size.width} 다');
      }
    });

    testWidgets('탭 네 귀퉁이를 눌러도 콜백이 온다 — opaque 히트', (tester) async {
      final taps = <int>[];
      await tester.pumpWidget(wrap(onTabTap: taps.add));

      final r = tester.getRect(find.byKey(const Key('bottom-nav-tab-0')));
      // 경계에서 1px 안쪽 네 모서리
      for (final p in [
        Offset(r.left + 1, r.top + 1),
        Offset(r.right - 1, r.top + 1),
        Offset(r.left + 1, r.bottom - 1),
        Offset(r.right - 1, r.bottom - 1),
      ]) {
        await tester.tapAt(p);
        await tester.pumpAndSettle();
      }
      expect(taps, [0, 0, 0, 0]);
    });
  });

  group('활성 표시', () {
    testWidgets('활성 탭만 accent 색이다', (tester) async {
      await tester.pumpWidget(wrap(activeIndex: 1));

      Color iconColorOf(int i) => tester
          .widget<Icon>(find.descendant(
            of: find.byKey(Key('bottom-nav-tab-$i')),
            matching: find.byType(Icon),
          ))
          .color!;

      expect(iconColorOf(1), AppColors.accent);
      for (final i in [0, 3, 4]) {
        expect(iconColorOf(i), isNot(AppColors.accent), reason: '탭 $i');
      }
    });

    testWidgets('비활성 탭은 textSecondary 다 — 하드코딩 회색이 아니다', (tester) async {
      await tester.pumpWidget(wrap(activeIndex: 1));

      final c = tester
          .widget<Icon>(find.descendant(
            of: find.byKey(const Key('bottom-nav-tab-0')),
            matching: find.byType(Icon),
          ))
          .color;
      expect(c, AppColors.textSecondary);
    });

    testWidgets('활성 탭은 라벨이 더 굵다 — 색 말고 두 번째 신호', (tester) async {
      await tester.pumpWidget(wrap(activeIndex: 1));

      FontWeight weightOf(int i) => tester
          .widget<Text>(find.descendant(
            of: find.byKey(Key('bottom-nav-tab-$i')),
            matching: find.byType(Text),
          ))
          .style!
          .fontWeight!;

      expect(weightOf(1), FontWeight.w700);
      for (final i in [0, 3, 4]) {
        expect(weightOf(i), FontWeight.w500, reason: '탭 $i');
      }
      // 활성이 비활성보다 굵어야 한다 — 값이 바뀌어도 관계는 유지된다.
      expect(weightOf(1).value, greaterThan(weightOf(0).value));
    });
  });

  group('토큰 — 하드코딩이 남아 있지 않다', () {
    testWidgets('라벨이 AppTextStyles.label 의 크기를 쓴다', (tester) async {
      await tester.pumpWidget(wrap());

      final t = tester.widget<Text>(find.descendant(
        of: find.byKey(const Key('bottom-nav-tab-0')),
        matching: find.byType(Text),
      ));
      expect(t.style!.fontSize, AppTextStyles.label.fontSize);
      // 굵기는 활성 여부에 따라 달라지므로 여기서 고정하지 않는다 —
      // '활성 탭은 라벨이 더 굵다' 테스트가 본다.
    });

    testWidgets('라벨 자간을 0 으로 눌렀다 — 한글이 벌어지면 안 된다', (tester) async {
      await tester.pumpWidget(wrap());

      final t = tester.widget<Text>(find.descendant(
        of: find.byKey(const Key('bottom-nav-tab-0')),
        matching: find.byType(Text),
      ));
      // label 토큰은 자간 0 이다 (Task 7 에서 0.9 → 0). 네비 라벨은 한글이라
      // 양의 자간을 주면 흩어져 보인다.
      expect(AppTextStyles.label.letterSpacing, isNull);
      expect(t.style!.letterSpacing, isNull);
    });

    testWidgets('네비바 면이 surface1 이다', (tester) async {
      await tester.pumpWidget(wrap());

      final box = tester.widget<Container>(
        find.byKey(const Key('bottom-nav-bar-surface')),
      );
      expect((box.decoration as BoxDecoration).color, AppColors.surface1);
    });

    testWidgets('중앙 버튼에 glow 가 없다 — boxShadow 를 쓰지 않는다', (tester) async {
      await tester.pumpWidget(wrap());

      final containers = tester
          .widgetList<Container>(find.descendant(
            of: find.byKey(const Key('bottom-nav-center')),
            matching: find.byType(Container),
          ))
          .toList();
      for (final c in containers) {
        final d = c.decoration;
        if (d is BoxDecoration) {
          expect(d.boxShadow, anyOf(isNull, isEmpty),
              reason: 'FAB 에 glow 가 남아 있다');
        }
      }
    });
  });

  group('탭·중앙 버튼이 AppTappable 을 쓴다', () {
    testWidgets('raw GestureDetector 를 직접 쓰지 않는다', (tester) async {
      await tester.pumpWidget(wrap());

      // 탭 4개 + 중앙 1개 = 5개가 AppTappable 이어야 한다.
      expect(find.byType(AppTappable), findsNWidgets(5));
    });
  });

  group('겨울 장식', () {
    late DateTime Function() saved;
    setUp(() => saved = WinterSeason.debugNow);
    tearDown(() => WinterSeason.debugNow = saved);

    Finder centerSnow() => find.descendant(
        of: find.byKey(const Key('bottom-nav-center')),
        matching: find.byType(WinterSnowfall));

    String centerAsset(WidgetTester tester) {
      final img = tester.widget<Image>(find.descendant(
          of: find.byKey(const Key('bottom-nav-center')),
          matching: find.byType(Image)));
      return (img.image as AssetImage).assetName;
    }

    testWidgets('12~2월에는 가운데 버튼이 눈 오는 그림이다', (tester) async {
      WinterSeason.debugNow = () => DateTime(2027, 1, 10);
      await tester.pumpWidget(wrap());
      expect(centerAsset(tester), 'assets/images/nak_icon_winter.png');
    });

    testWidgets('그 밖의 달에는 원래 그림이다', (tester) async {
      WinterSeason.debugNow = () => DateTime(2027, 6, 10);
      await tester.pumpWidget(wrap());
      expect(centerAsset(tester), 'assets/images/nak_icon.png');
    });

    testWidgets('12~2월에는 가운데 버튼 안에 눈이 내린다', (tester) async {
      WinterSeason.debugNow = () => DateTime(2027, 1, 10);
      await tester.pumpWidget(wrap());
      expect(centerSnow(), findsOneWidget);
      expect(tester.widget<WinterSnowfall>(centerSnow()).place, SnowPlace.button);
    });

    testWidgets('그 밖의 달에는 버튼 안에 눈이 없다', (tester) async {
      WinterSeason.debugNow = () => DateTime(2027, 6, 10);
      await tester.pumpWidget(wrap());
      expect(centerSnow(), findsNothing);
    });

    testWidgets('눈이 내려도 가운데 버튼이 눌린다', (tester) async {
      WinterSeason.debugNow = () => DateTime(2027, 1, 10);
      var center = 0;
      await tester.pumpWidget(wrap(onCenterTap: () => center++));
      await tester.tap(find.byKey(const Key('bottom-nav-center')));
      // 눈이 계속 내려서 움직임이 멈추길 기다리면 끝나지 않는다.
      await tester.pump(const Duration(milliseconds: 300));
      expect(center, 1);
    });
  });
}
