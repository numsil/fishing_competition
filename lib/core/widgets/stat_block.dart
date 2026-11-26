import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_text_styles.dart';

/// 스탯 강조도.
enum StatEmphasis {
  /// 40px. 화면의 주인공 숫자. 화면당 1개.
  primary,

  /// 20px. 보조 스탯.
  secondary,

  /// 15px. 부수 정보.
  tertiary,
}

/// 단일 스탯 블록.
///
/// **스탯 하나만 렌더한다.** 여러 스탯을 받는 API를 제공하지 않음으로써
/// 균등분할을 구조적으로 막는다 — "아이콘+회색라벨 헤더 / 4등분 /
/// 세로 구분선 / 작은 강조숫자" 조합이 12개 파일에 반복되던 AI
/// 대시보드 패턴의 원인이었다 (spec 2.6).
///
/// 호출부는 `Row`로 배치하되 `Expanded`를 쓰지 않고 `emphasis`를 다르게
/// 줘서 비대칭으로 구성한다. 세로 구분선을 넣지 않는다.
///
/// **대체 대상:** 폐기 위젯 `StatBox`와 `StatNumber`(`stat_widgets.dart`)를
/// 대체한다. Phase 6에서 그 파일이 삭제된다.
///
/// **API가 균등분할을 막지는 못한다.** 위젯 하나가 스탯 하나만 렌더해도
/// 호출부에서 다음 중 어느 것으로든 4등분 대시보드를 다시 만들 수 있다.
/// 전부 금지다.
///  - `Row(children: [Expanded(child: StatBlock…), …])`
///  - 스탯 사이의 `Spacer`
///  - `MainAxisAlignment.spaceEvenly` / `spaceAround`
///  - `GridView`로 스탯 나열
/// 코드 리뷰에서 위 패턴을 보면 `emphasis`를 섞은 비대칭 배치로 되돌린다
/// (docs/DESIGN_SYSTEM.md 7.7).
class StatBlock extends StatelessWidget {
  const StatBlock({
    super.key,
    required this.value,
    required this.label,
    this.unit,
    this.emphasis = StatEmphasis.secondary,
    this.valueColor,
    this.crossAxisAlignment = CrossAxisAlignment.start,
  });

  final String value;
  final String label;
  final String? unit;
  final StatEmphasis emphasis;

  /// 기본 [AppColors.textPrimary]. 에디토리얼 화면의 핵심 숫자에만
  /// accent를 준다 (화면당 2곳 이하).
  final Color? valueColor;

  final CrossAxisAlignment crossAxisAlignment;

  static TextStyle valueStyleOf(StatEmphasis emphasis) => switch (emphasis) {
        StatEmphasis.primary => AppTextStyles.display,
        StatEmphasis.secondary => AppTextStyles.h2,
        StatEmphasis.tertiary => AppTextStyles.body,
      };

  static TextStyle _unitStyleOf(StatEmphasis emphasis) => switch (emphasis) {
        StatEmphasis.primary => AppTextStyles.h3,
        StatEmphasis.secondary => AppTextStyles.bodySm,
        StatEmphasis.tertiary => AppTextStyles.label,
      };

  /// 라벨은 값보다 최소 3px 작다.
  static TextStyle _labelStyleOf(StatEmphasis emphasis) => switch (emphasis) {
        StatEmphasis.primary => AppTextStyles.bodySm,
        StatEmphasis.secondary => AppTextStyles.label,
        StatEmphasis.tertiary => AppTextStyles.label,
      };

  @override
  Widget build(BuildContext context) {
    final vStyle = valueStyleOf(emphasis)
        .copyWith(color: valueColor ?? AppColors.textPrimary);

    // 값 + 단위를 한 줄로 두고, 좁으면 전체를 축소한다.
    // 숫자는 정보이므로 자르지 않는다 (Review Focus 5).
    final valueRow = Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.baseline,
      textBaseline: TextBaseline.alphabetic,
      children: [
        Text(value, style: vStyle, maxLines: 1),
        if (unit != null) ...[
          const SizedBox(width: AppSpacing.xxs),
          Text(
            unit!,
            style: _unitStyleOf(emphasis)
                .copyWith(color: AppColors.textSecondary),
            maxLines: 1,
          ),
        ],
      ],
    );

    return Column(
      crossAxisAlignment: crossAxisAlignment,
      mainAxisSize: MainAxisSize.min,
      children: [
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: crossAxisAlignment == CrossAxisAlignment.end
              ? Alignment.centerRight
              : Alignment.centerLeft,
          child: valueRow,
        ),
        const SizedBox(height: AppSpacing.xs),
        Text(
          label,
          style: _labelStyleOf(emphasis)
              .copyWith(color: AppColors.textSecondary),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
      ],
    );
  }
}
