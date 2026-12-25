import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../../theme/app_colors.dart';

/// 내리는 눈. 겨울(12~2월)에만 쓴다.
///
/// - [WinterSnowfall.new]: 피드 맨 위(상태 표시줄 ~ 탭 줄). 탭 글자 쪽에서
///   흐려져 사라진다.
/// - [WinterSnowfall.button]: 가운데 NAK 버튼 안. 그림의 쌓인 눈에 닿으며
///   사라진다.
///
/// 공통:
/// - 누르는 것을 막지 않는다 — 아래 버튼이 그대로 눌린다.
/// - 폰에서 움직임을 줄이는 설정(안드로이드 '애니메이션 삭제', 아이폰
///   '동작 줄이기')을 켠 사람에게는 눈이 멈춰 있다.
/// - 1초에 30번만 다시 그리고, 피드 눈과 버튼 눈이 같은 박자에 함께 그려진다.
/// - 다른 화면에 가려지거나 앱을 내리면 쉰다.
class WinterSnowfall extends StatefulWidget {
  /// 피드 맨 위.
  const WinterSnowfall({super.key}) : place = SnowPlace.header;

  /// 가운데 NAK 버튼 안.
  const WinterSnowfall.button({super.key}) : place = SnowPlace.button;

  final SnowPlace place;

  @override
  State<WinterSnowfall> createState() => _WinterSnowfallState();
}

/// 눈이 내리는 자리.
enum SnowPlace { header, button }

class _WinterSnowfallState extends State<WinterSnowfall>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  /// 그릴 때만 잠깐 켠다. 다른 화면에 가려지거나 앱을 내리면 프레임워크가
  /// 알아서 멈춰 둔다.
  late final Ticker _ticker = createTicker(_tick);
  final ValueNotifier<double> _seconds = ValueNotifier<double>(0);
  Timer? _resting;
  bool _still = false;

  /// 안드로이드 '애니메이션 삭제'. [MediaQuery] 로 온다.
  bool _animationsOff = false;

  void _tick(Duration _) {
    // 화면 그리기 시각은 모든 눈이 같이 본다 — 피드 눈과 버튼 눈이 같은
    // 시각으로 그려지고, 같은 박자에 다시 깨어난다.
    final now = SchedulerBinding.instance.currentFrameTimeStamp;
    _seconds.value = now.inMicroseconds / Duration.microsecondsPerSecond;
    _ticker.stop();
    _resting = Timer(untilNextSnowBeat(now), _wake);
  }

  void _wake() {
    _resting = null;
    if (!_still && !_ticker.isActive) _ticker.start();
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _animationsOff = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    _applyStill();
  }

  /// 아이폰 '동작 줄이기'는 [MediaQuery] 의 애니메이션 끄기 값으로 오지 않고
  /// (그 값이 안 바뀌어 다시 그리기도 오지 않는다) 여기로만 알려 준다.
  @override
  void didChangeAccessibilityFeatures() => _applyStill();

  void _applyStill() {
    _still = _animationsOff ||
        WidgetsBinding
            .instance.platformDispatcher.accessibilityFeatures.reduceMotion;
    if (_still) {
      _resting?.cancel();
      _resting = null;
      if (_ticker.isActive) _ticker.stop();
    } else if (!_ticker.isActive && _resting == null) {
      _ticker.start();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _resting?.cancel();
    _ticker.dispose();
    _seconds.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: RepaintBoundary(
        child: CustomPaint(
          size: Size.infinite,
          painter: _SnowPainter(snowStyleOf(widget.place), _seconds),
        ),
      ),
    );
  }
}

/// 눈을 다시 그리는 박자(1초에 30번). 눈은 1초에 많아야 44pt 내려서(한 번에
/// 1.5pt 이하) 화면 주사율(최대 120번)대로 그리지 않아도 눈으로는 차이가 없고,
/// 폰이 덜 일한다. 12/25 사용자가 이 박자 그대로의 미리보기를 보고 골랐다.
const Duration snowBeat = Duration(microseconds: 33333);

/// [now] 다음 박자까지 남은 시간. 모든 눈이 같은 칸 끝에 깨어나서 같은
/// 화면 그리기에 함께 그려진다 — 두 곳에 눈이 내려도 더 자주 그리지 않는다.
Duration untilNextSnowBeat(Duration now) {
  final beat = snowBeat.inMicroseconds;
  final at = now.inMicroseconds;
  return Duration(microseconds: (at ~/ beat + 1) * beat - at);
}

class _SnowPainter extends CustomPainter {
  _SnowPainter(this.style, this.seconds) : super(repaint: seconds);

  final SnowStyle style;
  final ValueListenable<double> seconds;

  @override
  void paint(Canvas canvas, Size size) {
    final t = seconds.value;
    final paint = Paint();
    for (final flake in style.flakes) {
      final p = style.position(flake, t, size);
      final fade = style.fade(p.dy, size.height);
      if (fade <= 0) continue;
      final alpha = flake.alpha * fade;
      if (style.halo) {
        paint.color = AppColors.bg.withValues(alpha: 0.25 * alpha);
        canvas.drawCircle(p, flake.radius + 0.5, paint);
      }
      paint.color = AppColors.textPrimary.withValues(alpha: alpha);
      canvas.drawCircle(p, flake.radius, paint);
    }
  }

  @override
  bool shouldRepaint(_SnowPainter oldDelegate) =>
      oldDelegate.seconds != seconds || oldDelegate.style != style;
}

