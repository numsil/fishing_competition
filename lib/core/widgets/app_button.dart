import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_icon_size.dart';
import '../theme/app_radius.dart';
import '../theme/app_spacing.dart';
import '../theme/app_text_styles.dart';
import 'app_tappable.dart';

/// 버튼 변형.
enum AppButtonVariant {
  /// 주 액션. accent 채움. **화면당 1개**로 제한한다.
  primary,

  /// 보조 액션. surface2 면. 테두리 없음.
  secondary,

  /// 3차 액션. 배경 없음, 중성 텍스트. (취소 등)
  quiet,

  /// 파괴적 액션. 중성 면(surface2) + 빨간 텍스트 — 빨강은 글자 1겹.
  ///
  /// 면을 까는 이유: 배경이 없으면 검은 바탕에서 글자만 떠 있어 버튼으로
  /// 읽히지 않는다. 꽉 찬 주 액션 옆에 두면 더 심하다.
  danger,

  /// 면 채움 빨강. **최종 확인 다이얼로그 전용.**
  dangerSolid,

  @Deprecated('AppButtonVariant.quiet 를 쓸 것. Phase 6에서 제거된다.')
  ghost,

  @Deprecated('AppButtonVariant.secondary 를 쓸 것. Phase 6에서 제거된다.')
  outline,

  @Deprecated('AppButtonVariant.danger 를 쓸 것. 빨간 채움은 폐기했다. Phase 6에서 제거된다.')
  destructive,
}

/// 버튼 높이. lg 48 / md 40 / sm 32.
enum AppButtonSize { sm, md, lg }

/// 폐기 예정. variant 로 색을 표현한다.
@Deprecated('variant 로 표현할 것. Phase 6에서 제거된다.')
enum AppButtonTone { accent, error, neutral }

