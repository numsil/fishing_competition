import 'dart:math';
import 'dart:ui' show PathMetric;
import 'package:flutter/material.dart';
import 'score_card.dart';
import 'user_avatar.dart';

/// 티어 테두리 색띠.
///
/// 규칙 두 가지만 지킨다. 어기면 "도는 게 끊긴다".
///
/// 1. **검정에 가까운 색을 넣지 않는다.** 예전 팔레트는 양 끝이 `#1A0028`
///    같은 거의 검정이었다. 어두운 배경 위에서 그 띠가 지나가는 동안
///    테두리가 사라져, 고리가 한 바퀴마다 멈추는 것처럼 보였다.
/// 2. **밝은 지점을 두 개 두고, 첫 색과 끝 색을 같게 한다.** 밝은 곳이
///    하나면 반 바퀴는 어두운 쪽만 보여 회전이 띄엄띄엄 읽힌다. 두 개면
///    금속 고리가 도는 것처럼 계속 반짝인다. 양 끝이 같아야 이어붙인
///    자리(seam)에 금이 보이지 않는다.
///
/// 배열 모양: 바탕 → 중간 → 밝음 → 중간 → 바탕 → 중간 → 밝음 → 중간 → 바탕

// ── 그랜드마스터: 심홍 + 골드 ────────────────────────────
const _gmColors = [
  Color(0xFFC62828), Color(0xFFFF6D00), Color(0xFFFFD54F),
  Color(0xFFFF6D00), Color(0xFFC62828), Color(0xFFFF6D00),
  Color(0xFFFFD54F), Color(0xFFFF6D00), Color(0xFFC62828),
];
const _gmGlow = Color(0xFFDD0000);
const _gmGem  = Color(0xFFFFCC00);

// ── 레전드: 순금 + 백금 ──────────────────────────────────
const _legendColors = [
  Color(0xFFD4A017), Color(0xFFFFCC00), Color(0xFFFFFFFF),
  Color(0xFFFFCC00), Color(0xFFD4A017), Color(0xFFFFCC00),
  Color(0xFFFFFFFF), Color(0xFFFFCC00), Color(0xFFD4A017),
];
const _legendGlow = Color(0xFFFFCC00);
const _legendGem  = Color(0xFFFFFFFF);

// ── 마스터: 보라 + 글로우 ─────────────────────────────────
const _masterColors = [
  Color(0xFF7B1FA2), Color(0xFFAB47BC), Color(0xFFF3E5F5),
  Color(0xFFAB47BC), Color(0xFF7B1FA2), Color(0xFFAB47BC),
  Color(0xFFF3E5F5), Color(0xFFAB47BC), Color(0xFF7B1FA2),
];
const _masterGlow = Color(0xFF9C27B0);
const _masterGem  = Color(0xFFCE93D8);

class TierAvatar extends StatefulWidget {
  const TierAvatar({
    super.key,
    required this.username,
    required this.score,
    this.avatarUrl,
    required this.radius,
    required this.isDark,
    this.borderWidth = 3.0,
  });

  final String username;
  final int score;
  final String? avatarUrl;
  final double radius;
  final bool isDark;
  final double borderWidth;

  @override
  State<TierAvatar> createState() => _TierAvatarState();
}

