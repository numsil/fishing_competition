import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_radius.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/widgets/app_button.dart';
import '../data/capture_target.dart';
import '../data/catch_box_item.dart';
import 'widgets/catch_box_photo.dart';

/// 찍은 직후 시트에서 누른 것.
enum CaptureSheetAction { another, input, done, changeTarget }

/// 찍은 직후 시트 (스펙 §5-5, 2026-12-15 정리). 밖을 눌러 닫으면 null —
/// 완료와 같다. 완료가 맨 아래 제일 큰 주 버튼이다(2026-12-20 사용자 요청).
///
/// ```
/// [사진] 보관함에 저장했어요                 [바꾸기]
///        백곡지 리그 · 이번에 2장
/// [  한 장 더 찍기  ]  [   길이 입력   ]
/// [                완료                ]
/// ```
///
/// [shots] 는 이번 흐름에서 찍은 사진(1장 이상). 사진은 마지막 장을 보여 준다.
Future<CaptureSheetAction?> showCaptureSavedSheet(
  BuildContext context, {
  required CaptureTarget target,
  required List<CatchBoxItem> shots,
}) {
  assert(shots.isNotEmpty, '찍은 사진이 있어야 저장됨 시트를 띄운다');
  return showModalBottomSheet<CaptureSheetAction>(
    context: context,
    builder: (_) => _CaptureSavedSheet(target: target, shots: shots),
  );
}

class _CaptureSavedSheet extends StatelessWidget {
  const _CaptureSavedSheet({required this.target, required this.shots});

  final CaptureTarget target;
  final List<CatchBoxItem> shots;

  static const double _thumb = 56;

  @override
  Widget build(BuildContext context) {
    void pick(CaptureSheetAction a) => Navigator.pop(context, a);

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.xl,
          AppSpacing.xxl,
          AppSpacing.xl,
          AppSpacing.lg,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                ClipRRect(
                  borderRadius: AppRadius.brSm,
                  child: CatchBoxPhoto(
                    item: shots.last,
                    width: _thumb,
                    height: _thumb,
                  ),
                ),
                const SizedBox(width: AppSpacing.lg),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        '보관함에 저장했어요',
                        style: AppTextStyles.h3.copyWith(
                          color: AppColors.textPrimary,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.xxs),
                      Text(
                        '${target.label} · 이번에 ${shots.length}장',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTextStyles.bodySm.copyWith(
                          color: AppColors.textSecondary,
                        ),
                      ),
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
              ],
            ),
            const SizedBox(height: AppSpacing.xxl),
            Row(
              children: [
                Expanded(
                  child: AppButton(
                    label: '한 장 더 찍기',
                    fullWidth: true,
                    variant: AppButtonVariant.secondary,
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
              ],
            ),
            const SizedBox(height: AppSpacing.md),
            AppButton(
              label: '완료',
              fullWidth: true,
              onPressed: () => pick(CaptureSheetAction.done),
            ),
          ],
        ),
      ),
    );
  }
}
