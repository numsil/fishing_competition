import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'app_colors.dart';
import 'app_radius.dart';
import 'app_text_styles.dart';

/// 토큰을 `ThemeData` 에 연결한다.
///
/// 테두리는 입력 필드의 focus/error 상태에만 남긴다 (접근성상 필요).
/// 나머지 컴포넌트는 surface 단계로 구분한다.
class AppTheme {
  AppTheme._();

  static ThemeData get darkTheme => ThemeData(
        useMaterial3: true,
        brightness: Brightness.dark,
        fontFamily: AppTextStyles.fontFamily,
        scaffoldBackgroundColor: AppColors.bg,
        colorScheme: const ColorScheme.dark(
          primary: AppColors.accent,
          secondary: AppColors.accentDim,
          surface: AppColors.surface1,
          error: AppColors.danger,
          onPrimary: AppColors.onAccent,
          onSurface: AppColors.textPrimary,
        ),
        appBarTheme: AppBarTheme(
          backgroundColor: AppColors.bg,
          foregroundColor: AppColors.textPrimary,
          elevation: 0,
          scrolledUnderElevation: 0,
          centerTitle: false,
          systemOverlayStyle: SystemUiOverlayStyle.light,
          // fontSize 리터럴을 쓰지 않는다 — 토큰에서 파생시킨다.
          titleTextStyle: AppTextStyles.h2.copyWith(
            fontFamily: AppTextStyles.fontFamily,
            color: AppColors.textPrimary,
          ),
        ),
        cardTheme: const CardThemeData(
          color: AppColors.surface1,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: AppRadius.brLg,
            side: BorderSide.none,
          ),
        ),
        elevatedButtonTheme: ElevatedButtonThemeData(
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.accent,
            foregroundColor: AppColors.onAccent,
            minimumSize: const Size(double.infinity, 52),
            shape: const RoundedRectangleBorder(
              borderRadius: AppRadius.brMd,
            ),
            textStyle: _buttonText,
          ),
        ),
        inputDecorationTheme: const InputDecorationTheme(
          filled: true,
          fillColor: AppColors.surface3,
          border: OutlineInputBorder(
            borderRadius: AppRadius.brMd,
            borderSide: BorderSide.none,
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: AppRadius.brMd,
            borderSide: BorderSide.none,
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: AppRadius.brMd,
            borderSide: BorderSide(color: AppColors.accent, width: 1.5),
          ),
          errorBorder: OutlineInputBorder(
            borderRadius: AppRadius.brMd,
            borderSide: BorderSide(color: AppColors.danger),
          ),
          focusedErrorBorder: OutlineInputBorder(
            borderRadius: AppRadius.brMd,
            borderSide: BorderSide(color: AppColors.danger, width: 1.5),
          ),
          hintStyle: TextStyle(color: AppColors.textHint),
          contentPadding: EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        ),
        dividerTheme: const DividerThemeData(
          color: AppColors.surface3,
          thickness: 1,
          space: 1,
        ),
        bottomNavigationBarTheme: const BottomNavigationBarThemeData(
          backgroundColor: AppColors.surface1,
          selectedItemColor: AppColors.accent,
          unselectedItemColor: AppColors.textSecondary,
          type: BottomNavigationBarType.fixed,
          elevation: 0,
        ),
        tabBarTheme: TabBarThemeData(
          labelColor: AppColors.accent,
          unselectedLabelColor: AppColors.textSecondary,
          indicatorColor: AppColors.accent,
          indicatorSize: TabBarIndicatorSize.tab,
          dividerColor: Colors.transparent,
          // fontFamily 를 명시해야 한다 — ThemeData.fontFamily 는 textTheme
          // 에만 적용되고 컴포넌트 테마의 TextStyle 에는 상속되지 않는다.
          labelStyle: AppTextStyles.bodySm.copyWith(
            fontFamily: AppTextStyles.fontFamily,
            fontWeight: FontWeight.w700,
          ),
          unselectedLabelStyle: AppTextStyles.bodySm.copyWith(
            fontFamily: AppTextStyles.fontFamily,
          ),
        ),
        chipTheme: ChipThemeData(
          backgroundColor: AppColors.surface2,
          selectedColor: AppColors.accent.withValues(alpha: 0.2),
          labelStyle: AppTextStyles.bodySm.copyWith(
            fontFamily: AppTextStyles.fontFamily,
            color: AppColors.textPrimary,
          ),
          side: BorderSide.none,
          shape: const RoundedRectangleBorder(borderRadius: AppRadius.brSm),
        ),
        dialogTheme: DialogThemeData(
          backgroundColor: AppColors.surface1,
          surfaceTintColor: Colors.transparent,
          shape: const RoundedRectangleBorder(borderRadius: AppRadius.brXl),
          titleTextStyle: AppTextStyles.h3.copyWith(
            fontFamily: AppTextStyles.fontFamily,
            color: AppColors.textPrimary,
          ),
          contentTextStyle: AppTextStyles.bodySm.copyWith(
            fontFamily: AppTextStyles.fontFamily,
            color: AppColors.textSecondary,
          ),
        ),
        bottomSheetTheme: const BottomSheetThemeData(
          backgroundColor: AppColors.surface1,
          surfaceTintColor: Colors.transparent,
          shape: RoundedRectangleBorder(borderRadius: AppRadius.brTopXl),
        ),
        snackBarTheme: SnackBarThemeData(
          backgroundColor: AppColors.surface2,
          contentTextStyle: AppTextStyles.body.copyWith(
            fontFamily: AppTextStyles.fontFamily,
            color: AppColors.textPrimary,
          ),
          shape: const RoundedRectangleBorder(borderRadius: AppRadius.brMd),
          behavior: SnackBarBehavior.floating,
        ),
        textTheme: _textTheme(AppColors.textPrimary, AppColors.textSecondary),
      );

  /// Phase 7까지 쓰이지 않는다. 컴파일과 dark 와의 구조 대칭만 유지한다.
  static ThemeData get lightTheme => ThemeData(
        useMaterial3: true,
        brightness: Brightness.light,
        fontFamily: AppTextStyles.fontFamily,
        scaffoldBackgroundColor: AppColors.lightBg,
        colorScheme: const ColorScheme.light(
          primary: AppColors.navy,
          secondary: AppColors.navyLight,
          surface: AppColors.lightSurface,
          error: AppColors.danger,
          onPrimary: Colors.white,
          onSurface: AppColors.lightText,
        ),
        appBarTheme: AppBarTheme(
          backgroundColor: AppColors.lightBg,
          foregroundColor: AppColors.lightText,
          elevation: 0,
          scrolledUnderElevation: 0,
          centerTitle: false,
          systemOverlayStyle: SystemUiOverlayStyle.dark,
          titleTextStyle: AppTextStyles.h2.copyWith(
            fontFamily: AppTextStyles.fontFamily,
            color: AppColors.lightText,
          ),
        ),
        cardTheme: const CardThemeData(
          color: AppColors.lightSurface,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: AppRadius.brLg,
            side: BorderSide.none,
          ),
        ),
        elevatedButtonTheme: ElevatedButtonThemeData(
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.navy,
            foregroundColor: Colors.white,
            minimumSize: const Size(double.infinity, 52),
            shape: const RoundedRectangleBorder(
              borderRadius: AppRadius.brMd,
            ),
            textStyle: _buttonText,
          ),
        ),
        inputDecorationTheme: const InputDecorationTheme(
          filled: true,
          // 라이트 전용 surface 토큰이 아직 없어 기존 구분선 색을 채움색으로 쓴다.
          fillColor: AppColors.lightDivider,
          border: OutlineInputBorder(
            borderRadius: AppRadius.brMd,
            borderSide: BorderSide.none,
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: AppRadius.brMd,
            borderSide: BorderSide.none,
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: AppRadius.brMd,
            borderSide: BorderSide(color: AppColors.navy, width: 1.5),
          ),
          errorBorder: OutlineInputBorder(
            borderRadius: AppRadius.brMd,
            borderSide: BorderSide(color: AppColors.danger),
          ),
          focusedErrorBorder: OutlineInputBorder(
            borderRadius: AppRadius.brMd,
            borderSide: BorderSide(color: AppColors.danger, width: 1.5),
          ),
          hintStyle: TextStyle(color: AppColors.lightTextSub),
          contentPadding: EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        ),
        dividerTheme: const DividerThemeData(
          color: AppColors.lightDivider,
          thickness: 1,
          space: 1,
        ),
        bottomNavigationBarTheme: const BottomNavigationBarThemeData(
          backgroundColor: AppColors.lightSurface,
          selectedItemColor: AppColors.navy,
          unselectedItemColor: AppColors.lightTextSub,
          type: BottomNavigationBarType.fixed,
          elevation: 0,
        ),
        tabBarTheme: TabBarThemeData(
          labelColor: AppColors.navy,
          unselectedLabelColor: AppColors.lightTextSub,
          indicatorColor: AppColors.navy,
          indicatorSize: TabBarIndicatorSize.tab,
          dividerColor: Colors.transparent,
          // fontFamily 를 명시해야 한다 — ThemeData.fontFamily 는 textTheme
          // 에만 적용되고 컴포넌트 테마의 TextStyle 에는 상속되지 않는다.
          labelStyle: AppTextStyles.bodySm.copyWith(
            fontFamily: AppTextStyles.fontFamily,
            fontWeight: FontWeight.w700,
          ),
          unselectedLabelStyle: AppTextStyles.bodySm.copyWith(
            fontFamily: AppTextStyles.fontFamily,
          ),
        ),
        chipTheme: ChipThemeData(
          backgroundColor: AppColors.lightDivider,
          selectedColor: AppColors.navy.withValues(alpha: 0.15),
          labelStyle: AppTextStyles.bodySm.copyWith(
            fontFamily: AppTextStyles.fontFamily,
            color: AppColors.lightText,
          ),
          side: BorderSide.none,
          shape: const RoundedRectangleBorder(borderRadius: AppRadius.brSm),
        ),
        dialogTheme: DialogThemeData(
          backgroundColor: AppColors.lightSurface,
          surfaceTintColor: Colors.transparent,
          shape: const RoundedRectangleBorder(borderRadius: AppRadius.brXl),
          titleTextStyle: AppTextStyles.h3.copyWith(
            fontFamily: AppTextStyles.fontFamily,
            color: AppColors.lightText,
          ),
          contentTextStyle: AppTextStyles.bodySm.copyWith(
            fontFamily: AppTextStyles.fontFamily,
            color: AppColors.lightTextSub,
          ),
        ),
        bottomSheetTheme: const BottomSheetThemeData(
          backgroundColor: AppColors.lightSurface,
          surfaceTintColor: Colors.transparent,
          shape: RoundedRectangleBorder(borderRadius: AppRadius.brTopXl),
        ),
        snackBarTheme: SnackBarThemeData(
          backgroundColor: AppColors.lightText,
          contentTextStyle: AppTextStyles.body.copyWith(
            fontFamily: AppTextStyles.fontFamily,
            color: Colors.white,
          ),
          shape: const RoundedRectangleBorder(borderRadius: AppRadius.brMd),
          behavior: SnackBarBehavior.floating,
        ),
        textTheme: _textTheme(AppColors.lightText, AppColors.lightTextSub),
      );

  /// ElevatedButton 글자. Phase 6에서 ElevatedButton 과 함께 제거된다.
  static final TextStyle _buttonText = AppTextStyles.body.copyWith(
    fontFamily: AppTextStyles.fontFamily,
    fontWeight: FontWeight.w700,
  );

  /// 토큰 스케일을 Material `TextTheme` 슬롯에 매핑한다.
  static TextTheme _textTheme(Color primary, Color secondary) {
    TextStyle s(TextStyle base, Color c) => base.copyWith(
          fontFamily: AppTextStyles.fontFamily,
          color: c,
        );
    return TextTheme(
      displayLarge: s(AppTextStyles.display, primary),
      headlineLarge: s(AppTextStyles.h1, primary),
      headlineMedium: s(AppTextStyles.h2, primary),
      titleLarge: s(AppTextStyles.h2, primary),
      titleMedium: s(AppTextStyles.h3, primary),
      bodyLarge: s(AppTextStyles.body, primary),
      bodyMedium: s(AppTextStyles.bodySm, secondary),
      // labelLarge 는 TextButton / OutlinedButton / FilledButton 이 읽는
      // 슬롯이다. lib/features 에 49곳(TextButton 37 · OutlinedButton 10 ·
      // FilledButton 2)이 있으므로 AppButton 의 라벨 스타일(body w700)과
      // 맞춰야 한다. bodySm 으로 두면 49개 버튼이 전보다 작고 가벼워진다.
      labelLarge: s(
        AppTextStyles.body.copyWith(fontWeight: FontWeight.w700),
        primary,
      ),
      labelSmall: s(AppTextStyles.label, secondary),
    );
  }
}