class _TierAvatarState extends State<TierAvatar>
    with SingleTickerProviderStateMixin {
  AnimationController? _ctrl;

  /// 한 바퀴 도는 시간. 높은 티어가 더 빠르다.
  ///
  /// 색띠에 밝은 지점이 두 개라 한 바퀴에 두 번 반짝인다. 그래서 예전
  /// 2·3·4초를 그대로 두면 체감 속도가 두 배가 되어 어지럽다 — 한 칸씩
  /// 늘려 반짝임 간격을 1.5·2·2.5초로 맞췄다.
  Duration _duration() => Duration(
    seconds: widget.score >= 20000 ? 3 : widget.score >= 10000 ? 4 : 5,
  );

  @override
  void initState() {
    super.initState();
    if (widget.score >= 5000) {
      _ctrl = AnimationController(vsync: this, duration: _duration())
        ..repeat();
    }
  }

  @override
  void didUpdateWidget(TierAvatar old) {
    super.didUpdateWidget(old);
    if (widget.score >= 5000 && _ctrl == null) {
      _ctrl = AnimationController(vsync: this, duration: _duration())
        ..repeat();
    }
  }

  @override
  void dispose() {
    _ctrl?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tier = scoreTier(widget.score);
    final inner = UserAvatar(
      username: widget.username,
      avatarUrl: widget.avatarUrl,
      radius: widget.radius - widget.borderWidth - 1,
      isDark: widget.isDark,
    );

    if (widget.score >= 20000) {
      return _FancyFrame(
        ctrl: _ctrl!,
        radius: widget.radius,
        bw: widget.borderWidth,
        colors: _legendColors,
        glow: _legendGlow,
        gem: _legendGem,
        gemCount: 8,
        child: inner,
      );
    }

    if (widget.score >= 10000) {
      return _FancyFrame(
        ctrl: _ctrl!,
        radius: widget.radius,
        bw: widget.borderWidth,
        colors: _gmColors,
        glow: _gmGlow,
        gem: _gmGem,
        gemCount: 4,
        child: inner,
      );
    }

    if (widget.score >= 5000) {
      return _FancyFrame(
        ctrl: _ctrl!,
        radius: widget.radius,
        bw: widget.borderWidth,
        colors: _masterColors,
        glow: _masterGlow,
        gem: _masterGem,
        gemCount: 2,
        child: inner,
      );
    }

    return UserAvatar(
      username: widget.username,
      avatarUrl: widget.avatarUrl,
      radius: widget.radius - widget.borderWidth,
      isDark: widget.isDark,
      borderColor: tier.color,
      borderWidth: widget.borderWidth,
    );
  }
}

// ── 화려한 프레임 (Master / GM / Legend) ─────────────────
class _FancyFrame extends AnimatedWidget {
  const _FancyFrame({
    required AnimationController ctrl,
    required this.radius,
    required this.bw,
    required this.colors,
    required this.glow,
    required this.gem,
    required this.gemCount,
    required this.child,
  }) : super(listenable: ctrl);

  final double radius, bw;
  final List<Color> colors;
  final Color glow, gem;
  final int gemCount;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final t = (listenable as Animation<double>).value;
    final size = radius * 2;
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _FancyPainter(
          colors: colors,
          bw: bw,
          glow: glow,
          gem: gem,
          gemCount: gemCount,
          progress: t,
        ),
        child: Center(child: child),
      ),
    );
  }
}

// ── Fancy Painter ─────────────────────────────────────────
/// 티어 고리.
///
/// 네 겹이 같은 방향으로 함께 돈다 — 색띠, 그 위를 달리는 흰 불꽃, 테두리를
/// 따라 도는 보석, 숨 쉬는 글로우.
///
/// 예전에는 보석이 고정이었다. 색띠만 돌고 보석은 제자리에 박혀 있어
/// 고리가 보석 자리에서 토막 난 것처럼 보였다 — 도는 부분이 '짤려' 보인
/// 원인이다. 지금은 보석도 테두리 위를 함께 돈다. 원 위에 좌표로 찍지 않고
/// 테두리 선 자체를 따라가므로 모서리에서도 선을 벗어나지 않는다.
class _FancyPainter extends CustomPainter {
  const _FancyPainter({
    required this.colors,
    required this.bw,
    required this.glow,
    required this.gem,
    required this.gemCount,
    required this.progress,
  });

  final List<Color> colors;
  final double bw, progress;
  final Color glow, gem;
  final int gemCount;

  RRect _rrect(Size size) {
    final cr = (size.width / 2 - bw) * 0.32 + bw * 0.4;
    return RRect.fromRectAndRadius(
      (Offset.zero & size).deflate(bw / 2),
      Radius.circular(cr),
    );
  }

