import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_text_styles.dart';
import '../extensions/theme_extensions.dart';

/// 입력 글자 크기.
///
/// 길이·무게처럼 한눈에 읽혀야 하는 숫자 칸만 크게 쓴다.
enum AppTextFieldSize {
  /// 기본. 테마 글자(본문) 그대로.
  md,

  /// h2 크기. 버튼(lg) 옆에 나란히 둘 때 높이가 맞는다.
  lg,

  /// h1 크기. 화면의 주인공인 숫자 하나.
  xl,
}

/// 디자인 시스템 표준 텍스트 입력 필드.
/// 라벨 + TextFormField + 헬퍼/에러 텍스트의 조합을 통일한다.
/// `InputDecorationTheme`을 따르므로 외곽선/포커스 색은 ThemeData에서 관리됨.
class AppTextField extends StatelessWidget {
  const AppTextField({
    super.key,
    this.label,
    this.hint,
    this.controller,
    this.initialValue,
    this.onChanged,
    this.validator,
    this.keyboardType,
    this.obscureText = false,
    this.maxLines = 1,
    this.minLines,
    this.maxLength,
    this.prefixIcon,
    this.suffixIcon,
    this.helperText,
    this.enabled = true,
    this.readOnly = false,
    this.autofocus = false,
    this.textInputAction,
    this.onSubmitted,
    this.inputFormatters,
    this.focusNode,
    this.textAlign = TextAlign.start,
    this.size = AppTextFieldSize.md,
    this.unit,
  }) : assert(unit == null || suffixIcon == null,
            'unit 은 suffixIcon 자리에 그린다. 둘 중 하나만 줄 것');

  final String? label;
  final String? hint;
  final TextEditingController? controller;
  final String? initialValue;
  final ValueChanged<String>? onChanged;
  final FormFieldValidator<String>? validator;
  final TextInputType? keyboardType;
  final bool obscureText;
  final int maxLines;
  final int? minLines;
  final int? maxLength;
  final Widget? prefixIcon;
  final Widget? suffixIcon;
  final String? helperText;
  final bool enabled;

  /// 보여 주기만 하고 고칠 수 없는 칸. [enabled] 를 끈 칸과 달리 글자가
  /// 흐려지지 않는다(리그 조과의 찍은 곳처럼 읽혀야 하는 값).
  final bool readOnly;
  final bool autofocus;
  final TextInputAction? textInputAction;
  final ValueChanged<String>? onSubmitted;
  final List<TextInputFormatter>? inputFormatters;

  /// 숫자처럼 짧은 값은 가운데로 둔다. 칸이 좁을 때 왼쪽 정렬이면
  /// 값이 한쪽에 붙어 버튼 사이에서 비뚤어 보인다.
  final TextAlign textAlign;

  /// 칸이 포커스를 얻었는지 바깥에서 알아야 할 때 넘긴다.
  /// 탭하는 순간 추천 목록을 띄우는 화면(리그 초대 등)이 쓴다.
  final FocusNode? focusNode;

  /// 입력 글자 크기. 안내 글씨도 같은 크기로 그린다.
  final AppTextFieldSize size;

  /// 칸 안 오른쪽에 늘 보이는 단위 (예: 'cm', 'g'). 비어 있어도 보인다.
  ///
  /// 칸 밖 제목에 '(cm)' 를 또 붙이지 않는다 — 단위가 두 번 나온다.
  final String? unit;

  /// 큰 숫자 칸의 글자. md 는 테마를 그대로 따른다(null).
  TextStyle? get _textStyle => switch (size) {
        AppTextFieldSize.md => null,
        AppTextFieldSize.lg => AppTextStyles.h2,
        AppTextFieldSize.xl => AppTextStyles.h1,
      };

  @override
  Widget build(BuildContext context) {
    final labelColor =
        context.isDark ? AppColors.textPrimary : AppColors.lightText;
    final big = _textStyle;
    // 안내 글씨는 숫자와 같은 크기에 테마의 안내 색을 입힌다. 바탕색과
    // 같은 색을 직접 주면 안 보인다(2026-12-15 길이 칸 버그).
    final hintStyle = big?.merge(
        Theme.of(context).inputDecorationTheme.hintStyle);
    final unitText = unit;

    return Column(
      // 내용만큼만 차지한다. 기본값(max)이면 세로를 전부 먹어서, 다이얼로그
      // 안에 넣었을 때 다이얼로그가 화면 끝까지 늘어난다 — 참가 비밀번호
      // 창이 입력칸 하나에 화면 높이를 다 쓰고 있었다.
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (label != null) ...[
          Text(
            label!,
            style: AppTextStyles.bodySm.copyWith(
              fontWeight: FontWeight.w600,
              color: labelColor,
            ),
          ),
          const SizedBox(height: AppSpacing.md),
        ],
        TextFormField(
          controller: controller,
          focusNode: focusNode,
          textAlign: textAlign,
          initialValue: initialValue,
          onChanged: onChanged,
          validator: validator,
          keyboardType: keyboardType,
          obscureText: obscureText,
          maxLines: obscureText ? 1 : maxLines,
          minLines: minLines,
          maxLength: maxLength,
          enabled: enabled,
          readOnly: readOnly,
          autofocus: autofocus,
          textInputAction: textInputAction,
          onFieldSubmitted: onSubmitted,
          inputFormatters: inputFormatters,
          style: big,
          decoration: InputDecoration(
            hintText: hint,
            hintStyle: hintStyle,
            prefixIcon: prefixIcon,
            suffixIcon: unitText == null
                ? suffixIcon
                : _UnitText(unitText, dark: context.isDark),
            helperText: helperText,
            counterText: '',
            contentPadding: big == null
                ? null
                : const EdgeInsets.symmetric(
                    horizontal: AppSpacing.xl, vertical: AppSpacing.lg),
          ),
        ),
      ],
    );
  }
}

/// 칸 안 오른쪽 단위 글자.
///
/// `suffixIcon` 자리는 기본으로 48×48 을 잡는다. 글자 크기만큼만 차지하게
/// 가로·세로를 글자에 맞춘다(세로까지 늘어나면 칸 높이가 커진다).
class _UnitText extends StatelessWidget {
  const _UnitText(this.text, {required this.dark});

  final String text;
  final bool dark;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(left: AppSpacing.sm, right: AppSpacing.xl),
        child: Align(
          widthFactor: 1,
          heightFactor: 1,
          child: Text(
            text,
            style: AppTextStyles.body.copyWith(
              fontWeight: FontWeight.w600,
              color: dark ? AppColors.textSecondary : AppColors.lightTextSub,
            ),
          ),
        ),
      );
}
