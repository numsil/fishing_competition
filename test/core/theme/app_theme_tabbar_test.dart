import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fishing_competition/core/theme/app_colors.dart';
import 'package:fishing_competition/core/theme/app_text_styles.dart';
import 'package:fishing_competition/core/theme/app_theme.dart';

void main() {
  group('tabBarTheme 이 모양을 전부 공급한다', () {
    test('darkTheme — 색 4개', () {
      final t = AppTheme.darkTheme.tabBarTheme;
      expect(t.labelColor, AppColors.accent);
      expect(t.unselectedLabelColor, AppColors.textSecondary);
      expect(t.indicatorColor, AppColors.accent);
      expect(t.dividerColor, Colors.transparent);
      expect(t.indicatorSize, TabBarIndicatorSize.tab);
    });

    test('darkTheme — 글씨 슬롯 2개', () {
      final t = AppTheme.darkTheme.tabBarTheme;
      // 이 슬롯이 없으면 TabBar 가 Flutter 기본값(14px/w500)으로 떨어진다.
      // _textTheme 에 titleSmall 이 없어서 받아줄 데가 없기 때문이다.
      expect(t.labelStyle?.fontSize, AppTextStyles.bodySm.fontSize);
      expect(t.labelStyle?.fontWeight, FontWeight.w700);
      expect(t.unselectedLabelStyle?.fontSize, AppTextStyles.bodySm.fontSize);
      expect(t.unselectedLabelStyle?.fontWeight, AppTextStyles.bodySm.fontWeight);
      // 선택 탭이 더 굵어야 한다 — 값이 바뀌어도 관계는 유지된다.
      expect(t.labelStyle!.fontWeight!.value,
          greaterThan(t.unselectedLabelStyle!.fontWeight!.value));
    });

    test('darkTheme — 글씨 슬롯이 fontFamily 를 명시한다', () {
      final t = AppTheme.darkTheme.tabBarTheme;
      // ThemeData.fontFamily 는 textTheme 에만 적용되고 컴포넌트 테마의
      // TextStyle 에는 상속되지 않는다. 빠뜨리면 탭만 Pretendard 를 잃는다.
      expect(t.labelStyle?.fontFamily, AppTextStyles.fontFamily);
      expect(t.unselectedLabelStyle?.fontFamily, AppTextStyles.fontFamily);
    });

    test('lightTheme 도 같은 글씨 슬롯을 갖는다 — 구조 대칭', () {
      final t = AppTheme.lightTheme.tabBarTheme;
      expect(t.labelColor, AppColors.navy);
      expect(t.unselectedLabelColor, AppColors.lightTextSub);
      expect(t.labelStyle?.fontWeight, FontWeight.w700);
      expect(t.labelStyle?.fontFamily, AppTextStyles.fontFamily);
      expect(t.unselectedLabelStyle?.fontFamily, AppTextStyles.fontFamily);
    });
  });

  group('호출부가 모양을 로컬로 덮지 않는다', () {
    test('lib 의 TabBar 블록에 외형 인자가 없다', () {
      const forbidden = [
        'labelColor',
        'unselectedLabelColor',
        'indicatorColor',
        'labelStyle',
        'unselectedLabelStyle',
        'indicatorSize',
        'indicatorWeight',
        'dividerColor',
        'indicator:',
      ];

      final bad = <String>[];
      final files = Directory('lib')
          .listSync(recursive: true)
          .whereType<File>()
          .where((f) => f.path.endsWith('.dart'));

      for (final f in files) {
        // dartdoc 의 예시 코드가 걸리지 않도록 /// 줄은 걷어낸다.
        final src = f
            .readAsLinesSync()
            .map((l) => l.trimLeft().startsWith('///') ? '' : l)
            .join('\n');

        for (final m in RegExp(r'\bTabBar\(').allMatches(src)) {
          var depth = 0;
          var end = src.length;
          for (var j = m.end - 1; j < src.length; j++) {
            if (src[j] == '(') depth++;
            if (src[j] == ')') {
              depth--;
              if (depth == 0) {
                end = j + 1;
                break;
              }
            }
          }
          final blk = src.substring(m.start, end);
          final line = '\n'.allMatches(src.substring(0, m.start)).length + 1;
          for (final k in forbidden) {
            if (RegExp('\\b$k').hasMatch(blk)) {
              bad.add('${f.path}:$line → $k');
            }
          }
        }
      }

      expect(bad, isEmpty,
          reason: 'TabBar 모양은 app_theme 의 tabBarTheme 에서 온다. '
              '호출부에서 지운다:\n${bad.join("\n")}');
    });
  });
}