  @override
  void paint(Canvas canvas, Size size) {
    final rr = _rrect(size);
    final rect = Offset.zero & size;

    // 1. 외부 글로우 — 한 바퀴에 두 번 숨 쉰다. 색띠의 밝은 지점이 둘이라
    //    그 리듬에 맞춰야 번짐과 테두리가 따로 놀지 않는다.
    final breath = 0.5 + 0.5 * sin(progress * 4 * pi);
    canvas.drawRRect(rr, Paint()
      ..color = glow.withValues(alpha: 0.45 + 0.3 * breath)
      ..maskFilter = MaskFilter.blur(BlurStyle.outer, bw * (1.8 + 0.8 * breath))
      ..style = PaintingStyle.stroke
      ..strokeWidth = bw);

    // 2. 내부 글로우 (정적)
    canvas.drawRRect(rr, Paint()
      ..color = glow.withValues(alpha: 0.25)
      ..maskFilter = MaskFilter.blur(BlurStyle.inner, bw * 0.8)
      ..style = PaintingStyle.stroke
      ..strokeWidth = bw);

    // 3. 그라데이션 테두리 — 테두리 모양 고정, 색상만 순환 회전
    canvas.drawRRect(rr, Paint()
      ..shader = SweepGradient(
        colors: colors,
        startAngle: -pi / 2,
        endAngle: 3 * pi / 2,
        transform: GradientRotation(progress * 2 * pi),
      ).createShader(rect)
      ..strokeWidth = bw
      ..style = PaintingStyle.stroke);

    // 4. 테두리를 달리는 흰 불꽃과, 함께 도는 보석.
    final metric = (Path()..addRRect(rr)).computeMetrics().first;
    _drawSpark(canvas, metric);
    _drawGems(canvas, metric);
  }

  /// 테두리 위를 달리는 흰 불꽃. 색띠만으로는 '밝은 쪽이 옮겨간다' 정도라
  /// 한눈에 돈다고 읽히지 않는다. 또렷한 머리 하나가 있어야 눈이 따라간다.
  void _drawSpark(Canvas canvas, PathMetric metric) {
    const steps = 18;
    final total = metric.length;
    final tail = total * 0.16;
    final head = progress * total;

    for (var i = 0; i < steps; i++) {
      final k = 1 - i / steps;
      final seg = _segment(metric, total, head - tail * (i + 1) / steps,
          head - tail * i / steps);
      canvas.drawPath(seg, Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = bw * 0.55
        ..strokeCap = i == 0 ? StrokeCap.round : StrokeCap.butt
        ..color = Colors.white.withValues(alpha: k * k * 0.9));
    }
  }

  /// 보석. 테두리 선 위를 같은 속도로 돈다.
  void _drawGems(Canvas canvas, PathMetric metric) {
    final total = metric.length;
    final gs = bw * 1.1;

    for (var i = 0; i < gemCount; i++) {
      final at = ((i / gemCount + progress) % 1) * total;
      final pos = metric.getTangentForOffset(at)?.position;
      if (pos == null) continue;
      final mx = pos.dx;
      final my = pos.dy;

      // 보석마다 다른 위상으로 반짝인다 — 전부 같이 커졌다 작아지면
      // 고리 전체가 들썩이는 것처럼 보인다.
      final twinkle =
          1 + 0.22 * sin((progress * 2 + i / gemCount) * 2 * pi);
      final s = gs * twinkle;

      // 번짐은 한 프레임에 보석 수만큼 쌓인다. 레전드(8개)처럼 촘촘한
      // 티어는 이미 충분히 밝으므로 생략해 랭킹 목록에서의 비용을 줄인다.
      if (gemCount <= 4) {
        canvas.drawCircle(Offset(mx, my), s * 1.6,
            Paint()
              ..color = gem.withValues(alpha: 0.35)
              ..maskFilter = MaskFilter.blur(BlurStyle.normal, s * 0.7));
      }

      canvas.drawPath(_diamond(mx, my, s + 0.3),
          Paint()..color = glow.withValues(alpha: 0.6));

      canvas.drawPath(_diamond(mx, my, s), Paint()..color = gem);

      canvas.drawCircle(
        Offset(mx - s * 0.15, my - s * 0.3),
        s * 0.22,
        Paint()..color = Colors.white.withValues(alpha: 0.85),
      );
    }
  }

  /// 둘레 위의 [from]~[to] 구간. 0 을 넘어가면 끝에서 이어 붙인다.
  Path _segment(PathMetric m, double total, double from, double to) {
    if (from >= 0) return m.extractPath(from, to);
    final wrapped = Path()
      ..addPath(m.extractPath(total + from, total), Offset.zero);
    if (to > 0) wrapped.addPath(m.extractPath(0, to), Offset.zero);
    return wrapped;
  }

  Path _diamond(double x, double y, double s) => Path()
    ..moveTo(x, y - s)
    ..lineTo(x + s * 0.65, y)
    ..lineTo(x, y + s)
    ..lineTo(x - s * 0.65, y)
    ..close();

  @override
  bool shouldRepaint(covariant _FancyPainter old) =>
      old.progress != progress;
}
