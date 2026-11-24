import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fishing_competition/core/theme/app_theme.dart';
import 'package:fishing_competition/core/theme/app_colors.dart';
import 'package:fishing_competition/core/theme/app_radius.dart';
import 'package:fishing_competition/core/theme/app_text_styles.dart';
import 'package:fishing_competition/core/theme/app_spacing.dart';

void main() {
  group('darkTheme — 새 토큰이 연결됐다', () {
    final t = AppTheme.darkTheme;

    test('Pretendard 가 전 앱 기본 폰트다', () {
      expect(t.textTheme.bodyLarge?.fontFamily, AppTextStyles.fontFamily);
      expect(t.appBarTheme.titleTextStyle?.fontFamily, AppTextStyles.fontFamily);
    });

    test('scaffold 배경이 새 bg 다', () {
      expect(t.scaffoldBackgroundColor, AppColors.bg);
    });

    test('colorScheme 이 새 토큰을 쓴다', () {
      expect(t.colorScheme.primary, AppColors.accent);
      expect(t.colorScheme.onPrimary, AppColors.onAccent);
      expect(t.colorScheme.surface, AppColors.surface1);
      expect(t.colorScheme.error, AppColors.danger);
    });

    test('카드에 테두리가 없다 — spec 3.2 테두리 금지', () {
      final shape = t.cardTheme.shape as RoundedRectangleBorder;
      expect(shape.side, BorderSide.none);
      expect(shape.borderRadius, AppRadius.brLg);
    });

    test('입력 필드가 surface3 를 채우고 테두리가 없다', () {
      final d = t.inputDecorationTheme;
      expect(d.fillColor, AppColors.surface3);
      final enabled = d.enabledBorder as OutlineInputBorder;
      expect(enabled.borderSide, BorderSide.none);
      expect(enabled.borderRadius, AppRadius.brMd);
    });

    test('포커스 테두리만 accent 로 남는다 — 접근성상 필요하다', () {
      final focused = t.inputDecorationTheme.focusedBorder as OutlineInputBorder;
      expect(focused.borderSide.color, AppColors.accent);
    });

    test('AppBar 타이틀이 h2 다', () {
      expect(t.appBarTheme.titleTextStyle?.fontSize, AppTextStyles.h2.fontSize);
      expect(t.appBarTheme.titleTextStyle?.fontWeight, AppTextStyles.h2.fontWeight);
    });

    test('바텀시트·다이얼로그가 xl(28) 이다', () {
      final sheet = t.bottomSheetTheme.shape as RoundedRectangleBorder;
      expect(sheet.borderRadius, AppRadius.brTopXl);
      final dialog = t.dialogTheme.shape as RoundedRectangleBorder;
      expect(dialog.borderRadius, AppRadius.brXl);
    });

    test('dividerTheme 색이 surface3 이고 두께가 1 이하다', () {
      expect(t.dividerTheme.color, AppColors.surface3);
      expect(t.dividerTheme.thickness, lessThanOrEqualTo(1.0));
    });

    test('labelLarge 가 AppButton 라벨과 같은 무게다 — TextButton 49곳이 읽는 슬롯', () {
      expect(t.textTheme.labelLarge?.fontSize, AppTextStyles.body.fontSize);
      expect(t.textTheme.labelLarge?.fontWeight, FontWeight.w700);
    });

    test('textTheme 에 w800 이상이 없다', () {
      final styles = [
        t.textTheme.displayLarge,
        t.textTheme.headlineLarge,
        t.textTheme.headlineMedium,
        t.textTheme.titleLarge,
        t.textTheme.titleMedium,
        t.textTheme.bodyLarge,
        t.textTheme.bodyMedium,
        t.textTheme.labelLarge,
      ].whereType<TextStyle>();
      for (final s in styles) {
        expect(s.fontWeight!.value, lessThanOrEqualTo(FontWeight.w700.value));
      }
    });
  });

  group('lightTheme — Phase 7까지 보류하되 컴파일·구성은 유지한다', () {
    test('생성된다', () {
      expect(AppTheme.lightTheme.brightness, Brightness.light);
    });

    test('Pretendard 를 쓴다', () {
      expect(AppTheme.lightTheme.textTheme.bodyLarge?.fontFamily,
          AppTextStyles.fontFamily);
    });
  });

  group('Spacing', () {
    test('섹션·블록 간격이 추가됐다', () {
      expect(AppSpacing.section, 32.0);
      expect(AppSpacing.block, 48.0);
    });

    test('카드 패딩이 14 에서 16 으로 올랐다', () {
      expect(AppSpacing.card, const EdgeInsets.all(16));
    });

    test('리스트 로우 패딩이 있다', () {
      expect(AppSpacing.listRow,
          const EdgeInsets.symmetric(horizontal: 16, vertical: 13));
    });
  });
}
