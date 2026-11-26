import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_radius.dart';
import '../theme/app_spacing.dart';
import '../theme/app_text_styles.dart';

/// 상태 종류.
enum StatusKind { neutral, success, warning, danger }

/// 상태 표시. **점만 색을 갖고 텍스트는 중성색이다.**
///
/// 기존 `InfoChip` / `InfoChipFilled`의 "틴트 배경 + 같은 색 테두리 +
/// 같은 색 아이콘 + 같은 색 텍스트" 조합을 대체한다. 그 조합은 상태
/// 3개가 색만 다른 신호등처럼 보이게 만들었다 (spec 2.5).
class StatusDot extends StatelessWidget {
  const StatusDot({
    super.key,
    required this.label,
    this.status = StatusKind.neutral,
    this.dotSize = 6.0,
  });

  final String label;
  final StatusKind status;
  final double dotSize;

  static Color colorOf(StatusKind status) => switch (status) {
        StatusKind.danger => AppColors.danger,
        StatusKind.warning => AppColors.warning,
        StatusKind.success => AppColors.success,
        StatusKind.neutral => AppColors.textSecondary,
      };

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          key: const Key('status-dot'),
          width: dotSize,
          height: dotSize,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: colorOf(status),
              borderRadius: AppRadius.brPill,
            ),
          ),
        ),
        const SizedBox(width: AppSpacing.sm),
        // Flexible + ellipsis: 좁은 Row 에서 긴 상태 문구가 넘치지 않게 한다.
        Flexible(
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTextStyles.bodySm.copyWith(
              fontWeight: FontWeight.w600,
              color: AppColors.textSecondary,
            ),
          ),
        ),
      ],
    );
  }
}
