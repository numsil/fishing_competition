
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fishing_competition/core/theme/app_colors.dart';
import 'package:fishing_competition/core/theme/app_text_styles.dart';
import 'package:fishing_competition/core/theme/app_theme.dart';
import 'package:fishing_competition/core/widgets/app_list_row.dart';
import 'package:fishing_competition/core/widgets/app_section_header.dart';
import 'package:fishing_competition/core/widgets/danger_zone.dart';

Widget wrap(Widget child, {double width = 360}) => MaterialApp(
      theme: AppTheme.darkTheme,
      home: Scaffold(
        body: SingleChildScrollView(
          child: SizedBox(width: width, child: child),
        ),
      ),
    );

Widget wrapLoose(Widget child, {double maxWidth = 360}) => MaterialApp(
      theme: AppTheme.darkTheme,
      home: Scaffold(
        body: SingleChildScrollView(
          child: Align(
            alignment: Alignment.topLeft,
            child: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: maxWidth),
              child: child,
            ),
          ),
        ),
      ),
    );

void main() {
  group('AppSectionHeader — SectionLabel 을 대체한다', () {
    testWidgets('title 이 h3 로 나온다', (tester) async {
      await tester.pumpWidget(wrap(const AppSectionHeader(title: '참여 중인 리그')));

      final t = tester.widget<Text>(find.text('참여 중인 리그'));
      expect(t.style?.fontSize, AppTextStyles.h3.fontSize);
      expect(t.style?.color, AppColors.textPrimary);
    });

    testWidgets('value 가 우측에 중성색으로 나온다', (tester) async {
      await tester.pumpWidget(wrap(const AppSectionHeader(
        title: '참여 중인 리그',
        value: '3',
      )));

      expect(tester.widget<Text>(find.text('3')).style?.color,
          AppColors.textSecondary);
      expect(tester.getCenter(find.text('3')).dx,
          greaterThan(tester.getCenter(find.text('참여 중인 리그')).dx));
    });

    testWidgets('micro 면 10px 대문자 라벨 스타일이다 — 에디토리얼 전용',
        (tester) async {
      await tester.pumpWidget(wrap(const AppSectionHeader(
        title: '내 순위',
        micro: true,
      )));

      final t = tester.widget<Text>(find.text('내 순위'));
      expect(t.style?.fontSize, AppTextStyles.label.fontSize);
      expect(t.style?.letterSpacing, AppTextStyles.label.letterSpacing);
      expect(t.style?.fontWeight, FontWeight.w700);
    });

    testWidgets('micro 는 bg 위에서 쓰므로 textTertiary 다', (tester) async {
      await tester.pumpWidget(wrap(const AppSectionHeader(
        title: '내 순위',
        micro: true,
      )));
      expect(tester.widget<Text>(find.text('내 순위')).style?.color,
          AppColors.textTertiary);
    });

    testWidgets('테두리와 배경이 없다', (tester) async {
      await tester.pumpWidget(wrap(const AppSectionHeader(title: '섹션')));
      expect(find.descendant(
        of: find.byType(AppSectionHeader),
        matching: find.byType(DecoratedBox),
      ), findsNothing);
    });
  });

  group('DangerZone — 위험 액션을 본문에서 격리한다', () {
    final actions = [
      DangerAction(
        label: '대회 종료',
        description: '순위가 확정되고 조과 등록이 막힙니다',
        onTap: () {},
      ),
      DangerAction(
        label: '리그 삭제',
        description: '연결된 게시물이 모두 삭제됩니다',
        onTap: () {},
      ),
    ];

    testWidgets('기본 제목이 "위험 구역" 이다', (tester) async {
      await tester.pumpWidget(wrap(DangerZone(actions: actions)));
      expect(find.text('위험 구역'), findsOneWidget);
    });

    testWidgets('제목이 micro 라벨 스타일이다', (tester) async {
      await tester.pumpWidget(wrap(DangerZone(actions: actions)));

      final t = tester.widget<Text>(find.text('위험 구역'));
      expect(t.style?.fontSize, AppTextStyles.label.fontSize);
      expect(t.style?.letterSpacing, AppTextStyles.label.letterSpacing);
    });

    testWidgets('상단 간격 48 을 스스로 넣는다 — 본문에 붙지 않는다', (tester) async {
      await tester.pumpWidget(wrap(DangerZone(actions: actions)));

      final gap = tester.widget<SizedBox>(
        find.byKey(const Key('danger-zone-gap')),
      );
      expect(gap.height, 48.0);
    });

    testWidgets('topSpacing 으로 간격을 조절할 수 있다', (tester) async {
      await tester.pumpWidget(wrap(DangerZone(
        actions: actions,
        topSpacing: 0,
      )));

      final gap = tester.widget<SizedBox>(
        find.byKey(const Key('danger-zone-gap')),
      );
      expect(gap.height, 0.0);
    });

    testWidgets('각 액션이 AppListRow 로 나오고 라벨만 빨강이다', (tester) async {
      await tester.pumpWidget(wrap(DangerZone(actions: actions)));

      expect(find.byType(AppListRow), findsNWidgets(2));
      expect(tester.widget<Text>(find.text('대회 종료')).style?.color,
          AppColors.danger);
      expect(tester.widget<Text>(find.text('리그 삭제')).style?.color,
          AppColors.danger);
    });

    testWidgets('description 이 중성색 서브텍스트로 나온다 — 빨강 1겹', (tester) async {
      await tester.pumpWidget(wrap(DangerZone(actions: actions)));

      expect(
          tester
              .widget<Text>(find.text('순위가 확정되고 조과 등록이 막힙니다'))
              .style
              ?.color,
          AppColors.textSecondary);
    });

    testWidgets('AppListGroup 으로 묶여 테두리가 없다', (tester) async {
      await tester.pumpWidget(wrap(DangerZone(actions: actions)));

      expect(find.byType(AppListGroup), findsOneWidget);

      final box = tester.widget<DecoratedBox>(
        find.descendant(of: find.byType(AppListGroup), matching: find.byType(DecoratedBox)).first,
      );
      final d = box.decoration as BoxDecoration;
      expect(d.border, isNull);
      expect(d.color, AppColors.surface1);
      expect(d.color, isNot(AppColors.danger));
    });

    testWidgets('빨간 배경이나 빨간 테두리를 어디에도 쓰지 않는다', (tester) async {
      await tester.pumpWidget(wrap(DangerZone(actions: actions)));

      final boxes = find.descendant(
        of: find.byType(DangerZone),
        matching: find.byType(DecoratedBox),
      );
      final count = tester.widgetList(boxes).length;
      // 비어 있으면 아래 루프가 0번 돌아 공허하게 통과한다.
      expect(count, greaterThan(0));
      for (var i = 0; i < count; i++) {
        final d = tester.widget<DecoratedBox>(boxes.at(i)).decoration as BoxDecoration;
        expect(d.color, isNot(AppColors.danger));
        expect(d.color, isNot(AppColors.dangerSolid));
        expect(d.border, isNull);
      }
    });

    testWidgets('chevron 을 그리지 않는다 — 이동이 아니라 실행이다', (tester) async {
      await tester.pumpWidget(wrap(DangerZone(actions: actions)));
      expect(find.byKey(const Key('app-list-row-chevron')), findsNothing);
    });

    testWidgets('탭하면 해당 액션의 onTap 이 호출된다', (tester) async {
      var ended = 0;
      var deleted = 0;
      await tester.pumpWidget(wrap(DangerZone(actions: [
        DangerAction(
          label: '대회 종료',
          description: '순위가 확정됩니다',
          onTap: () => ended++,
        ),
        DangerAction(
          label: '리그 삭제',
          description: '게시물이 삭제됩니다',
          onTap: () => deleted++,
        ),
      ])));

      await tester.tap(find.text('대회 종료'));
      await tester.pumpAndSettle();
      expect(ended, 1);
      expect(deleted, 0);

      await tester.tap(find.text('리그 삭제'));
      await tester.pumpAndSettle();
      expect(deleted, 1);
    });

    testWidgets('actions 가 비면 아무것도 렌더하지 않는다', (tester) async {
      await tester.pumpWidget(wrap(const DangerZone(actions: [])));
      expect(tester.takeException(), isNull);
      expect(find.text('위험 구역'), findsNothing);
      expect(find.byType(AppListGroup), findsNothing);
      expect(find.byType(AppSectionHeader), findsNothing);
      expect(find.byKey(const Key('danger-zone-gap')), findsNothing);
      expect(tester.getSize(find.byType(DangerZone)).height, 0.0);
    });
  });

  group('제약 — 타이트 폭(스크롤 Column)과 느슨한 폭(Align) 둘 다', () {
    final acts = [
      DangerAction(label: '대회 종료', description: '순위가 확정됩니다', onTap: () {}),
      DangerAction(label: '리그 삭제', description: '게시물이 삭제됩니다', onTap: () {}),
      DangerAction(label: '탈퇴', description: '기록이 사라집니다', onTap: () {}),
    ];

    testWidgets('AppSectionHeader 타이트: value 가 우측 끝에 붙는다', (tester) async {
      await tester.pumpWidget(wrap(
        const AppSectionHeader(title: '참여 중인 리그', value: '3'),
      ));
      expect(tester.getSize(find.byType(AppSectionHeader)).width, 360.0);
      expect(tester.getTopRight(find.text('3')).dx, 360.0);
    });

    testWidgets('AppSectionHeader 느슨: 내용 폭에 맞춘다', (tester) async {
      await tester.pumpWidget(wrapLoose(
        const AppSectionHeader(title: '리그', value: '3'),
      ));
      expect(tester.getSize(find.byType(AppSectionHeader)).width, lessThan(200));
    });

    testWidgets('AppSectionHeader 느슨 + 긴 제목: maxWidth 를 넘지 않는다',
        (tester) async {
      await tester.pumpWidget(wrapLoose(
        AppSectionHeader(title: '아주 긴 제목 ' * 20, value: '3'),
      ));
      expect(tester.takeException(), isNull);
      expect(tester.getSize(find.byType(AppSectionHeader)).width,
          lessThanOrEqualTo(360.0));
    });

    testWidgets('DangerZone 타이트: 그룹이 전체 폭, 헤더와 좌측 정렬',
        (tester) async {
      await tester.pumpWidget(wrap(DangerZone(actions: acts)));
      expect(tester.getSize(find.byType(AppListGroup)).width, 360.0);
      expect(tester.getTopLeft(find.byType(AppSectionHeader)).dx,
          tester.getTopLeft(find.byType(AppListGroup)).dx);
      expect(tester.takeException(), isNull);
    });

    testWidgets('DangerZone 느슨: 화면 폭으로 퍼지지 않고, 행·hairline 이 그룹 폭을 채운다',
        (tester) async {
      await tester.pumpWidget(wrapLoose(DangerZone(actions: acts)));
      final groupW = tester.getSize(find.byType(AppListGroup)).width;
      expect(groupW, lessThan(360.0));
      final rows = find.byType(AppListRow);
      expect(tester.widgetList(rows).length, 3);
      for (var i = 0; i < 3; i++) {
        expect(tester.getSize(rows.at(i)).width, groupW);
      }
      expect(find.byKey(const Key('app-list-group-hairline')), findsNWidgets(2));
      expect(tester.takeException(), isNull);
    });
  });
}
