import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../../../../core/theme/app_colors.dart';

/// 피드 맨 위(상태 표시줄 ~ 탭 줄)에 천천히 내리는 눈. 겨울에만 쓴다.
///
/// - 누르는 것을 막지 않는다 — 아래의 알림·글쓰기 버튼이 그대로 눌린다.
/// - 폰에서 '움직임 줄이기'를 켠 사람에게는 눈이 멈춰 있다.
/// - 맨 아래 탭 글자(피드·중고거래) 쪽으로 가면 흐려져 사라진다.
/// - 다른 화면으로 가거나 앱을 내리면 멈춘다(그리는 일을 쉰다).
class WinterSnowfall extends StatefulWidget {
  const WinterSnowfall({super.key});

  @override
  State<WinterSnowfall> createState() => _WinterSnowfallState();
}

class _WinterSnowfallState extends State<WinterSnowfall>
    with SingleTickerProviderStateMixin {
  /// 한 번 그린 뒤 다음 그리기까지 쉬는 시간. 화면이 1초에 60번이든
  /// 120번이든 30번쯤만 다시 그린다 — 눈은 느리게 내려서 눈으로는 차이가
  /// 없고, 피드를 보고만 있을 때 폰이 덜 일한다.
  static const Duration _rest = Duration(milliseconds: 28);

  /// 그릴 때만 잠깐 켠다. 다른 화면에 가려지거나 앱을 내리면 프레임워크가
  /// 알아서 멈춰 둔다.
  late final Ticker _ticker = createTicker(_tick);

  /// 눈이 내린 시간. 움직임 줄이기를 켜면 멈췄다가, 끄면 이어서 흐른다.
  final Stopwatch _clock = Stopwatch();
  final ValueNotifier<double> _seconds = ValueNotifier<double>(0);
  Timer? _resting;
  bool _still = false;

  void _tick(Duration _) {
    _seconds.value =
        _clock.elapsedMicroseconds / Duration.microsecondsPerSecond;
    _ticker.stop();
    _resting = Timer(_rest, _wake);
  }

  void _wake() {
    _resting = null;
    if (!_still && !_ticker.isActive) _ticker.start();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _still = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (_still) {
      _clock.stop();
      if (_ticker.isActive) _ticker.stop();
    } else {
      _clock.start();
      if (!_ticker.isActive && _resting == null) _ticker.start();
    }
  }

  @override
  void dispose() {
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
          painter: _SnowPainter(_seconds),
        ),
      ),
    );
  }
}

class _SnowPainter extends CustomPainter {
  _SnowPainter(this.seconds) : super(repaint: seconds);

  final ValueListenable<double> seconds;

  @override
  void paint(Canvas canvas, Size size) {
    final t = seconds.value;
    final paint = Paint();
    for (final flake in winterFlakes) {
      final p = snowflakePosition(flake, t, size);
      final fade = snowflakeFade(p.dy, size.height);
      if (fade <= 0) continue;
      paint.color = AppColors.textPrimary.withValues(alpha: flake.alpha * fade);
      canvas.drawCircle(p, flake.radius, paint);
    }
  }

  @override
  bool shouldRepaint(_SnowPainter oldDelegate) => oldDelegate.seconds != seconds;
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

  /// 가로 자리(0~1, 화면 폭에 대한 비율).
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

/// 눈송이가 위·아래 밖에서 들어오고 나가는 여유(pt). 가장 큰 눈송이보다 크다.
const double snowMargin = 6;

/// [seconds] 초 뒤 눈송이의 자리. 바닥을 지나면 다시 위에서 내려온다.
Offset snowflakePosition(SnowFlake flake, double seconds, Size size) {
  final span = size.height + 2 * snowMargin;
  final fallen = (flake.y * span + flake.speed * seconds) % span;
  final sway =
      math.sin(2 * math.pi * flake.swayHz * seconds + flake.phase) * flake.sway;
  return Offset(flake.x * size.width + sway, fallen - snowMargin);
}

/// 높이의 60% 까지는 또렷하고, 85% 에서 다 사라진다 — 탭 글자를 가리지 않는다.
/// 12/25 에 고른 미리보기와 같은 비율이다.
const double _fadeFrom = 0.6;
const double _fadeTo = 0.85;

double snowflakeFade(double y, double height) {
  if (height <= 0) return 0;
  final t = (y / height - _fadeFrom) / (_fadeTo - _fadeFrom);
  return clampDouble(1 - t, 0, 1);
}

/// 눈송이 24개. 늘 같은 씨앗으로 만들어 화면을 다시 열어도 모양이 같다.
/// 빠르기·크기·흔들림은 12/25 에 고른 미리보기와 같다.
List<SnowFlake> buildWinterFlakes() {
  final random = math.Random(2026);
  double between(double lo, double hi) => lo + (hi - lo) * random.nextDouble();
  return List<SnowFlake>.unmodifiable([
    for (var i = 0; i < 24; i++)
      SnowFlake(
        x: random.nextDouble(),
        y: random.nextDouble(),
        speed: between(12, 22),
        radius: between(1.3, 3.0),
        alpha: between(0.5, 0.9),
        sway: between(3, 7),
        swayHz: between(0.12, 0.21),
        phase: between(0, 2 * math.pi),
      ),
  ]);
}

final List<SnowFlake> winterFlakes = buildWinterFlakes();
