import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_radius.dart';
import '../theme/app_spacing.dart';
import 'app_tappable.dart';

/// 카드 변형.
///
/// 구 변형 3종(`surface` `tinted` `outlined`)은 호출부 45건이 아직 쓰고 있어
/// `@Deprecated` 로 남겼다. 이름만 남고 동작은 새 변형으로 바뀐다. Phase 3~6
/// 에서 호출부를 옮길 때 아래 대응표를 따른다.
///
/// | 구 변형          | 새 변형               |
/// |------------------|-----------------------|
/// | `surface`        | `plain`               |
/// | `outlined`       | `plain`               |
/// | `tinted`         | `accentEdge` / `dangerEdge` + 명시적 `edgeColor` |
///
/// `tinted` 는 호출부가 넘긴 `tintColor` 를 그대로 선 색으로 쓰고(없으면
/// accent), 명시적 `edgeColor` 가 있으면 그쪽이 우선한다. `tintAlpha` 는
/// 무시된다. `accentEdge` / `dangerEdge` 로 옮길 때는 `tintColor` 가 더는
/// 읽히지 않으므로 색이 필요하면 `edgeColor` 를 직접 넘긴다.
enum AppCardVariant {
  /// 기본. surface1 면.
  plain,

  /// 카드 안의 박스. surface2 면.
  inset,

  /// 좌측 3px accent 선. 진행 중 리그 등 강조.
  accentEdge,

  /// 좌측 3px danger 선. 거부·경고 배너.
  dangerEdge,

  @Deprecated('AppCardVariant.plain 을 쓸 것. Phase 6에서 제거된다.')
  surface,

  @Deprecated('AppCardVariant.accentEdge 를 쓸 것. 틴트 배경은 폐기했다. Phase 6에서 제거된다.')
  tinted,

  @Deprecated('AppCardVariant.plain 을 쓸 것. 테두리는 폐기했다. Phase 6에서 제거된다.')
  outlined,
}

/// 디자인 시스템 표준 카드.
///
/// **테두리를 그리지 않는다** (spec 3.2). 구역은 surface 밝기 차이로 나누고
/// (`plain` surface1 → `inset` surface2), 깊이를 위한 그림자도 쓰지 않는다.
///
/// 강조는 틴트 배경 대신 **좌측 3px 선**으로 한다. 거부된 인증 배너가 빨간
/// 배경 + 빨간 테두리 + 빨간 아이콘 + 빨간 글씨로 "빨강 4겹"이 되던 것을,
/// 중성 배경에 선 하나(`dangerEdge`)로 줄이기 위해서다. 배경과 테두리를 칠하지
/// 말고, 아이콘·글씨 색도 꼭 필요한 곳 하나에만 준다.
///
/// 탭은 `AppTappable` 을 경유한다. `onTap` 이 없으면 만들지 않는다.
class AppCard extends StatelessWidget {
  const AppCard({
    super.key,
    required this.child,
    this.variant = AppCardVariant.plain,
    this.padding = AppSpacing.card,
    this.margin,
    this.radius,
    this.edgeColor,
    this.onTap,
    @Deprecated('테두리는 폐기했다. 값을 줘도 무시된다. Phase 6에서 제거된다.')
    this.borderColor,
    @Deprecated('테두리는 폐기했다. 값을 줘도 무시된다. Phase 6에서 제거된다.')
    this.borderWidth,
    @Deprecated('tinted 에서만 선 색으로 쓰인다. accentEdge + edgeColor 를 쓸 것. Phase 6에서 제거된다.')
    this.tintColor,
    @Deprecated('틴트는 폐기했다. 값을 줘도 무시된다. Phase 6에서 제거된다.')
    this.tintAlpha,
    @Deprecated('그림자는 폐기했다. 값을 줘도 무시된다. 깊이는 surface 단계로 표현한다. Phase 6에서 제거된다.')
    this.boxShadow,
  });

  final Widget child;
  final AppCardVariant variant;
  final EdgeInsetsGeometry padding;

  /// 카드 바깥 여백. 탭 영역 밖에 적용된다.
  final EdgeInsetsGeometry? margin;

  /// 모서리 반경 오버라이드. 기본은 `AppRadius.lg`.
  final double? radius;