/// 디자인 시스템 표준 버튼.
///
/// [AppTappable]을 경유하므로 눌림·비활성 반응이 앱 전체와 같다.
///
/// **규칙**
/// - 전체폭([fullWidth])은 화면의 주 액션 1개만. 기본값은 `false`다.
/// - 보조 액션은 `md`(40) 인라인, 3차는 `quiet`.
/// - 파괴적 액션은 [AppButtonVariant.danger] — 빨간 채움을 쓰지 않는다.
/// - [icon]은 라벨이 전하지 못하는 의미를 더할 때만 쓴다. 라벨을 되풀이하는
///   장식 아이콘은 넣지 않는다.
class AppButton extends StatelessWidget {
  const AppButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.variant = AppButtonVariant.primary,
    this.size = AppButtonSize.lg,
    this.icon,
    this.leading,
    this.loading = false,
    this.fullWidth = false,
    // ignore: deprecated_member_use_from_same_package
    @Deprecated('variant 로 표현할 것. 받기만 하고 무시한다. Phase 6에서 제거된다.')
    this.tone = AppButtonTone.accent,
    @Deprecated('무시된다. 비활성은 AppTappable 의 페이드가 처리한다. Phase 6에서 제거된다.')
    this.disabledColor,
    @Deprecated('무시된다. 비활성은 AppTappable 의 페이드가 처리한다. Phase 6에서 제거된다.')
    this.disabledLabelColor,
    @Deprecated('무시된다. 버튼은 그림자를 쓰지 않는다. Phase 6에서 제거된다.')
    this.elevation = 0,
  });

  final String label;
  final VoidCallback? onPressed;
  final AppButtonVariant variant;
  final AppButtonSize size;

  /// 라벨이 전하지 못하는 의미를 더할 때만 쓴다 (복사, 외부 링크, 공유 등).
  /// 라벨을 되풀이하는 장식 아이콘은 넣지 않는다. 라벨 없는 아이콘 전용
  /// 버튼은 이 위젯이 아니라 이후 Task 에서 추가될 별도 위젯의 몫이다.
  final IconData? icon;

  /// [icon] 대신 라벨 앞에 둘 위젯. 색이 정해진 로고(예: 구글 G)처럼
  /// 아이콘 글리프로 표현할 수 없는 것에만 쓴다. [icon] 과 같이 주면 이쪽이 이긴다.
  final Widget? leading;

  /// true면 라벨 대신 스피너를 보이고 탭을 막는다.
  /// [onPressed]가 null인 경우보다 우선한다.
  final bool loading;

  /// 기본값 `false`. 화면의 주 액션에만 `true`를 준다.
  final bool fullWidth;

  /// 받기만 하고 무시한다 (기존 호출부 컴파일 유지용).
  // ignore: deprecated_member_use_from_same_package
  final AppButtonTone tone;

  /// 받기만 하고 무시한다 (기존 호출부 컴파일 유지용).
  final Color? disabledColor;

  /// 받기만 하고 무시한다 (기존 호출부 컴파일 유지용).
  final Color? disabledLabelColor;

  /// 받기만 하고 무시한다 (기존 호출부 컴파일 유지용).
  final double elevation;

  static double heightOf(AppButtonSize size) => switch (size) {
        AppButtonSize.lg => 48,
        AppButtonSize.md => 40,
        AppButtonSize.sm => 32,
      };

  static TextStyle _textStyleOf(AppButtonSize size) => switch (size) {
        AppButtonSize.lg ||
        AppButtonSize.md =>
          AppTextStyles.body.copyWith(fontWeight: FontWeight.w700),
        AppButtonSize.sm =>
          AppTextStyles.bodySm.copyWith(fontWeight: FontWeight.w700),
      };

  static double _iconSizeOf(AppButtonSize size) =>
      size == AppButtonSize.sm ? AppIconSize.sm : AppIconSize.md;

  static double _padXOf(AppButtonSize size) => switch (size) {
        AppButtonSize.lg => AppSpacing.xxl,
        AppButtonSize.md => AppSpacing.xl,
        AppButtonSize.sm => AppSpacing.lg,
      };

  _Colors _colors() {
    switch (variant) {
      case AppButtonVariant.primary:
        return const _Colors(bg: AppColors.accent, fg: AppColors.onAccent);
      case AppButtonVariant.secondary:
      // ignore: deprecated_member_use_from_same_package
      case AppButtonVariant.outline:
        return const _Colors(bg: AppColors.surface2, fg: AppColors.textPrimary);
      case AppButtonVariant.quiet:
      // ignore: deprecated_member_use_from_same_package
      case AppButtonVariant.ghost:
        return const _Colors(bg: Colors.transparent, fg: AppColors.textSecondary);
      case AppButtonVariant.danger:
      // ignore: deprecated_member_use_from_same_package
      case AppButtonVariant.destructive:
        // 면을 깐다. 배경이 없으면 검은 바탕에서는 글자만 떠 있어 버튼으로
        // 읽히지 않는다 — 인증 심사의 '거부' 가 꽉 찬 '승인' 옆에 글자만
        // 있어 눌리는 것인지 알 수 없었다. 빨강은 여전히 글자 한 겹뿐이고,
        // 면은 보조 버튼과 같은 중성 surface2 다.
        return const _Colors(bg: AppColors.surface2, fg: AppColors.danger);
      case AppButtonVariant.dangerSolid:
        return const _Colors(bg: AppColors.dangerSolid, fg: AppColors.onDanger);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = _colors();
    final h = heightOf(size);
    final br = size == AppButtonSize.sm ? AppRadius.brSm : AppRadius.brMd;
    final style = _textStyleOf(size).copyWith(color: c.fg);
    final iconSize = _iconSizeOf(size);

    final Widget content = loading
        ? Row(
            // 라벨과 같은 정렬 규칙을 쓴다. 그러지 않으면 fullWidth에서
            // 스피너가 왼쪽에 붙는다.
            mainAxisSize: fullWidth ? MainAxisSize.max : MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              SizedBox(
                width: iconSize,
                height: iconSize,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  valueColor: AlwaysStoppedAnimation(c.fg),
                ),
              ),
            ],
          )
        : Row(
            // fullWidth가 아니면 내용 폭에 맞춘다. max로 두면 부모 폭을
            // 다 먹어 fullWidth: false가 무의미해진다.
            mainAxisSize: fullWidth ? MainAxisSize.max : MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              if (leading != null) ...[
                SizedBox(width: iconSize, height: iconSize, child: leading),
                const SizedBox(width: AppSpacing.sm),
              ] else if (icon != null) ...[
                Icon(icon, size: iconSize, color: c.fg),
                const SizedBox(width: AppSpacing.sm),
              ],
              Flexible(
                child: Text(
                  label,
                  style: style,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                ),
              ),
            ],
          );

    // 글자 크기 확대 시 48px 고정이면 라벨이 잘린다. 최소 높이로 두고
    // 내용이 더 크면 늘어나게 한다 (Review Focus 2).
    //
    // `Center`로 감싸지 않는다 — `Center`는 가용 폭을 모두 차지해
    // `fullWidth: false`를 무력화한다. 세로 정렬은 `ConstrainedBox`의
    // minHeight + Row의 `CrossAxisAlignment.center`가 처리한다.
    Widget body = ConstrainedBox(
      constraints: BoxConstraints(minHeight: h),
      child: Padding(
        padding: EdgeInsets.symmetric(
          horizontal: _padXOf(size),
          // sm 만 세로 패딩이 작다. bodySm 줄 높이(~19) + 16 = 35 가 되어
          // 높이 토큰 32 를 넘기 때문이다. md 는 body 줄 높이(~21.75) + 16
          // = 37.75 로 토큰 40 까지 여유가 ~2px 뿐이다. 타입 스케일이나
          // 이 패딩이 커지면 minHeight 토큰이 무력해지고 버튼이 토큰보다
          // 커진다 — 높이 테스트가 잡아낸다.
          vertical: size == AppButtonSize.sm ? AppSpacing.xs : AppSpacing.md,
        ),
        child: content,
      ),
    );

    body = DecoratedBox(
      decoration: BoxDecoration(color: c.bg, borderRadius: br),
      child: body,
    );

    final tappable = AppTappable(
      onTap: onPressed,
      enabled: !loading,
      radius: br,
      minHitSize: 0,
      // 로딩은 "비활성"이 아니라 "작업 중"이다. AppTappable 의 기본 비활성
      // 페이드(0.45)를 그대로 받으면 로딩 버튼이 꺼진 것처럼 보인다.
      // 탭은 막되 불투명도는 유지한다.
      disabledOpacity: loading ? 1.0 : 0.45,
      child: body,
    );

    // AppTappable 은 Semantics 를 갖지 않는다. 버튼 역할과 활성 상태는 여기서
    // 노출한다 (AppIconButton 과 같은 계약). 로딩 중에는 탭이 막히므로 비활성.
    final Widget semantic = Semantics(
      button: true,
      enabled: onPressed != null && !loading,
      child: tappable,
    );

    return fullWidth
        ? SizedBox(width: double.infinity, child: semantic)
        : semantic;
  }
}

class _Colors {
  const _Colors({required this.bg, required this.fg});
  final Color bg;
  final Color fg;
}
