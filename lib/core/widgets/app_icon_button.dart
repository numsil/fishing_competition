import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_icon_size.dart';
import '../theme/app_radius.dart';
import 'app_tappable.dart';

/// 아이콘 버튼 크기. md 40 / sm 32.
enum AppIconButtonSize { sm, md }

/// 아이콘 전용 버튼.
///
/// Material `IconButton`을 대체한다. 라벨이 있는 버튼은 `AppButton`을
/// 쓴다 — 글자가 의미를 전하면 `AppButton`, 아이콘만으로 충분하면 이 위젯.
///
/// - 아이콘은 `LucideIcons.*`만 쓴다 (spec 4.4).
/// - [semanticLabel]은 필수다. 글자가 없는 버튼은 스크린리더에 이름이 없다.
/// - `md`(40)는 단독 배치 기본값. `sm`(32)은 터치 영역이 권장 44px 보다
///   작으므로 리스트 로우 안쪽처럼 주변에 여백이 있는 곳에만 쓴다.
///   밀집 배치에서 44px 로 확장하면 레이아웃이 깨지기 때문에
///   `AppTappable` 의 최소 히트영역 확장은 끈다(`minHitSize: 0`).
/// - [badge]는 안읽음 표시(피드·DM·알림·랭킹)용 점이다.
class AppIconButton extends StatelessWidget {
  const AppIconButton({
    super.key,
    required this.icon,
    required this.onTap,
    required this.semanticLabel,
    this.size = AppIconButtonSize.md,
    this.color,
    this.filled = false,
    this.badge = false,
  });

  final IconData icon;

  /// null이면 비활성(흐리게 표시, 탭 무시).
  final VoidCallback? onTap;

  /// 스크린리더가 읽을 이름. 아이콘만 있는 버튼은 필수다.
  final String semanticLabel;

  final AppIconButtonSize size;

  /// 기본 [AppColors.textSecondary].
  final Color? color;

  /// true면 surface2 배경을 넣는다.
  final bool filled;

  /// 우상단 안읽음 점.
  final bool badge;

  static double boxOf(AppIconButtonSize size) =>
      size == AppIconButtonSize.md ? 40 : 32;

  static double _iconOf(AppIconButtonSize size) =>
      size == AppIconButtonSize.md ? AppIconSize.md : AppIconSize.sm;

  static const double _badgeSize = 6;

  @override
  Widget build(BuildContext context) {
    final box = boxOf(size);
    final br = size == AppIconButtonSize.md ? AppRadius.brMd : AppRadius.brSm;

    Widget content = Center(
      child: Icon(
        icon,
        size: _iconOf(size),
        color: color ?? AppColors.textSecondary,
      ),
    );

    if (badge) {
      content = Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned.fill(child: content),
          Positioned(
            right: box * 0.2,
            top: box * 0.2,
            child: const SizedBox(
              key: Key('app-icon-button-badge'),
              width: _badgeSize,
              height: _badgeSize,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: AppColors.live,
                  borderRadius: AppRadius.brPill,
                ),
              ),
            ),
          ),
        ],
      );
    }

    return Semantics(
      label: semanticLabel,
      button: true,
      enabled: onTap != null,
      // 타이트 제약(AppBar actions 등) 안에서도 버튼 면이 늘어나지 않게
      // 자식을 느슨하게 풀어 가운데에 둔다. 제약이 느슨하면 box 크기 그대로다.
      child: Align(
        widthFactor: 1,
        heightFactor: 1,
        child: AppTappable(
          onTap: onTap,
          radius: br,
          minHitSize: 0,
          child: SizedBox(
            width: box,
            height: box,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: filled ? AppColors.surface2 : Colors.transparent,
                borderRadius: br,
              ),
              child: content,
            ),
          ),
        ),
      ),
    );
  }
}
