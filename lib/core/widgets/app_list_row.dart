import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../theme/app_colors.dart';
import '../theme/app_icon_size.dart';
import '../theme/app_radius.dart';
import '../theme/app_spacing.dart';
import '../theme/app_text_styles.dart';
import 'app_tappable.dart';

/// 리스트 행. 관리·설정 성격 화면의 기본 단위.
///
/// Material `ListTile` 을 대체한다. 좌측에 라벨(+결과를 설명하는 서브텍스트),
/// 우측에 값 또는 화살표를 둔다.
///
/// **Phase 5 이관 방법.** 설정 화면은 "카드 > 칩 > 버튼 + 구분선" 대신
/// `섹션 제목 → AppListGroup(children: [AppListRow, ...])` 로 짠다.
/// - 이동하는 항목: `onTap` 만 준다 (chevron 이 자동으로 붙는다).
/// - 현재 값이 있는 항목: `value` 를 준다 (chevron 대신 값이 나온다).
/// - 스위치·배지 등: `trailing` 을 준다.
/// - 파괴적 액션: `danger: true`. 결과는 `subtitle` 에 중성색으로 적는다.
///
/// 우측 요소 우선순위: [trailing] > [value] > chevron. [trailing] 을 주면
/// [value] 는 무시되고 둘이 겹치지 않는다. chevron 은
/// `onTap != null && showChevron && trailing == null && value == null && !danger`
/// 일 때만 그린다.
///
/// **`danger` 는 라벨만 빨강이다.** 배경 틴트, 테두리, 빨간 서브텍스트를
/// 겹쳐 칠하지 않는다(빨강 1겹). chevron 도 그리지 않는다 — 화살표는 "다른
/// 화면으로 이동"을 뜻하는데 파괴적 행은 이동이 아니라 실행이기 때문이다.
///
/// 폭: 타이트한 폭(스트레치 컬럼, ListView)에서는 전체 폭을 채우고, 느슨한
/// 폭(Center 등)에서는 내용에 맞춘다. 탭은 `AppTappable` 을 경유하며 `onTap`
/// 이 없으면 만들지 않는다.
class AppListRow extends StatelessWidget {
  const AppListRow({
    super.key,
    required this.label,
    this.subtitle,
    this.value,
    this.trailing,
    this.onTap,
    this.danger = false,
    this.showChevron = true,
  });

  final String label;

  /// 현재 상태 또는 액션의 결과를 한 줄로 설명한다.
  final String? subtitle;

  /// 우측 값. [trailing] 이 있으면 무시된다.
  final String? value;

  /// 우측 커스텀 위젯. [value] 와 chevron 을 모두 대체한다.
  final Widget? trailing;

  final VoidCallback? onTap;

  /// 파괴적 액션. **라벨만** 빨강이 된다. 배경 틴트·chevron 없음.
  final bool danger;

  final bool showChevron;

  @override
  Widget build(BuildContext context) {
    final labelColor = danger ? AppColors.danger : AppColors.textPrimary;

    // 우측 요소 결정. 우선순위: trailing > value > chevron.
    Widget? right;
    if (trailing != null) {
      right = trailing;
    } else if (value != null) {
      right = Text(
        value!,
        style: AppTextStyles.body.copyWith(color: AppColors.textSecondary),
      );
    } else if (onTap != null && showChevron && !danger) {
      right = const Icon(
        LucideIcons.chevronRight,
        key: Key('app-list-row-chevron'),
        size: AppIconSize.sm,
        color: AppColors.textTertiary,
      );
    }

    // Row + Expanded 가 아니다. Expanded 는 느슨한 폭에서도 가용 폭을 전부
    // 차지해 내용에 맞춰 줄어들지 못한다. mainAxisSize.min 의 Row 는 타이트
    // 폭에서 그 폭으로 clamp 되고(spaceBetween 이 우측 요소를 끝으로 민다),
    // 느슨한 폭에서는 내용 크기가 된다. 라벨은 Flexible 이라 긴 글은 줄바꿈.
    Widget body = Padding(
      padding: AppSpacing.listRow,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Flexible(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  label,
                  style: AppTextStyles.h3.copyWith(color: labelColor),
                ),
                if (subtitle != null) ...[
                  const SizedBox(height: AppSpacing.xxs),
                  Text(
                    subtitle!,
                    style: AppTextStyles.bodySm
                        .copyWith(color: AppColors.textSecondary),
                  ),
                ],
              ],
            ),
          ),
          if (right != null) ...[
            const SizedBox(width: AppSpacing.lg),
            right,
          ],
        ],
      ),
    );

    if (onTap != null) {
      body = AppTappable(
        onTap: onTap,
        minHitSize: 0,
        child: body,
      );
    }

    return body;
  }
}

/// [AppListRow] 들을 묶는 컨테이너.
///
/// surface1 면 + md(14) radius. **외곽 테두리는 없다.** 로우 사이에만
/// surface3 1px hairline 을 넣는다(n개면 n-1개). `Divider` 위젯을 쓰지 않는다.
///
/// 폭: 타이트하면 전체 폭, 느슨하면 가장 넓은 행에 맞추고 모든 행과 hairline
/// 이 그 폭만큼 펼쳐진다.
class AppListGroup extends StatelessWidget {
  const AppListGroup({super.key, required this.children, this.margin});

  final List<Widget> children;
  final EdgeInsetsGeometry? margin;

  @override
  Widget build(BuildContext context) {
    final rows = <Widget>[];
    for (var i = 0; i < children.length; i++) {
      if (i > 0) {
        // 같은 부모의 형제에 같은 Key 를 줄 수 없으므로 Key 는 한 겹 안쪽에 둔다.
        rows.add(const SizedBox(
          height: 1,
          child: SizedBox(
            key: Key('app-list-group-hairline'),
            child: DecoratedBox(
              decoration: BoxDecoration(color: AppColors.surface3),
            ),
          ),
        ));
      }
      rows.add(children[i]);
    }

    // stretch 만으로는 느슨한 폭에서 화면 전체로 펼쳐진다(타이트 제약 =
    // maxWidth). IntrinsicWidth 가 먼저 "가장 넓은 행" 폭을 정하고, stretch 가
    // 그 폭으로 행과 hairline 을 맞춘다. 타이트 폭에서는 그 폭이 그대로 쓰인다.
    Widget result = ClipRRect(
      borderRadius: AppRadius.brMd,
      child: DecoratedBox(
        decoration: const BoxDecoration(
          color: AppColors.surface1,
          borderRadius: AppRadius.brMd,
        ),
        child: IntrinsicWidth(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: rows,
          ),
        ),
      ),
    );

    if (margin != null) {
      result = Padding(padding: margin!, child: result);
    }

    return result;
  }
}
