import 'package:flutter/material.dart';
import '../theme/app_colors.dart';
import '../theme/app_icon_size.dart';
import '../theme/app_radius.dart';
import '../theme/app_text_styles.dart';
import '../extensions/theme_extensions.dart';
import 'app_button.dart';

class ConfirmDialog extends StatelessWidget {
  const ConfirmDialog({
    super.key,
    required this.title,
    required this.content,
    this.cancelText = '취소',
    required this.confirmText,
    this.confirmColor,
    this.icon,
  });

  final String title;
  final String content;
  final String? cancelText;
  final String confirmText;
  /// 아이콘 동그라미의 색. **확인 버튼 색은 더 이상 여기서 오지 않는다** —
  /// 빨강 계열이면 `dangerSolid`, 아니면 `primary` 로 버튼 변형이 정해진다
  /// (AppButton 이 면 색을 토큰으로 들고 있다).
  final Color? confirmColor;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final isDark = context.isDark;
    final accent = confirmColor ?? AppColors.danger;
    // danger/live 는 어두운 면 위의 글자색이다. 버튼 면으로 쓰면 흰 글자
    // 대비가 2.3:1 로 무너지므로 채움 토큰으로 바꾼다. 호출부가 AppColors.error
    // / liveRed 를 넘겨도 값이 danger / live 라 여기서 걸러진다.
    // 빨강 계열이면 '최종 확인' 전용 채움 빨강, 아니면 주 액션.
    final confirmVariant = (accent == AppColors.danger || accent == AppColors.live)
        ? AppButtonVariant.dangerSolid
        : AppButtonVariant.primary;
    final bg = isDark ? AppColors.surface1 : Colors.white;
    final sub = isDark ? AppColors.textSecondary : AppColors.lightTextSub;
    final divider = isDark ? AppColors.surface3 : AppColors.lightDivider;


    return Dialog(
      backgroundColor: bg,
      shape: const RoundedRectangleBorder(borderRadius: AppRadius.brXl),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 28, 24, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[
              Container(
                width: 52,
                height: 52,
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.12),
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, color: accent, size: AppIconSize.lg),
              ),
              const SizedBox(height: 16),
            ],
            Text(
              title,
              // w800 은 토큰 상한(w700) 밖이다.
              style: AppTextStyles.h3.copyWith(fontWeight: FontWeight.w700),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            Text(
              content,
              style: AppTextStyles.body.copyWith(color: sub),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 24),
            SizedBox(height: 1, child: ColoredBox(color: divider)),
            const SizedBox(height: 12),
            Row(
              children: [
                if (cancelText != null) ...[
                  Expanded(
                    child: AppButton(
                      label: cancelText!,
                      variant: AppButtonVariant.secondary,
                      size: AppButtonSize.md,
                      fullWidth: true,
                      onPressed: () => Navigator.pop(context, false),
                    ),
                  ),
                  const SizedBox(width: 10),
                ],
                Expanded(
                  child: AppButton(
                    label: confirmText,
                    variant: confirmVariant,
                    size: AppButtonSize.md,
                    fullWidth: true,
                    onPressed: () => Navigator.pop(context, true),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

Future<bool> showConfirmDialog(
  BuildContext context, {
  required String title,
  required String content,
  String? cancelText = '취소',
  required String confirmText,
  Color? confirmColor,
  IconData? icon,
}) async {
  return await showDialog<bool>(
        context: context,
        builder: (_) => ConfirmDialog(
          title: title,
          content: content,
          cancelText: cancelText,
          confirmText: confirmText,
          confirmColor: confirmColor,
          icon: icon,
        ),
      ) ??
      false;
}
