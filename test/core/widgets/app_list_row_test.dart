import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:fishing_competition/core/theme/app_colors.dart';
import 'package:fishing_competition/core/theme/app_radius.dart';
import 'package:fishing_competition/core/theme/app_text_styles.dart';
import 'package:fishing_competition/core/theme/app_theme.dart';
import 'package:fishing_competition/core/widgets/app_list_row.dart';
import 'package:fishing_competition/core/widgets/app_tappable.dart';

Widget wrap(Widget child, {double width = 360}) => MaterialApp(
      theme: AppTheme.darkTheme,
      home: Scaffold(
        body: Center(child: SizedBox(width: width, child: child)),
      ),
    );

void main() {
  group('AppListRow — 렌더', () {
    testWidgets('label 이 h3 로 나온다', (tester) async {
      await tester.pumpWidget(wrap(const AppListRow(label: '팀 관리')));

      final t = tester.widget<Text>(find.text('팀 관리'));
      expect(t.style?.fontSize, AppTextStyles.h3.fontSize);
      expect(t.style?.fontWeight, AppTextStyles.h3.fontWeight);
      expect(t.style?.color, AppColors.textPrimary);
    });

    testWidgets('subtitle 이 bodySm + textSecondary 로 나온다', (tester) async {
      await tester.pumpWidget(wrap(const AppListRow(
        label: '팀 관리',
        subtitle: '4개 팀 · 12명',
      )));

      final t = tester.widget<Text>(find.text('4개 팀 · 12명'));
      expect(t.style?.fontSize, AppTextStyles.bodySm.fontSize);
      expect(t.style?.color, AppColors.textSecondary);
    });

    testWidgets('subtitle 이 없으면 렌더하지 않는다', (tester) async {
      await tester.pumpWidget(wrap(const AppListRow(label: '팀 관리')));
      expect(find.byType(Text), findsOneWidget);
    });

    testWidgets('value 가 우측에 나온다', (tester) async {
      await tester.pumpWidget(wrap(const AppListRow(
        label: '참가자',
        value: '12명',
      )));

      expect(find.text('12명'), findsOneWidget);
      expect(tester.getCenter(find.text('12명')).dx,
          greaterThan(tester.getCenter(find.text('참가자')).dx));
    });

    testWidgets('패딩이 AppSpacing.listRow 다', (tester) async {
      await tester.pumpWidget(wrap(const AppListRow(label: '팀 관리')));

      final pad = tester.widget<Padding>(
        find.descendant(of: find.byType(AppListRow), matching: find.byType(Padding)).first,
      );
      expect(pad.padding,
          const EdgeInsets.symmetric(horizontal: 16, vertical: 13));
    });
  });

  group('우측 요소 우선순위 — trailing > value > chevron', () {
    testWidgets('onTap 만 있으면 chevron 이 나온다', (tester) async {
      await tester.pumpWidget(wrap(AppListRow(label: '팀 관리', onTap: () {})));
      expect(find.byKey(const Key('app-list-row-chevron')), findsOneWidget);
    });

    testWidgets('onTap 이 없으면 chevron 이 없다 — 누를 수 없는 행', (tester) async {
      await tester.pumpWidget(wrap(const AppListRow(label: '팀 관리')));
      expect(find.byKey(const Key('app-list-row-chevron')), findsNothing);
    });

    testWidgets('showChevron false 면 chevron 이 없다', (tester) async {
      await tester.pumpWidget(wrap(AppListRow(
        label: '팀 관리',
        showChevron: false,
        onTap: () {},
      )));
      expect(find.byKey(const Key('app-list-row-chevron')), findsNothing);
    });

    testWidgets('value 가 있으면 chevron 을 대신한다', (tester) async {
      await tester.pumpWidget(wrap(AppListRow(
        label: '참가자',
        value: '12명',
        onTap: () {},
      )));

      expect(find.text('12명'), findsOneWidget);
      expect(find.byKey(const Key('app-list-row-chevron')), findsNothing);
    });

    // Review Focus 4
    testWidgets('trailing 과 value 를 동시에 주면 trailing 이 이기고 value 는 무시된다',
        (tester) async {
      await tester.pumpWidget(wrap(AppListRow(
        label: '알림',
        value: '켜짐',
        trailing: const Icon(LucideIcons.check, key: Key('my-trailing')),
        onTap: () {},
      )));

      expect(tester.takeException(), isNull);
      expect(find.byKey(const Key('my-trailing')), findsOneWidget);
      expect(find.text('켜짐'), findsNothing);
      expect(find.byKey(const Key('app-list-row-chevron')), findsNothing);
    });

    testWidgets('trailing 만 주면 그것만 나온다', (tester) async {
      await tester.pumpWidget(wrap(AppListRow(
        label: '알림',
        trailing: const Icon(LucideIcons.check, key: Key('my-trailing')),
        onTap: () {},
      )));

      expect(find.byKey(const Key('my-trailing')), findsOneWidget);
      expect(find.byKey(const Key('app-list-row-chevron')), findsNothing);
    });
  });

  group('danger — 빨강 1겹', () {
    testWidgets('danger 면 label 만 빨강이다', (tester) async {
      await tester.pumpWidget(wrap(AppListRow(
        label: '리그 삭제',
        subtitle: '연결된 게시물이 모두 삭제됩니다',
        danger: true,
        onTap: () {},
      )));

      expect(tester.widget<Text>(find.text('리그 삭제')).style?.color,
          AppColors.danger);
      // subtitle 은 중성색이어야 한다 — 빨강 2겹 금지
      expect(
          tester.widget<Text>(find.text('연결된 게시물이 모두 삭제됩니다')).style?.color,
          AppColors.textSecondary);
    });

    testWidgets('danger 면 배경이 중성이다 — 틴트 금지', (tester) async {
      await tester.pumpWidget(wrap(AppListRow(
        label: '리그 삭제',
        danger: true,
        onTap: () {},
      )));

      // 행 안에 면을 칠하는 박스가 하나도 없어야 한다 (틴트 배경 금지).
      for (final type in [DecoratedBox, ColoredBox, Ink]) {
        expect(
          find.descendant(
              of: find.byType(AppListRow), matching: find.byType(type)),
          findsNothing,
          reason: '$type 이 행 안에 있다',
        );
      }
    });

    testWidgets('danger 면 chevron 을 그리지 않는다 — 이동이 아니라 실행이다',
        (tester) async {
      await tester.pumpWidget(wrap(AppListRow(
        label: '리그 삭제',
        danger: true,
        onTap: () {},
      )));
      expect(find.byKey(const Key('app-list-row-chevron')), findsNothing);
    });
  });

  group('탭', () {
    testWidgets('onTap 이 있으면 AppTappable 을 경유한다', (tester) async {
      var taps = 0;
      await tester.pumpWidget(wrap(AppListRow(
        label: '팀 관리',
        onTap: () => taps++,
      )));

      expect(find.byType(AppTappable), findsOneWidget);
      await tester.tap(find.byType(AppListRow));
      await tester.pumpAndSettle();
      expect(taps, 1);
    });

    testWidgets('전체폭이 탭 영역이다 — 라벨 밖을 눌러도 동작한다', (tester) async {
      var taps = 0;
      await tester.pumpWidget(wrap(AppListRow(
        label: '팀',
        onTap: () => taps++,
      )));

      // 행의 가운데 — 짧은 라벨 밖
      await tester.tapAt(tester.getCenter(find.byType(AppListRow)));
      await tester.pumpAndSettle();
      expect(taps, 1);
    });

    testWidgets('onTap 이 없으면 AppTappable 을 만들지 않는다', (tester) async {
      await tester.pumpWidget(wrap(const AppListRow(label: '팀 관리')));
      expect(find.byType(AppTappable), findsNothing);
    });

    testWidgets('ListTile 을 쓰지 않는다', (tester) async {
      await tester.pumpWidget(wrap(AppListRow(label: '팀', onTap: () {})));
      expect(find.byType(ListTile), findsNothing);
    });
  });

  group('AppListGroup — 로우를 묶는 컨테이너', () {
    testWidgets('surface1 배경, md(14) radius, 테두리 없음', (tester) async {
      await tester.pumpWidget(wrap(const AppListGroup(children: [
        AppListRow(label: 'A'),
        AppListRow(label: 'B'),
      ])));

      final box = tester.widget<DecoratedBox>(
        find.descendant(of: find.byType(AppListGroup), matching: find.byType(DecoratedBox)).first,
      );
      final d = box.decoration as BoxDecoration;
      expect(d.color, AppColors.surface1);
      expect((d.borderRadius as BorderRadius).topLeft.x, AppRadius.md);
      expect(d.border, isNull);
    });

    testWidgets('로우 사이에만 hairline 이 들어간다 — n개면 n-1개', (tester) async {
      await tester.pumpWidget(wrap(const AppListGroup(children: [
        AppListRow(label: 'A'),
        AppListRow(label: 'B'),
        AppListRow(label: 'C'),
      ])));

      expect(find.byKey(const Key('app-list-group-hairline')), findsNWidgets(2));
    });

    testWidgets('로우가 1개면 hairline 이 없다', (tester) async {
      await tester.pumpWidget(wrap(const AppListGroup(children: [
        AppListRow(label: 'A'),
      ])));
      expect(find.byKey(const Key('app-list-group-hairline')), findsNothing);
    });

    testWidgets('hairline 이 surface3 1px 이다', (tester) async {
      await tester.pumpWidget(wrap(const AppListGroup(children: [
        AppListRow(label: 'A'),
        AppListRow(label: 'B'),
      ])));

      final line = find.byKey(const Key('app-list-group-hairline')).first;
      expect(tester.getSize(line).height, 1.0);

      final box = tester.widget<DecoratedBox>(
        find.descendant(of: line, matching: find.byType(DecoratedBox)).first,
      );
      expect((box.decoration as BoxDecoration).color, AppColors.surface3);
    });

    testWidgets('Divider 위젯을 쓰지 않는다 — spec 3.2', (tester) async {
      await tester.pumpWidget(wrap(const AppListGroup(children: [
        AppListRow(label: 'A'),
        AppListRow(label: 'B'),
      ])));
      expect(find.byType(Divider), findsNothing);
    });

    testWidgets('children 이 비면 빈 컨테이너다', (tester) async {
      await tester.pumpWidget(wrap(const AppListGroup(children: [])));
      expect(tester.takeException(), isNull);
      expect(find.byKey(const Key('app-list-group-hairline')), findsNothing);
    });
  });

  group('제약 — 타이트 폭은 채우고 느슨한 폭은 내용에 맞춘다', () {
    // 타이트: 스트레치 컬럼 / ListView 안. 느슨: Center 안.
    Widget tight(Widget c) => MaterialApp(
          theme: AppTheme.darkTheme,
          home: Scaffold(
            body: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [c],
            ),
          ),
        );
    Widget loose(Widget c) => MaterialApp(
          theme: AppTheme.darkTheme,
          home: Scaffold(body: Center(child: c)),
        );

    final cases = <String, Widget Function()>{
      'bare row': () => const AppListRow(label: '팀'),
      'row with value': () => const AppListRow(label: '참가자', value: '12명'),
      'tappable row': () => AppListRow(label: '팀', onTap: () {}),
      'group of three': () => const AppListGroup(children: [
            AppListRow(label: 'A'),
            AppListRow(label: 'B', value: '값'),
            AppListRow(label: 'C'),
          ]),
    };

    cases.forEach((name, build) {
      testWidgets('$name — 타이트 폭이면 전체 폭을 채운다', (tester) async {
        await tester.pumpWidget(tight(build()));
        expect(tester.takeException(), isNull);
        final finder = find.byWidgetPredicate(
            (w) => w is AppListRow || w is AppListGroup).first;
        expect(tester.getSize(finder).width, 800.0);
      });

      testWidgets('$name — 느슨한 폭이면 내용에 맞춰 줄어든다', (tester) async {
        await tester.pumpWidget(loose(build()));
        expect(tester.takeException(), isNull);
        final finder = find.byWidgetPredicate(
            (w) => w is AppListRow || w is AppListGroup).first;
        final w = tester.getSize(finder).width;
        expect(w, lessThan(400.0));
        expect(w, greaterThan(0.0));
      });
    });

    testWidgets('타이트 폭에서 value 는 우측 끝에 붙는다', (tester) async {
      await tester.pumpWidget(tight(const AppListRow(label: '참가자', value: '12명')));
      final rowRight = tester.getTopRight(find.byType(AppListRow)).dx;
      expect(tester.getTopRight(find.text('12명')).dx, rowRight - 16);
    });

    testWidgets('타이트 폭에서 긴 라벨은 줄바꿈되고 overflow 하지 않는다', (tester) async {
      await tester.pumpWidget(tight(AppListRow(
        label: '아주 긴 라벨 ' * 20,
        subtitle: '아주 긴 설명 ' * 20,
        value: '12명',
        onTap: () {},
      )));
      expect(tester.takeException(), isNull);
      expect(tester.getSize(find.byType(AppListRow)).width, 800.0);
    });

    testWidgets('hairline 이 그룹 전체 폭을 가른다 — 타이트', (tester) async {
      await tester.pumpWidget(tight(const AppListGroup(children: [
        AppListRow(label: 'A'),
        AppListRow(label: 'B', value: '아주아주 긴 값입니다'),
      ])));
      expect(tester.getSize(find.byKey(const Key('app-list-group-hairline'))).width,
          tester.getSize(find.byType(AppListGroup)).width);
    });

    testWidgets('hairline 이 그룹 전체 폭을 가른다 — 느슨, 가장 넓은 행이 아니라 그룹 폭',
        (tester) async {
      await tester.pumpWidget(loose(const AppListGroup(children: [
        AppListRow(label: 'A'),
        AppListRow(label: 'B', value: '아주아주 긴 값입니다'),
        AppListRow(label: 'C'),
      ])));
      final groupW = tester.getSize(find.byType(AppListGroup)).width;
      expect(groupW, lessThan(400.0));
      final lines = find.byKey(const Key('app-list-group-hairline'));
      expect(lines, findsNWidgets(2));
      for (var i = 0; i < 2; i++) {
        expect(tester.getSize(lines.at(i)).width, groupW);
      }
      // 짧은 행도 그룹 폭만큼 펼쳐진다
      expect(tester.getSize(find.widgetWithText(AppListRow, 'A')).width, groupW);
    });

    testWidgets('느슨한 폭의 탭 행 — 전체 행이 탭 영역이다', (tester) async {
      var taps = 0;
      await tester.pumpWidget(loose(AppListRow(label: '팀', value: '값', onTap: () => taps++)));
      await tester.tapAt(tester.getTopLeft(find.byType(AppListRow)) + const Offset(2, 2));
      await tester.pumpAndSettle();
      expect(taps, 1);
    });
  });

  group('AppListGroup — margin', () {
    testWidgets('margin 이 그룹 바깥에 적용된다', (tester) async {
      await tester.pumpWidget(wrap(const AppListGroup(
        margin: EdgeInsets.all(10),
        children: [AppListRow(label: 'A')],
      )));
      final pad = tester.widget<Padding>(
          find.descendant(of: find.byType(AppListGroup), matching: find.byType(Padding)).first);
      expect(pad.padding, const EdgeInsets.all(10));
    });
  });
}
