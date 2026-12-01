import 'dart:ui' show Tristate;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fishing_competition/core/theme/app_colors.dart';
import 'package:fishing_competition/core/theme/app_icon_size.dart';
import 'package:fishing_competition/core/theme/app_theme.dart';
import 'package:fishing_competition/core/widgets/app_icon_button.dart';
import 'package:fishing_competition/core/widgets/app_button.dart';
import 'package:fishing_competition/core/widgets/app_tappable.dart';

Widget wrap(Widget child) => MaterialApp(
      theme: AppTheme.darkTheme,
      home: Scaffold(body: Center(child: child)),
    );

void main() {
  group('크기 — sm 32 / md 40 / lg 48', () {
    test('boxOf 가 토큰 값을 돌려준다', () {
      expect(AppIconButton.boxOf(AppIconButtonSize.lg), 48.0);
      expect(AppIconButton.boxOf(AppIconButtonSize.md), 40.0);
      expect(AppIconButton.boxOf(AppIconButtonSize.sm), 32.0);
    });

    test('lg 는 AppButtonSize.lg 와 높이가 같다', () {
      // 라벨 버튼 옆에 아이콘 버튼을 나란히 둘 때 높이가 어긋나면
      // 조잡해 보인다. 이게 lg 를 추가한 이유다.
      expect(
        AppIconButton.boxOf(AppIconButtonSize.lg),
        AppButton.heightOf(AppButtonSize.lg),
      );
    });

    testWidgets('렌더 크기가 정사각이다', (tester) async {
      for (final (s, box) in [
        (AppIconButtonSize.lg, 48.0),
        (AppIconButtonSize.md, 40.0),
        (AppIconButtonSize.sm, 32.0),
      ]) {
        await tester.pumpWidget(wrap(AppIconButton(
          icon: Icons.share,
          semanticLabel: '공유',
          size: s,
          onTap: () {},
        )));

        final size = tester.getSize(find.byType(AppIconButton));
        expect(size.width, box);
        expect(size.height, box);
      }
    });

    testWidgets('아이콘 크기가 AppIconSize 토큰을 따른다', (tester) async {
      await tester.pumpWidget(wrap(AppIconButton(
        icon: Icons.share,
        semanticLabel: '공유',
        onTap: () {},
      )));

      expect(tester.widget<Icon>(find.byType(Icon)).size, AppIconSize.md);
    });

    testWidgets('sm 은 작은 아이콘을 쓴다', (tester) async {
      await tester.pumpWidget(wrap(AppIconButton(
        icon: Icons.share,
        semanticLabel: '공유',
        size: AppIconButtonSize.sm,
        onTap: () {},
      )));

      expect(tester.widget<Icon>(find.byType(Icon)).size, AppIconSize.sm);
    });
  });

  group('모양', () {
    testWidgets('기본은 배경이 없다', (tester) async {
      await tester.pumpWidget(wrap(AppIconButton(
        icon: Icons.share,
        semanticLabel: '공유',
        onTap: () {},
      )));

      final box = tester.widget<DecoratedBox>(
        find.descendant(of: find.byType(AppIconButton), matching: find.byType(DecoratedBox)).first,
      );
      expect((box.decoration as BoxDecoration).color, Colors.transparent);
    });

    testWidgets('filled 면 surface2 배경이다', (tester) async {
      await tester.pumpWidget(wrap(AppIconButton(
        icon: Icons.share,
        semanticLabel: '공유',
        filled: true,
        onTap: () {},
      )));

      final box = tester.widget<DecoratedBox>(
        find.descendant(of: find.byType(AppIconButton), matching: find.byType(DecoratedBox)).first,
      );
      expect((box.decoration as BoxDecoration).color, AppColors.surface2);
    });

    testWidgets('테두리가 없다', (tester) async {
      await tester.pumpWidget(wrap(AppIconButton(
        icon: Icons.share,
        semanticLabel: '공유',
        filled: true,
        onTap: () {},
      )));

      final box = tester.widget<DecoratedBox>(
        find.descendant(of: find.byType(AppIconButton), matching: find.byType(DecoratedBox)).first,
      );
      expect((box.decoration as BoxDecoration).border, isNull);
    });

    testWidgets('기본 아이콘 색이 textSecondary 다', (tester) async {
      await tester.pumpWidget(wrap(AppIconButton(
        icon: Icons.share,
        semanticLabel: '공유',
        onTap: () {},
      )));

      expect(tester.widget<Icon>(find.byType(Icon)).color, AppColors.textSecondary);
    });

    testWidgets('color 를 주면 그 색을 쓴다', (tester) async {
      await tester.pumpWidget(wrap(AppIconButton(
        icon: Icons.share,
        semanticLabel: '공유',
        color: AppColors.accent,
        onTap: () {},
      )));

      expect(tester.widget<Icon>(find.byType(Icon)).color, AppColors.accent);
    });
  });

  group('안읽음 배지 — Colors.red 9px 직접 사용 4곳을 흡수한다', () {
    testWidgets('badge false 면 점이 없다', (tester) async {
      await tester.pumpWidget(wrap(AppIconButton(
        icon: Icons.notifications,
        semanticLabel: '알림',
        onTap: () {},
      )));

      expect(find.byKey(const Key('app-icon-button-badge')), findsNothing);
    });

    testWidgets('badge true 면 live 색 6px 점이 나온다', (tester) async {
      await tester.pumpWidget(wrap(AppIconButton(
        icon: Icons.notifications,
        semanticLabel: '알림',
        badge: true,
        onTap: () {},
      )));

      final dot = find.byKey(const Key('app-icon-button-badge'));
      expect(dot, findsOneWidget);
      expect(tester.getSize(dot), const Size(6, 6));

      final box = tester.widget<DecoratedBox>(
        find.descendant(of: dot, matching: find.byType(DecoratedBox)).first,
      );
      expect((box.decoration as BoxDecoration).color, AppColors.live);
    });
  });

  group('탭 / 접근성', () {
    testWidgets('탭하면 onTap 이 호출된다', (tester) async {
      var taps = 0;
      await tester.pumpWidget(wrap(AppIconButton(
        icon: Icons.share,
        semanticLabel: '공유',
        onTap: () => taps++,
      )));

      await tester.tap(find.byType(AppIconButton));
      await tester.pumpAndSettle();

      expect(taps, 1);
    });

    testWidgets('AppTappable 을 경유한다', (tester) async {
      await tester.pumpWidget(wrap(AppIconButton(
        icon: Icons.share,
        semanticLabel: '공유',
        onTap: () {},
      )));

      expect(find.byType(AppTappable), findsOneWidget);
      expect(find.byType(IconButton), findsNothing);
    });

    testWidgets('semanticLabel 이 접근성 트리에 들어간다', (tester) async {
      await tester.pumpWidget(wrap(AppIconButton(
        icon: Icons.share,
        semanticLabel: '공유',
        onTap: () {},
      )));

      expect(find.bySemanticsLabel('공유'), findsOneWidget);
    });
  });

  group('제약 / 눌림 / 비활성', () {
    testWidgets('타이트 제약 안에서도 버튼 면은 40 정사각이다', (tester) async {
      await tester.pumpWidget(wrap(SizedBox(
        width: 100,
        height: 100,
        child: AppIconButton(
          icon: Icons.share,
          semanticLabel: '공유',
          filled: true,
          onTap: () {},
        ),
      )));

      expect(tester.getSize(find.byType(AppIconButton)), const Size(100, 100));
      expect(tester.getSize(find.byType(AppTappable)), const Size(40, 40));
    });

    testWidgets('누르면 scale 이 줄어든다', (tester) async {
      await tester.pumpWidget(wrap(AppIconButton(
        icon: Icons.share,
        semanticLabel: '공유',
        onTap: () {},
      )));

      final gesture = await tester.startGesture(
        tester.getCenter(find.byType(AppIconButton)),
      );
      await tester.pump(const Duration(milliseconds: 120));
      await tester.pump(const Duration(milliseconds: 60));

      final t = tester.widget<Transform>(find.descendant(
        of: find.byType(AppTappable),
        matching: find.byType(Transform),
      ).first);
      expect(t.transform.storage[0], lessThan(1.0));
      await gesture.up();
      await tester.pumpAndSettle();
    });

    testWidgets('onTap 이 null 이면 비활성으로 노출된다', (tester) async {
      await tester.pumpWidget(wrap(const AppIconButton(
        icon: Icons.share,
        semanticLabel: '공유',
        onTap: null,
      )));

      final node = tester.getSemantics(find.bySemanticsLabel('공유'));
      expect(node.flagsCollection.isButton, isTrue);
      expect(node.flagsCollection.isEnabled, Tristate.isFalse);
    });

    testWidgets('onTap 이 있으면 활성 버튼으로 노출된다', (tester) async {
      await tester.pumpWidget(wrap(AppIconButton(
        icon: Icons.share,
        semanticLabel: '공유',
        onTap: () {},
      )));

      expect(
        tester.getSemantics(find.bySemanticsLabel('공유')),
        matchesSemantics(
          label: '공유',
          isButton: true,
          hasEnabledState: true,
          isEnabled: true,
          hasTapAction: true,
          isFocusable: false,
        ),
      );
    });
  });
}
