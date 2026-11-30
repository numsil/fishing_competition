import 'dart:ui' show PathMetric;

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
/// 빛은 **바 테두리 전체**를 돈다. 처음엔 안쪽 '조과 등록' pill 에만
/// 효과를 뒀는데, pill 안은 accent 한 색으로 꽉 차 있어 무엇을 올려도
/// 묻혔고 크기도 작아 눈에 띄지 않았다. 바 전체 둘레는 화면 폭만큼 길고
/// 어두운 배경과 맞닿아 있어 같은 밝기로도 훨씬 또렷하다.
class LiveLeagueBar extends StatefulWidget {
  const LiveLeagueBar({super.key, required this.league, required this.onTap});

  final League league;
  final VoidCallback onTap;

  /// 하단 네비 위에 얹히는 높이. 모든 화면의 콘텐츠 영역이 이만큼 줄므로
  /// 함부로 키우지 않는다. 52 는 안쪽 pill(32) + 상하 여백(10×2) 이다.
  static const double height = 52;

  /// 빛이 바 둘레를 한 바퀴 도는 시간.
  static const Duration period = Duration(milliseconds: 3000);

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
                // 빛은 글자 위를 지나가되 탭을 가로채면 안 된다.
                Positioned.fill(
                  child: IgnorePointer(
                    child: AnimatedBuilder(
                      animation: _c,
                      builder: (context, _) => CustomPaint(
                        painter: _RunningEdge(progress: _c.value),
                      ),
                    ),
                  ),
                ),
              ],
            ),
    );
  }
}

/// 바 둘레를 일정한 속도로 도는 빛 한 줄.
///
/// 각도로 도는 SweepGradient 를 쓰지 않는다. 바는 폭 390에 높이 52 로
/// 납작해서, 같은 각도라도 긴 변에서는 수백 px 을 건너뛰고 짧은 변에서는
/// 거의 제자리다 — 빛이 양끝에서 튕기듯 빨라진다. 둘레 길이를 직접 재서
/// 같은 속도로 보낸다.
class _RunningEdge extends CustomPainter {
  _RunningEdge({required this.progress});

  /// 0 → 1 이 한 바퀴.
  final double progress;

  /// 선 두께. 바 안쪽으로만 그린다 — 바깥으로 넘치면 아래 네비와 겹친다.
  static const double _stroke = 2.5;

  /// 꼬리 길이(px)와 꼬리를 나눠 그리는 토막 수. 토막마다 투명도를 낮춰
  /// 혜성처럼 사그라들게 한다.
  static const double _tail = 190;

  /// 토막이 적으면 꼬리가 점선처럼 끊겨 보인다. 토막 사이를 둥근 캡으로
  /// 메우지 않고 수를 늘려 잇는다 — 캡으로 메우면 토막마다 혹이 생긴다.
  static const int _steps = 30;

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..addRect((Offset.zero & size).deflate(_stroke / 2));
    final metric = path.computeMetrics().first;
    final total = metric.length;
    final head = progress * total;

    for (var i = 0; i < _steps; i++) {
      final from = head - _tail * (i + 1) / _steps;
      final to = head - _tail * i / _steps;
      // 머리는 흰색에 가깝고 꼬리로 갈수록 빠르게 사그라든다.
      final k = 1 - i / _steps;
      final alpha = k * k * 0.95;
      final seg = _segment(metric, total, from, to);

      // 번짐을 먼저 깔아 두께감을 준다. 선 하나만 그으면 가늘어 보인다.
      canvas.drawPath(
        seg,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = _stroke * 2.2
          ..color = AppColors.live.withValues(alpha: alpha * 0.5)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4),
      );
      canvas.drawPath(
        seg,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = _stroke
          // 머리만 둥글게. 꼬리 토막까지 둥글면 이음매마다 혹이 생긴다.
          ..strokeCap = i == 0 ? StrokeCap.round : StrokeCap.butt
          ..color = AppColors.textPrimary.withValues(alpha: alpha),
      );
    }
  }

  /// 둘레 위의 [from]~[to] 구간. 0 을 넘어가면 끝에서 이어 붙인다.
  Path _segment(PathMetric m, double total, double from, double to) {
    if (from >= 0) return m.extractPath(from, to);
    final wrapped = Path()..addPath(m.extractPath(total + from, total), Offset.zero);
    if (to > 0) wrapped.addPath(m.extractPath(0, to), Offset.zero);
    return wrapped;
  }

  @override
  bool shouldRepaint(_RunningEdge old) => old.progress != progress;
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
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1500),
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