/// 눈송이 하나.
@immutable
class SnowFlake {
  const SnowFlake({
    required this.x,
    required this.y,
    required this.speed,
    required this.radius,
    required this.alpha,
    required this.sway,
    required this.swayHz,
    required this.phase,
  });

  /// 가로 자리(0~1, 폭에 대한 비율).
  final double x;

  /// 처음 세로 자리(0~1, 한 바퀴 길이에 대한 비율).
  final double y;

  /// 내려오는 빠르기(pt/초).
  final double speed;

  final double radius;
  final double alpha;

  /// 좌우로 흔들리는 폭(pt)과 빠르기(1초에 몇 번).
  final double sway;
  final double swayHz;
  final double phase;

  @override
  bool operator ==(Object other) =>
      other is SnowFlake &&
      other.x == x &&
      other.y == y &&
      other.speed == speed &&
      other.radius == radius &&
      other.alpha == alpha &&
      other.sway == sway &&
      other.swayHz == swayHz &&
      other.phase == phase;

  @override
  int get hashCode =>
      Object.hash(x, y, speed, radius, alpha, sway, swayHz, phase);
}

/// 한 자리의 눈 모양: 눈송이들, 어디서 흐려지는지, 테두리를 두를지.
@immutable
class SnowStyle {
  const SnowStyle({
    required this.flakes,
    required this.fadeFrom,
    required this.fadeTo,
    required this.margin,
    this.halo = false,
  });

  final List<SnowFlake> flakes;

  /// 높이의 이 비율까지는 또렷하고, [fadeTo] 에서 다 사라진다.
  final double fadeFrom;
  final double fadeTo;

  /// 눈송이가 위·아래 밖에서 들어오고 나가는 여유(pt). 가장 큰 눈송이보다 크다.
  final double margin;

  /// 밝은 바탕 위에서도 보이게 눈송이에 옅은 어두운 테두리를 두른다.
  final bool halo;

  /// [seconds] 초 뒤 눈송이의 자리. 바닥을 지나면 다시 위에서 내려온다.
  Offset position(SnowFlake flake, double seconds, Size size) {
    final span = size.height + 2 * margin;
    final fallen = (flake.y * span + flake.speed * seconds) % span;
    final sway =
        math.sin(2 * math.pi * flake.swayHz * seconds + flake.phase) * flake.sway;
    return Offset(flake.x * size.width + sway, fallen - margin);
  }

  /// 세로 자리 [y] 에서 눈송이가 얼마나 또렷한지(0~1).
  double fade(double y, double height) {
    if (height <= 0) return 0;
    final t = (y / height - fadeFrom) / (fadeTo - fadeFrom);
    return clampDouble(1 - t, 0, 1);
  }
}

/// 피드 맨 위: 높이의 60% 까지 또렷하고 85% 에서 다 사라진다 — 탭 글자를
/// 가리지 않는다. 바탕이 어두워서 테두리는 없다. 12/25 에 고른 미리보기와 같다.
final SnowStyle headerSnow = SnowStyle(
    flakes: buildHeaderFlakes(), fadeFrom: 0.6, fadeTo: 0.85, margin: 6);

/// 가운데 버튼 안: 그림의 쌓인 눈(높이 82% 부터)에 닿기 전 80% 에서 다
/// 사라진다. 밝은 초록 바탕이라 옅은 테두리를 두른다. 12/25 미리보기와 같다.
final SnowStyle buttonSnow = SnowStyle(
    flakes: buildButtonFlakes(),
    fadeFrom: 0.6,
    fadeTo: 0.8,
    margin: 4,
    halo: true);

SnowStyle snowStyleOf(SnowPlace place) => switch (place) {
      SnowPlace.header => headerSnow,
      SnowPlace.button => buttonSnow,
    };

/// 피드 맨 위 눈송이 24개. 늘 같은 씨앗으로 만들어 화면을 다시 열어도
/// 모양이 같다. 크기·흔들림은 12/25 에 고른 미리보기와 같고, 빠르기는 같은 날
/// 폰에서 보고 "좀 더 빨리" 해서 처음(12~22)의 2배로 올렸다.
List<SnowFlake> buildHeaderFlakes() {
  final random = math.Random(2026);
  double between(double lo, double hi) => lo + (hi - lo) * random.nextDouble();
  return List<SnowFlake>.unmodifiable([
    for (var i = 0; i < 24; i++)
      SnowFlake(
        x: random.nextDouble(),
        y: random.nextDouble(),
        speed: between(24, 44),
        radius: between(1.3, 3.0),
        alpha: between(0.5, 0.9),
        sway: between(3, 7),
        swayHz: between(0.12, 0.21),
        phase: between(0, 2 * math.pi),
      ),
  ]);
}

/// 가운데 버튼 안 눈송이 10개. 동그랗게 잘리는 가장자리를 피해 가로
/// 12~88% 에만 둔다. 68pt 버튼을 3~5초에 지나가는 빠르기다(처음 8~12.5 의
/// 2배 — 피드 눈과 같이 올렸다).
List<SnowFlake> buildButtonFlakes() {
  final random = math.Random(25);
  double between(double lo, double hi) => lo + (hi - lo) * random.nextDouble();
  return List<SnowFlake>.unmodifiable([
    for (var i = 0; i < 10; i++)
      SnowFlake(
        x: between(0.12, 0.88),
        y: random.nextDouble(),
        speed: between(16, 25),
        radius: between(1.0, 1.7),
        alpha: between(0.85, 0.95),
        sway: between(1.5, 3.0),
        swayHz: between(0.14, 0.25),
        phase: between(0, 2 * math.pi),
      ),
  ]);
}
