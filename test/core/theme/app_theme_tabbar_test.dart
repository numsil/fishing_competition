import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fishing_competition/core/theme/app_colors.dart';
import 'package:fishing_competition/core/theme/app_theme.dart';

void main() {
  group('TabBar 는 테마에서 모양을 받는다 — 호출부가 덮지 않는다', () {
    test('darkTheme.tabBarTheme 이 색 4개를 공급한다', () {
      final t = AppTheme.darkTheme.tabBarTheme;
      expect(t.labelColor, AppColors.accent);
      expect(t.unselectedLabelColor, AppColors.textSecondary);
      expect(t.indicatorColor, AppColors.accent);
      expect(t.dividerColor, Colors.transparent);
    });

    test('indicatorSize 가 tab 이다 — 라벨 폭이 아니라 탭 폭', () {
      expect(AppTheme.darkTheme.tabBarTheme.indicatorSize,
          TabBarIndicatorSize.tab);
    });

    testWidgets('TabBar 를 아무 설정 없이 놓으면 테마 색으로 그려진다', (tester) async {
      await tester.pumpWidget(MaterialApp(
        theme: AppTheme.darkTheme,
        home: const DefaultTabController(
          length: 2,
          child: Scaffold(
            appBar: TabBar(tabs: [Tab(text: '전체'), Tab(text: '진행')]),
          ),
        ),
      ));

      final bar = tester.widget<TabBar>(find.byType(TabBar));
      // 호출부가 아무것도 안 넘겼는지 확인한다 — 넘겼다면 테마가 무의미해진다.
      expect(bar.labelColor, isNull);
      expect(bar.unselectedLabelColor, isNull);
      expect(bar.indicatorColor, isNull);
      expect(bar.labelStyle, isNull);
      expect(bar.unselectedLabelStyle, isNull);
    });
  });
}
