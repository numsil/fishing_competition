import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_text_styles.dart';
import '../extensions/theme_extensions.dart';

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
    this.autofocus = false,
    this.textInputAction,
    this.onSubmitted,
    this.inputFormatters,
    this.focusNode,
    this.textAlign = TextAlign.start,
  });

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

  @override
  Widget build(BuildContext context) {
    final labelColor =
        context.isDark ? AppColors.textPrimary : AppColors.lightText;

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
          autofocus: autofocus,
          textInputAction: textInputAction,
          onFieldSubmitted: onSubmitted,
          inputFormatters: inputFormatters,
          decoration: InputDecoration(
            hintText: hint,
            prefixIcon: prefixIcon,
            suffixIcon: suffixIcon,
            helperText: helperText,
            counterText: '',
          ),
        ),
      ],
    );
  }
}
