import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_text_styles.dart';
import 'app_icon_button.dart';

/// 공용 AppBar.
///
/// 화면마다 개별 구현되던 AppBar(리터럴 `appBar: AppBar(` 38곳 + 헬퍼 1곳)는
/// 타이틀 크기와 액션 간격이 달랐다. 이 위젯으로 통일한다.
///
/// 뒤로가기는 Material `BackButton` 대신 [AppIconButton]을 쓴다 —
/// 아이콘 체계와 탭 반응을 앱 전체와 맞추기 위해서다.
///
/// ## 기존 `AppBar` 치환 방법 (Phase 3)
///
/// | 기존 `AppBar`                         | `AppAppBar`                          |
/// |---------------------------------------|--------------------------------------|
/// | `title: Text('...')` (글자만)          | `title: '...'` (h2, 한 줄 ellipsis)   |
/// | `title: Row/Column/아바타 등 커스텀`     | `titleWidget: ...` (title 보다 우선)  |
/// | `actions: [IconButton(...)]`          | `actions: [AppIconButton(...)]`      |
/// | `bottom: TabBar(...)`                 | `bottom: TabBar(...)` (높이 자동 반영) |
/// | `leading: BackButton / automaticallyImplyLeading` | 자동. 숨기려면 `showBack: false` |
/// | `leading: IconButton(chevronLeft)` (중복 뒤로가기) | **삭제한다.** 자동으로 그려진다 |
/// | `leading: IconButton(close)` (닫기 흐름)  | `leadingIcon: LucideIcons.x` + `leadingSemanticLabel: '닫기'` |
/// | `centerTitle`, `elevation`, `backgroundColor`, `titleTextStyle` | 지정하지 않는다 — 고정값 |
///
/// 우측 끝 여백은 이 위젯이 [AppSpacing.md]로 붙이므로 `actions` 끝에
/// `SizedBox`를 직접 넣지 않는다.
class AppAppBar extends StatelessWidget implements PreferredSizeWidget {
  const AppAppBar({
    super.key,
    this.title,
    this.titleWidget,
    this.actions = const [],
    this.showBack = true,
    this.onBack,
    this.bottom,
    this.leadingIcon = LucideIcons.chevronLeft,
    this.leadingSemanticLabel = '뒤로',
    this.leadingEnabled = true,
  });

  /// h2 · textPrimary · 한 줄 ellipsis. [titleWidget]이 있으면 무시된다.
  final String? title;

  /// [title]보다 우선한다. 글자 외의 커스텀 타이틀용.
  final Widget? titleWidget;

  final List<Widget> actions;

  /// 뒤로가기(leading) 표시 여부. `false` 면 항상 숨긴다(절대적 차단).
  ///
  /// `true` 일 때는 `Navigator.canPop()` 이 true **이거나** [onBack] 이
  /// 있으면 그린다. `context.go` 로 진입해 스택이 비어 있어도 [onBack] 을
  /// 넘기면 버튼이 나온다 (signup 이 로그인으로 돌아가는 경로). 따라서
  /// 그런 호출부의 [onBack] 은 중복이 아니므로 지우지 않는다.
  final bool showBack;

  /// 기본 동작은 `Navigator.maybePop`. 넘기면 `canPop` 이 false 인 화면에서도
  /// 뒤로가기가 그려진다 ([showBack] 참고).
  final VoidCallback? onBack;

  /// 예: `TabBar`. 높이가 [preferredSize]에 더해진다.
  final PreferredSizeWidget? bottom;

  /// leading 버튼의 아이콘. 기본은 뒤로가기.
  ///
  /// 닫기 흐름(조과 등록처럼 뒤로가 아니라 취소인 화면)에서는
  /// `LucideIcons.x` 를 넘긴다. [showBack] 이 false 면 무시된다.
  final IconData leadingIcon;

  /// leading 버튼의 스크린리더 라벨. [leadingIcon] 을 바꾸면 같이 바꾼다.
  final String leadingSemanticLabel;

  /// false 면 leading 을 비활성으로 그린다 — 자리는 그대로 차지하므로
  /// 타이틀이 움직이지 않는다.
  ///
  /// 업로드·공유가 진행 중일 때 이탈을 막는 용도다. [showBack] `false` 와
  /// 달리 버튼이 사라지지 않아, 사용자는 "지금은 못 나간다"를 보게 된다.
  final bool leadingEnabled;

  static const double toolbarHeight = 52;

  /// 뒤로가기 버튼 영역: 좌 여백 + md(40) 버튼.
  static const double _leadingWidth = AppSpacing.md + 40;

  @override
  Size get preferredSize => Size.fromHeight(
        toolbarHeight + (bottom?.preferredSize.height ?? 0),
      );

  @override
  Widget build(BuildContext context) {
    // onBack 을 넘겼다는 것은 호출부가 "뒤로가 어디인지" 안다는 뜻이므로
    // 네비게이터 스택이 비어 있어도 버튼을 그린다. go() 로 진입해
    // canPop 이 false 인 화면(signup 등)이 돌아갈 길을 잃지 않게 한다.
    // showBack: false 는 여전히 절대적 차단이다.
    final showBackButton =
        showBack && (Navigator.of(context).canPop() || onBack != null);

    Widget? titleChild = titleWidget;
    if (titleChild == null && title != null) {
      // copyWith 로 파생한다 — 새 TextStyle 을 만들면 테마 fontFamily 를 잃는다.
      titleChild = Text(
        title!,
        style: AppTextStyles.h2.copyWith(color: AppColors.textPrimary),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      );
    }

    return AppBar(
      toolbarHeight: toolbarHeight,
      backgroundColor: AppColors.bg,
      foregroundColor: AppColors.textPrimary,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleSpacing: showBackButton ? 0 : AppSpacing.xl,
      automaticallyImplyLeading: false,
      leading: showBackButton
          ? Padding(
              padding: const EdgeInsets.only(left: AppSpacing.md),
              child: AppIconButton(
                key: const Key('app-app-bar-back'),
                icon: leadingIcon,
                semanticLabel: leadingSemanticLabel,
                color: AppColors.textPrimary,
                onTap: leadingEnabled
                    ? (onBack ?? () => Navigator.of(context).maybePop())
                    : null,
              ),
            )
          : null,
      leadingWidth: showBackButton ? _leadingWidth : 0,
      title: titleChild,
      actions: actions.isEmpty
          ? null
          : [
              ...actions,
              const SizedBox(width: AppSpacing.md),
            ],
      bottom: bottom,
    );
  }
}
