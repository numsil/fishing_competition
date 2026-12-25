import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../theme/app_colors.dart';
import '../../theme/app_icon_size.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_text_styles.dart';
import '../../utils/winter_season.dart';
import '../../widgets/app_tappable.dart';
import 'winter_snowfall.dart';

/// 앱 전역 바텀 네비게이션.
///
/// `main_screen.dart` 가 248줄 중 150줄을 이 UI 에 쓰고 있어서 분리했다.
/// 라우팅은 하지 않는다 — 인덱스를 콜백으로 올려보내기만 한다.
///
/// ## 인덱스 규약
///
/// `0` 홈 · `1` 리그 · **`2` 는 중앙 버튼 자리라 탭이 없다** · `3` 랭킹 · `4` 프로필.
/// 중앙 버튼은 [onCenterTap] 으로 따로 나간다.
class AppBottomNav extends StatelessWidget {
  const AppBottomNav({
    super.key,
    required this.activeIndex,
    required this.onTabTap,
    required this.onCenterTap,
    this.onCenterLongPress,
  });

  /// 현재 활성 탭. 2가 들어오면 어떤 탭도 활성이 아니다.
  final int activeIndex;

  /// 0 / 1 / 3 / 4 중 하나가 온다.
  final void Function(int index) onTabTap;

  /// 중앙 원형 버튼.
  final VoidCallback onCenterTap;

  /// 중앙 버튼 길게 누르기 = 바로 촬영 (스펙 §5-5). 없으면 탭만 된다.
  final VoidCallback? onCenterLongPress;

  /// 네비바 자체 높이 (세이프에어리어 제외).
  static const double navBarHeight = 60;

  /// 중앙 원형 버튼의 지름.
  static const double fabSize = 68;

  /// 중앙 버튼이 세이프에어리어 위로 떠 있는 거리.
  static const double fabOffsetFromBottom = 8;

  /// 본문이 비워야 하는 하단 높이. `main_screen` 이 쓴다.
  static double reservedHeight(BuildContext context) =>
      navBarHeight + MediaQuery.of(context).padding.bottom;

  @override
  Widget build(BuildContext context) {
    final bottomPad = MediaQuery.of(context).padding.bottom;
    final totalNavH = navBarHeight + bottomPad;

    return SizedBox(
      height: totalNavH + fabSize,
      child: Stack(
        clipBehavior: Clip.none,
        alignment: Alignment.bottomCenter,
        children: [
          Positioned(
            bottom: 0,
            left: 0,
            right: 0,
            child: Container(
              key: const Key('bottom-nav-bar-surface'),
              height: totalNavH,
              // 테두리 대신 면 단계로 bg 와 구분한다 — Border(top:) 를 쓰지 않는다.
              decoration: const BoxDecoration(color: AppColors.surface1),
              child: Padding(
                padding: EdgeInsets.only(bottom: bottomPad),
                child: SizedBox(
                  height: navBarHeight,
                  child: Row(
                    children: [
                      _NavTab(
                        index: 0,
                        icon: LucideIcons.home,
                        label: '홈',
                        active: activeIndex == 0,
                        onTap: onTabTap,
                      ),
                      _NavTab(
                        index: 1,
                        icon: LucideIcons.compass,
                        label: '리그',
                        active: activeIndex == 1,
                        onTap: onTabTap,
                      ),
                      // 중앙 버튼 자리. 탭이 아니므로 키를 주지 않는다.
                      const Expanded(child: SizedBox()),
                      _NavTab(
                        index: 3,
                        icon: LucideIcons.barChart2,
                        label: '랭킹',
                        active: activeIndex == 3,
                        onTap: onTabTap,
                      ),
                      _NavTab(
                        index: 4,
                        icon: LucideIcons.user,
                        label: '프로필',
                        active: activeIndex == 4,
                        onTap: onTabTap,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          Positioned(
            bottom: bottomPad + fabOffsetFromBottom,
            child: AppTappable(
              key: const Key('bottom-nav-center'),
              onTap: onCenterTap,
              onLongPress: onCenterLongPress,
              radius: BorderRadius.circular(fabSize / 2),
              child: SizedBox(
                width: fabSize,
                height: fabSize,
                // glow 없음 — spec §3 에서 네온 그림자를 제거했다.
                // 12~2월에는 눈 모자를 쓴 그림 위로 눈이 내린다(겨울 장식).
                child: ClipOval(
                  child: WinterSeason.isOn()
                      ? Stack(
                          fit: StackFit.expand,
                          children: [
                            Image.asset(
                              'assets/images/nak_icon_winter.png',
                              width: fabSize,
                              height: fabSize,
                              fit: BoxFit.cover,
                            ),
                            const WinterSnowfall.button(),
                          ],
                        )
                      : Image.asset(
                          'assets/images/nak_icon.png',
                          width: fabSize,
                          height: fabSize,
                          fit: BoxFit.cover,
                        ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _NavTab extends StatelessWidget {
  const _NavTab({
    required this.index,
    required this.icon,
    required this.label,
    required this.active,
    required this.onTap,
  });

  final int index;
  final IconData icon;
  final String label;
  final bool active;
  final void Function(int) onTap;

  @override
  Widget build(BuildContext context) {
    final color = active ? AppColors.accent : AppColors.textSecondary;

    return Expanded(
      child: AppTappable(
        key: Key('bottom-nav-tab-$index'),
        onTap: () => onTap(index),
        // 탭 전체가 눌려야 한다. 아이콘 여백이 탭을 먹지 않으면
        // "가끔 안 눌리는" 네비가 된다.
        minHitSize: 48,
        child: SizedBox.expand(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, color: color, size: AppIconSize.lg),
              const SizedBox(height: AppSpacing.xs),
              Text(
                label,
                // 굵기는 활성 상태의 두 번째 신호다. 색만으로 표시하면
                // 색각이상 사용자에게 활성 탭이 보이지 않는다 (WCAG 1.4.1).
                // lucide 는 아웃라인 전용이라 채운 아이콘 변형이 없으므로
                // 굵기가 색 외의 유일한 선택지다.
                style: AppTextStyles.label.copyWith(
                  color: color,
                  fontWeight: active ? FontWeight.w700 : FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
