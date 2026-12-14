import 'package:flutter/material.dart';

import '../../../core/extensions/theme_extensions.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/widgets/app_button.dart';
import '../data/capture_target.dart';

/// 찍은 직후 시트에서 누른 것.
enum CaptureSheetAction { another, input, done, changeTarget }

/// 찍은 직후 시트 (스펙 §5-5). 밖을 눌러 닫으면 null — 완료와 같다.
///
/// ```
/// 📷 백곡지 리그 보관함에 저장됨     [바꾸기]
/// [한 장 더]    [길이 입력]    [완료]
/// ```
Future<CaptureSheetAction?> showCaptureSavedSheet(
  BuildContext context, {
  required CaptureTarget target,
  required int count,
}) =>
    showModalBottomSheet<CaptureSheetAction>(
      context: context,
      builder: (_) => _CaptureSavedSheet(target: target, count: count),
    );

class _CaptureSavedSheet extends StatelessWidget {
  const _CaptureSavedSheet({required this.target, required this.count});

  final CaptureTarget target;

  /// 이번 흐름에서 찍은 장수.
  final int count;

  @override
  Widget build(BuildContext context) {
    final sub =
        context.isDark ? AppColors.textSecondary : AppColors.lightTextSub;
    void pick(CaptureSheetAction a) => Navigator.pop(context, a);

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
            AppSpacing.xl, AppSpacing.xl, AppSpacing.xl, AppSpacing.lg),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text('📷 ${target.label} 보관함에 저장됨',
                        style: AppTextStyles.h3),
                    if (count > 1) ...[
                      const SizedBox(height: AppSpacing.xxs),
                      Text('이번에 $count장 찍었어요',
                          style: AppTextStyles.bodySm.copyWith(color: sub)),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              AppButton(
                label: '바꾸기',
                fullWidth: false,
                size: AppButtonSize.sm,
                variant: AppButtonVariant.quiet,
                onPressed: () => pick(CaptureSheetAction.changeTarget),
              ),
            ]),
            const SizedBox(height: AppSpacing.xl),
            Row(children: [
              Expanded(
                child: AppButton(
                  label: '한 장 더',
                  fullWidth: true,
                  onPressed: () => pick(CaptureSheetAction.another),
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: AppButton(
                  label: target.isWeightRule ? '무게 입력' : '길이 입력',
                  fullWidth: true,
                  variant: AppButtonVariant.secondary,
                  onPressed: () => pick(CaptureSheetAction.input),
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: AppButton(
                  label: '완료',
                  fullWidth: true,
                  variant: AppButtonVariant.secondary,
                  onPressed: () => pick(CaptureSheetAction.done),
                ),
              ),
            ]),
          ],
        ),
      ),
    );
  }
}
