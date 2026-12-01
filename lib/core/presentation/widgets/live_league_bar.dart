import 'dart:math';

import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../../features/league/data/league_model.dart';
import '../../router/app_router.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_icon_size.dart';
import '../../theme/app_radius.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_text_styles.dart';
import '../../widgets/app_tappable.dart';

/// 지금 바를 띄울 리그. 진행중이고 종료 시각 전인 것 중 종료가 가장 이른 것.
///
/// 종료 시각을 같이 보는 이유: 대회 종료는 실시간 신호가 없고, 호스트가
/// '대회 종료'를 늦게 누르면 status 가 in_progress 로 남는다.
League? pickLiveLeague(List<League> leagues, DateTime now) {
  League? best;
  for (final l in leagues) {
    if (l.status != 'in_progress' || !now.isBefore(l.endTime)) continue;
    if (best == null || l.endTime.isBefore(best.endTime)) best = l;
  }
  return best;
}

/// 이미 그 리그 상세(셸 안 경로)를 보고 있으면 바를 숨긴다.
bool hideLiveBarOn(String path, String leagueId) =>
    path.startsWith('${AppRoutes.league}/detail/$leagueId');

/// 하단바 바로 위에 붙는 진행중 리그 바. MainScreen 전용.
///
/// 바 **배경 전체**가 숨 쉬듯 깜빡인다.
///
/// 둘레를 도는 빛도 써 봤지만 정신 사나웠다. 이 바는 모든 화면 하단에
/// 쉬지 않고 떠 있어서, 눈이 따라가게 만드는 움직임(도는 것, 지나가는 것)은
/// 글을 읽는 내내 시야 구석을 끈다. 밝기만 오르내리면 '저기 뭔가 켜져
/// 있다' 는 신호는 남으면서 눈이 따라갈 것이 없다.
///
/// 왼쪽 LIVE 점과 **같은 주기**로 함께 밝아졌다 어두워진다. 주기가 다르면
/// 둘이 어긋나며 맥놀이가 생겨 오히려 산만하다.
class LiveLeagueBar extends StatefulWidget {
  const LiveLeagueBar({super.key, required this.league, required this.onTap});

  final League league;
  final VoidCallback onTap;

  /// 하단 네비 위에 얹히는 높이. 모든 화면의 콘텐츠 영역이 이만큼 줄므로
  /// 함부로 키우지 않는다. 52 는 안쪽 pill(32) + 상하 여백(10×2) 이다.
  static const double height = 52;

  /// 한 번 밝아졌다 어두워지는 데 걸리는 시간. LIVE 점도 같은 값을 쓴다.
  static const Duration period = Duration(milliseconds: 1600);

  @override
  State<LiveLeagueBar> createState() => _LiveLeagueBarState();
}

class _LiveLeagueBarState extends State<LiveLeagueBar>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: LiveLeagueBar.period,
  );

  @override
  void initState() {
    super.initState();
    _c.repeat();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bar = Container(
      height: LiveLeagueBar.height,
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xl),
      // 테두리 대신 면 색으로 구분 (디자인 시스템 규칙).
      color: Color.alphaBlend(
        AppColors.live.withValues(alpha: 0.16),
        AppColors.surface1,
      ),
      child: Row(
        children: [
          const _LiveDot(),
          const SizedBox(width: AppSpacing.sm),
          Text('LIVE',
              style: AppTextStyles.label.copyWith(color: AppColors.live)),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Text(
              widget.league.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style:
                  AppTextStyles.bodySm.copyWith(color: AppColors.textPrimary),
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          // 액션은 버튼처럼 보여야 눌린다. 10px label 을 본문색으로 두면
          // 옆 리그 제목과 구분이 안 가 글자로 읽히고 아무도 누르지 않는다.
          // 탭 영역은 이 pill 이 아니라 바 전체다 — 조준하지 않아도 눌린다.
          const _CatchPill(),
        ],
      ),
    );

    // 손떨림·어지럼 때문에 애니메이션을 끈 사용자는 존중한다.
    final reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;

    return AppTappable(
      onTap: widget.onTap,
      minHitSize: 0,
      child: reduceMotion
          ? bar
          : Stack(
              children: [
                bar,
                // 덧칠은 글자 위에 얹히되 탭을 가로채면 안 된다.
                Positioned.fill(
                  child: IgnorePointer(
                    child: AnimatedBuilder(
                      animation: _c,
                      builder: (context, _) {
                        // 0 → 1 → 0. 사인이라 켜지고 꺼지는 순간이
                        // 뾰족하지 않다 — 네온사인처럼 깜빡이면 거슬린다.
                        final breath = (1 - cos(_c.value * 2 * pi)) / 2;
                        return ColoredBox(
                          color: AppColors.live
                              .withValues(alpha: 0.14 * breath),
                        );
                      },
                    ),
                  ),
                ),
              ],
            ),
    );
  }
}

