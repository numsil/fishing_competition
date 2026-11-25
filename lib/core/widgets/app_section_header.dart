import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_text_styles.dart';

/// 섹션 헤더. 기존 `SectionLabel` 을 대체한다.
///
/// 기본은 h3(17 w600) 제목(`textPrimary`) + 선택적 우측 보조값
/// (`textSecondary`, 개수 등)이다. 테두리·배경은 없다.
///
/// [micro] 는 10px 대문자 라벨(`textTertiary`)로 **에디토리얼 화면 전용**이다
/// (spec 3.1). 관리·리스트 화면에는 쓰지 않는다. **`textTertiary` 는 `bg`
/// 위에서만 WCAG AA 를 통과한다 — 카드(surface1~3) 안에서는 쓰지 말 것.**
///
/// 폭: 타이트한 폭에서는 전체 폭을 채우고 [value] 가 우측 끝에 붙는다.
/// 느슨한 폭(Align 등)에서는 내용에 맞춘다. 좌우 여백은 호출부가 정한다.
class AppSectionHeader extends StatelessWidget {
  const AppSectionHeader({
    super.key,
    required this.title,
    this.value,
    this.micro = false,
  });

  final String title;

  /// 우측 보조값 (개수 등).
  final String? value;

  /// 10px 대문자 라벨. 에디토리얼 화면 전용, bg 위에서만.
  final bool micro;

  @override
  Widget build(BuildContext context) {
    final titleStyle = micro
        ? AppTextStyles.label.copyWith(color: AppColors.textTertiary)
        : AppTextStyles.h3.copyWith(color: AppColors.textPrimary);

    // Row + Expanded 가 아니다. Expanded 는 느슨한 폭에서도 가용 폭을 전부
    // 차지한다. mainAxisSize.min + Flexible + spaceBetween 은 타이트 폭에서
    // value 를 끝으로 밀고, 느슨한 폭에서는 내용 크기가 된다.
    return Row(
      mainAxisSize: MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      crossAxisAlignment: CrossAxisAlignment.baseline,
      textBaseline: TextBaseline.alphabetic,
      children: [
        Flexible(
          child: Text(
            // 한글에는 영향이 없고 영문 라벨("LIVE")에만 적용된다.
            micro ? title.toUpperCase() : title,
            style: titleStyle,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
        if (value != null) ...[
          const SizedBox(width: AppSpacing.md),
          Text(
            value!,
            style:
                AppTextStyles.bodySm.copyWith(color: AppColors.textSecondary),
          ),
        ],
      ],
    );
  }
}