  /// `accentEdge` / `dangerEdge` 의 선 색 오버라이드.
  final Color? edgeColor;

  final VoidCallback? onTap;

  /// 무시된다. 호출부의 컴파일을 유지하려고 남겨둔 파라미터.
  @Deprecated('테두리는 폐기했다. 값을 줘도 무시된다. Phase 6에서 제거된다.')
  final Color? borderColor;

  /// 무시된다.
  @Deprecated('테두리는 폐기했다. 값을 줘도 무시된다. Phase 6에서 제거된다.')
  final double? borderWidth;

  /// `tinted` 변형에서만 좌측 선 색으로 쓰인다(`edgeColor` 가 우선). 그 외 무시.
  @Deprecated('tinted 에서만 선 색으로 쓰인다. accentEdge + edgeColor 를 쓸 것. Phase 6에서 제거된다.')
  final Color? tintColor;

  /// 무시된다.
  @Deprecated('틴트는 폐기했다. 값을 줘도 무시된다. Phase 6에서 제거된다.')
  final double? tintAlpha;

  /// 무시된다.
  @Deprecated('그림자는 폐기했다. 값을 줘도 무시된다. 깊이는 surface 단계로 표현한다. Phase 6에서 제거된다.')
  final List<BoxShadow>? boxShadow;

  static const double _edgeWidth = 3;

  Color get _bg => variant == AppCardVariant.inset
      ? AppColors.surface2
      : AppColors.surface1;

  /// 좌측 선 색. 선이 없는 variant 면 null.
  Color? get _edge {
    switch (variant) {
      case AppCardVariant.accentEdge:
        return edgeColor ?? AppColors.accent;
      // ignore: deprecated_member_use_from_same_package
      case AppCardVariant.tinted:
        // 구 `tinted` 호출부는 강조색을 `tintColor` 로 넘겼다(실측: gold 4곳,
        // accent 2곳, warning 1곳). 이를 그대로 선 색으로 받는다 — 무시하면
        // 1위 강조 카드 4곳이 금색에서 초록으로 바뀐다. `tintAlpha` 는 배경
        // 불투명도용이었으므로 단색 선과 무관하고 계속 무시한다.
        // ignore: deprecated_member_use_from_same_package
        return edgeColor ?? tintColor ?? AppColors.accent;
      case AppCardVariant.dangerEdge:
        return edgeColor ?? AppColors.danger;
      case AppCardVariant.plain:
      case AppCardVariant.inset:
      // ignore: deprecated_member_use_from_same_package
      case AppCardVariant.surface:
      // ignore: deprecated_member_use_from_same_package
      case AppCardVariant.outlined:
        return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final r = radius;
    // ClipRRect 가 3px 선의 모서리를 둥글게 깎는다. 의도된 모양이다.
    final br = r == null ? AppRadius.brLg : BorderRadius.circular(r);
    final edge = _edge;

    Widget body = Padding(padding: padding, child: child);

    if (edge != null) {
      // Row 가 아니라 Stack 이다. Row+Expanded 는 느슨한 폭에서도 가용 폭을
      // 전부 차지해 내용에 맞춰 줄어들지 못한다. passthrough 는 타이트 제약을
      // 그대로 넘기고(스트레치 컬럼), 느슨하면 본문 크기를 따른다. 선은 본문이
      // 정한 크기에 맞춰 좌측에 붙는다.
      body = Stack(
        fit: StackFit.passthrough,
        children: [
          Padding(
            padding: const EdgeInsets.only(left: _edgeWidth),
            child: body,
          ),
          Positioned(
            left: 0,
            top: 0,
            bottom: 0,
            width: _edgeWidth,
            child: SizedBox(
              key: const Key('app-card-edge'),
              child: DecoratedBox(decoration: BoxDecoration(color: edge)),
            ),
          ),
        ],
      );
    }

    Widget result = ClipRRect(
      borderRadius: br,
      child: DecoratedBox(
        decoration: BoxDecoration(color: _bg, borderRadius: br),
        child: body,
      ),
    );

    if (onTap != null) {
      result = AppTappable(
        onTap: onTap,
        radius: br,
        minHitSize: 0,
        child: result,
      );
    }

    final m = margin;
    if (m != null) {
      result = Padding(padding: m, child: result);
    }

    return result;
  }
}
