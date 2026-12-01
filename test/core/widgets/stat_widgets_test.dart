import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fishing_competition/core/theme/app_colors.dart';
import 'package:fishing_competition/core/theme/app_text_styles.dart';
import 'package:fishing_competition/core/theme/app_theme.dart';
import 'package:fishing_competition/core/widgets/stat_block.dart';
import 'package:fishing_competition/core/widgets/status_dot.dart';

Widget wrap(Widget child, {double? width}) => MaterialApp(
      theme: AppTheme.darkTheme,
      home: Scaffold(
        body: Center(
          child: width == null ? child : SizedBox(width: width, child: child),
        ),
      ),
    );

void main() {
  group('StatusDot — 색 틴트 칩을 대체한다 (빨강 1겹)', () {
    testWidgets('6px 점 + 텍스트 구조다', (tester) async {
      await tester.pumpWidget(wrap(const StatusDot(label: '거부')));

      final dot = find.byKey(const Key('status-dot'));
      expect(dot, findsOneWidget);
      expect(tester.getSize(dot), const Size(6, 6));
      expect(find.text('거부'), findsOneWidget);
    });

    testWidgets('점만 색을 갖고 텍스트는 중성색이다 — 과장 방지', (tester) async {
      await tester.pumpWidget(wrap(const StatusDot(
        label: '거부',
        status: StatusKind.danger,
      )));

      final box = tester.widget<DecoratedBox>(
        find.descendant(
          of: find.byKey(const Key('status-dot')),
          matching: find.byType(DecoratedBox),
        ).first,
      );
      expect((box.decoration as BoxDecoration).color, AppColors.danger);

      // 텍스트는 절대 빨강이 아니다
      final t = tester.widget<Text>(find.text('거부'));
      expect(t.style?.color, AppColors.textSecondary);
      expect(t.style?.color, isNot(AppColors.danger));
    });

    testWidgets('배경 틴트와 테두리가 없다 — 칩이 아니다', (tester) async {
      await tester.pumpWidget(wrap(const StatusDot(
        label: '거부',
        status: StatusKind.danger,
      )));

      final boxes = find.descendant(
        of: find.byType(StatusDot),
        matching: find.byType(DecoratedBox),
      );
      // 점 하나만 DecoratedBox 다. 칩 배경이 추가로 있으면 2개가 된다.
      expect(tester.widgetList(boxes).length, 1);
    });

    testWidgets('4가지 status 가 각각 다른 색이다', (tester) async {
      expect(StatusDot.colorOf(StatusKind.danger), AppColors.danger);
      expect(StatusDot.colorOf(StatusKind.warning), AppColors.warning);
      expect(StatusDot.colorOf(StatusKind.success), AppColors.success);
      expect(StatusDot.colorOf(StatusKind.neutral), AppColors.textSecondary);

      final colors = StatusKind.values.map(StatusDot.colorOf).toSet();
      expect(colors.length, 4);
    });

    testWidgets('모든 status 에서 텍스트 색이 같다 — 색은 점만 전달한다', (tester) async {
      for (final s in StatusKind.values) {
        await tester.pumpWidget(wrap(StatusDot(label: '상태', status: s)));
        expect(tester.widget<Text>(find.text('상태')).style?.color,
            AppColors.textSecondary,
            reason: '$s 에서 텍스트 색이 달라졌다');
      }
    });

    testWidgets('텍스트가 bodySm w600 이다', (tester) async {
      await tester.pumpWidget(wrap(const StatusDot(label: '거부')));

      final t = tester.widget<Text>(find.text('거부'));
      expect(t.style?.fontSize, AppTextStyles.bodySm.fontSize);
      expect(t.style?.fontWeight, FontWeight.w600);
    });
  });

  group('StatBlock — 균등분할 스탯을 대체한다', () {
    testWidgets('값 / 단위 / 라벨이 렌더된다', (tester) async {
      await tester.pumpWidget(wrap(const StatBlock(
        value: '47',
        unit: '마리',
        label: '총 마리수',
      )));

      expect(find.text('47'), findsOneWidget);
      expect(find.text('마리'), findsOneWidget);
      expect(find.text('총 마리수'), findsOneWidget);
    });

    testWidgets('unit 이 없으면 렌더하지 않는다', (tester) async {
      await tester.pumpWidget(wrap(const StatBlock(value: '47', label: '마리수')));
      expect(find.byType(Text), findsNWidgets(2));
    });

    test('emphasis 별 값 스타일이 토큰을 따른다', () {
      expect(StatBlock.valueStyleOf(StatEmphasis.primary).fontSize,
          AppTextStyles.display.fontSize);
      expect(StatBlock.valueStyleOf(StatEmphasis.secondary).fontSize,
          AppTextStyles.h2.fontSize);
      expect(StatBlock.valueStyleOf(StatEmphasis.tertiary).fontSize,
          AppTextStyles.body.fontSize);
    });

    testWidgets('primary 는 40px 이다 — 숫자가 주인공이 된다', (tester) async {
      await tester.pumpWidget(wrap(const StatBlock(
        value: '47',
        label: '마리수',
        emphasis: StatEmphasis.primary,
      )));

      expect(tester.widget<Text>(find.text('47')).style?.fontSize, 40.0);
    });

    testWidgets('값과 라벨의 크기 차이가 최소 3px 이다 — 16/10 처럼 붙으면 위계가 없다',
        (tester) async {
      for (final e in StatEmphasis.values) {
        await tester.pumpWidget(wrap(StatBlock(
          value: '47',
          label: '마리수',
          emphasis: e,
        )));

        final v = tester.widget<Text>(find.text('47')).style!.fontSize!;
        final l = tester.widget<Text>(find.text('마리수')).style!.fontSize!;
        expect(v - l, greaterThanOrEqualTo(3.0), reason: '$e 에서 $v vs $l');
      }
    });

    testWidgets('라벨이 값보다 아래에 온다', (tester) async {
      await tester.pumpWidget(wrap(const StatBlock(value: '47', label: '마리수')));
      expect(tester.getCenter(find.text('마리수')).dy,
          greaterThan(tester.getCenter(find.text('47')).dy));
    });

    testWidgets('값 색이 기본 textPrimary 다 — accent 를 남용하지 않는다',
        (tester) async {
      await tester.pumpWidget(wrap(const StatBlock(value: '47', label: '마리수')));
      expect(tester.widget<Text>(find.text('47')).style?.color,
          AppColors.textPrimary);
    });

    testWidgets('valueColor 로 강조할 수 있다 — 에디토리얼 화면의 핵심 숫자',
        (tester) async {
      await tester.pumpWidget(wrap(const StatBlock(
        value: '4',
        label: '내 순위',
        emphasis: StatEmphasis.primary,
        valueColor: AppColors.accent,
      )));
      expect(tester.widget<Text>(find.text('4')).style?.color, AppColors.accent);
    });

    testWidgets('세로 구분선을 그리지 않는다 — AI 대시보드 패턴 제거', (tester) async {
      await tester.pumpWidget(wrap(const StatBlock(value: '47', label: '마리수')));
      expect(find.byType(VerticalDivider), findsNothing);
      expect(find.byType(Divider), findsNothing);
    });

    testWidgets('Expanded 를 만들지 않는다 — 균등분할이 구조적으로 불가능하다',
        (tester) async {
      await tester.pumpWidget(wrap(const StatBlock(value: '47', label: '마리수')));
      expect(find.descendant(
        of: find.byType(StatBlock),
        matching: find.byType(Expanded),
      ), findsNothing);
    });

    // Review Focus 5
    testWidgets('375pt 좁은 화면에서 긴 값 + 단위가 오버플로우하지 않는다',
        (tester) async {
      tester.view.physicalSize = const Size(375, 812);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(wrap(
        const StatBlock(
          value: '1,240,000',
          unit: 'pt',
          label: '누적 점수',
          emphasis: StatEmphasis.primary,
        ),
        width: 120,
      ));

      expect(tester.takeException(), isNull);
    });

    testWidgets('값이 좁은 폭에서 축소되고 라벨은 ellipsis 된다', (tester) async {
      await tester.pumpWidget(wrap(
        const StatBlock(
          value: '1,240,000',
          unit: 'pt',
          label: '누적 점수',
          emphasis: StatEmphasis.primary,
        ),
        width: 120,
      ));

      // 값은 FittedBox 로 축소한다 — 자르지 않는다. 숫자는 정보다.
      expect(find.descendant(
        of: find.byType(StatBlock),
        matching: find.byType(FittedBox),
      ), findsOneWidget);

      final label = tester.widget<Text>(find.text('누적 점수'));
      expect(label.maxLines, 1);
      expect(label.overflow, TextOverflow.ellipsis);
    });
  });

  group('StatBlock — 제약 조건 (tight / loose)', () {
    const narrow = StatBlock(
      value: '1,240,000',
      unit: 'pt',
      label: '누적 점수 누적 점수 누적 점수 누적 점수',
      emphasis: StatEmphasis.primary,
    );

    testWidgets('tight 120: 값 전체가 박스 안에 축소되어 들어오고 잘리지 않는다',
        (tester) async {
      await tester.pumpWidget(wrap(narrow, width: 120));
      expect(tester.takeException(), isNull);

      final block = tester.getRect(find.byType(StatBlock));
      expect(block.width, 120);

      final value = tester.getRect(find.text('1,240,000'));
      final unit = tester.getRect(find.text('pt'));
      // 변환(축소) 이 적용된 실제 화면 좌표 — 박스 밖으로 나가지 않는다.
      expect(value.left, greaterThanOrEqualTo(block.left));
      expect(unit.right, lessThanOrEqualTo(block.right + 0.01));
      // 실제로 축소되었다 (40px 그대로면 120 에 못 들어온다).
      expect(value.height, lessThan(40 * 1.0));
      // 값 Text 는 ellipsis 로 자르지 않는다.
      final t = tester.widget<Text>(find.text('1,240,000'));
      expect(t.overflow, isNot(TextOverflow.ellipsis));
    });

    testWidgets('tight 120: 긴 라벨은 ellipsis 로 한 줄에 머문다', (tester) async {
      await tester.pumpWidget(wrap(narrow, width: 120));
      final label = tester.getRect(
          find.text('누적 점수 누적 점수 누적 점수 누적 점수'));
      expect(label.width, lessThanOrEqualTo(120.01));
      expect(label.height, lessThan(AppTextStyles.bodySm.fontSize! * 2));
    });

    testWidgets('loose: 내용 크기로 줄어든다 — 폭을 채우지 않는다', (tester) async {
      await tester.pumpWidget(wrap(ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 300),
        child: const StatBlock(value: '47', label: '마리'),
      )));
      expect(tester.getSize(find.byType(StatBlock)).width, lessThan(100));
    });

    testWidgets('loose 에서 긴 값은 maxWidth 안으로 축소된다', (tester) async {
      await tester.pumpWidget(wrap(ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 120),
        child: const StatBlock(
          value: '1,240,000',
          unit: 'pt',
          label: '점수',
          emphasis: StatEmphasis.primary,
        ),
      )));
      expect(tester.takeException(), isNull);
      expect(tester.getSize(find.byType(StatBlock)).width,
          lessThanOrEqualTo(120.01));
    });

    testWidgets('Row 안에서 Expanded 없이 비대칭으로 배치된다', (tester) async {
      await tester.pumpWidget(wrap(const Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          StatBlock(
              value: '47', label: '마리수', emphasis: StatEmphasis.primary),
          SizedBox(width: 24),
          StatBlock(value: '3', label: '순위'),
        ],
      )));
      expect(tester.takeException(), isNull);
      final a = tester.getSize(find.byType(StatBlock).first);
      final b = tester.getSize(find.byType(StatBlock).last);
      // 균등분할이면 같아야 한다. 강조도가 다르면 크기도 다르다.
      expect(a.width, isNot(b.width));
      expect(a.height, greaterThan(b.height));
    });
  });
}