/// 숨 쉬듯 깜빡이는 LIVE 점.
///
/// 이 바는 모든 화면 하단에 계속 떠 있다. 그래서 움직이는 것은 지름 8 짜리
/// 점 하나로만 제한한다 — 버튼이나 글자가 움직이면 글을 읽는 내내 시야
/// 구석에서 거슬린다.
///
/// 점 자체는 고정이고, 뒤에서 할로가 번져 나가며 사라진다. 점을 직접
/// 키우면 옆 'LIVE' 글자와의 간격이 들썩여 줄이 흔들려 보인다.
class _LiveDot extends StatefulWidget {
  const _LiveDot();

  static const double _size = 8;
  static const double _haloMax = 2.6; // 할로가 번지는 최대 배율

  @override
  State<_LiveDot> createState() => _LiveDotState();
}

class _LiveDotState extends State<_LiveDot>
    with SingleTickerProviderStateMixin {
  // 바 배경과 같은 주기로 숨 쉰다 — 어긋나면 맥놀이가 생겨 산만하다.
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: LiveLeagueBar.period,
  );

  @override
  void initState() {
    super.initState();
    _c.repeat();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // 손떨림·어지럼 때문에 애니메이션을 끈 사용자는 존중한다. 이때는
    // 움직이지 않는 점만 남는다 (뜻은 'LIVE' 글자가 이미 전한다).
    final reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;

    const dot = SizedBox(
      width: _LiveDot._size,
      height: _LiveDot._size,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: AppColors.live,
          shape: BoxShape.circle,
        ),
      ),
    );
    if (reduceMotion) return dot;

    return SizedBox(
      // 할로가 번져도 줄 높이가 변하지 않도록 자리를 미리 잡아둔다.
      width: _LiveDot._size * _LiveDot._haloMax,
      height: _LiveDot._size * _LiveDot._haloMax,
      child: AnimatedBuilder(
        animation: _c,
        builder: (context, _) {
          final t = Curves.easeOut.transform(_c.value);
          return Stack(
            alignment: Alignment.center,
            children: [
              Transform.scale(
                scale: 1 + (_LiveDot._haloMax - 1) * t,
                child: Opacity(
                  opacity: (1 - t) * 0.45,
                  child: dot,
                ),
              ),
              dot,
            ],
          );
        },
      ),
    );
  }
}

/// '조과 등록' pill. 움직이지 않는다.
///
/// 움직임은 바 테두리가 맡는다. pill 까지 함께 움직이면 좁은 바 안에서
/// 두 가지가 각자 깜빡여 어디를 봐야 할지 알 수 없다.
class _CatchPill extends StatelessWidget {
  const _CatchPill();

  static const double _height = 32;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: _height,
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
      decoration: BoxDecoration(
        color: AppColors.accent,
        borderRadius: BorderRadius.circular(AppRadius.pill),
      ),
      child: Row(
        children: [
          Text(
            '조과 등록',
            style: AppTextStyles.bodySm.copyWith(
              fontWeight: FontWeight.w700,
              color: AppColors.onAccent,
            ),
          ),
          const SizedBox(width: AppSpacing.xxs),
          const Icon(LucideIcons.chevronRight,
              size: AppIconSize.sm, color: AppColors.onAccent),
        ],
      ),
    );
  }
}
