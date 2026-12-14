import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../widgets/app_svg.dart';
import 'package:go_router/go_router.dart';
import 'package:package_info_plus/package_info_plus.dart';
import '../../../features/auth/data/auth_repository.dart';
import '../../router/app_router.dart';
import '../../services/app_update_service.dart';
import '../../widgets/update_dialog.dart';
import '../../theme/app_text_styles.dart';

/// 스플래시 전용 팔레트.
///
/// 로고의 형광 그린과 짝을 이루는 녹색 기운이 도는 near-black 이다.
/// `AppColors` 의 중성 회색(`bg` #09090B · `surface1` #18181D)으로 바꾸면
/// 앱의 첫인상에서 브랜드 색조가 사라진다. 스플래시는 화면 전체가 하나의
/// 브랜드 순간이라 토큰 밖에 두는 것이 맞다 — 가드의 `color-literal`
/// allow 목록에 이 파일을 넣어 의도를 선언한다.
class _SplashPalette {
  _SplashPalette._();

  /// 배경 아래쪽. 로고 녹색과 맞물리는 near-black.
  static const Color base = Color(0xFF060A0A);

  /// 배경 위쪽. 그라데이션의 밝은 끝.
  static const Color top = Color(0xFF0D1818);

  /// 비네트.
  static const Color vignette = Color(0xFF0C1E1E);

  /// 로고의 형광 그린. AppColors.accent 와 같은 값이다.
  static const Color neon = Color(0xFF00FF88);
}

class SplashScreen extends ConsumerStatefulWidget {
  const SplashScreen({super.key});

  @override
  ConsumerState<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends ConsumerState<SplashScreen>
    with TickerProviderStateMixin {
  late AnimationController _introCtrl;
  late AnimationController _pulseCtrl;
  late Animation<double> _fade;
  late Animation<double> _scale;
  late Animation<double> _textFade;
  late Animation<double> _glow;

  late final Future<AppVersionInfo?> _updateFuture;

  @override
  void initState() {
    super.initState();

    // 스플래시 애니메이션과 동시에 업데이트 체크 시작
    _updateFuture = ref.read(appUpdateServiceProvider).checkForUpdate();

    _introCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1000),
    );
    _pulseCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2000),
    )..repeat(reverse: true);

    _fade = CurvedAnimation(parent: _introCtrl, curve: Curves.easeIn);
    _scale = Tween(begin: 0.80, end: 1.0).animate(
      CurvedAnimation(parent: _introCtrl, curve: Curves.easeOutBack),
    );
    _textFade = CurvedAnimation(
      parent: CurvedAnimation(
        parent: _introCtrl,
        curve: const Interval(0.5, 1.0, curve: Curves.easeIn),
      ),
      curve: Curves.linear,
    );
    _glow = Tween(begin: 0.65, end: 1.0).animate(
      CurvedAnimation(parent: _pulseCtrl, curve: Curves.easeInOut),
    );

    _introCtrl.forward();

    Future.delayed(const Duration(milliseconds: 2400), () async {
      if (!mounted) return;
      try {
        final updateInfo = await _updateFuture;
        if (!mounted) return;

        if (updateInfo != null) {
          await showUpdateDialog(
              context, updateInfo, ref.read(appUpdateServiceProvider));
          if (!mounted) return;
        }

        final authRepo = ref.read(authRepositoryProvider);
        if (ref.read(currentUserProvider) != null) {
          // 이유를 버리면 사용자는 까닥 없이 로그인 화면으로 떨어진다.
          // 로그인 화면이 띄워 줄 안내문으로 넘긴다.
          // 인터넷이 없는 낚시터에서도 몇 초 안에 메인으로 들어가야 촬영할 수
          // 있다(스펙 §5-4). 시간이 넘으면 아래 catch 로 가서 피드로 간다.
          final blockReason = await authRepo
              .loginBlockReason()
              .timeout(const Duration(seconds: 4));
          if (blockReason != null) {
            AuthRepository.pendingLoginMessage = blockReason;
            await authRepo.signOut();
            if (mounted) context.go(AppRoutes.login);
            return;
          }
          // 구글·애플로 들어와 추가 정보를 안 끝낸 채 앱을 껐던 사람.
          // 위 loginBlockReason 이 방금 받아 둔 캐시를 쓴다(추가 통신 없음).
          final completed =
              AuthRepository.cachedAccountStatus?.profileCompleted ?? true;
          if (mounted) {
            context.go(completed ? AppRoutes.feed : AppRoutes.completeProfile);
          }
        } else {
          if (mounted) context.go(AppRoutes.login);
        }
      } catch (_) {
        // 네트워크/서버 일시 오류로 진입 화면에 갇히지 않도록 항상 라우팅한다.
        // 로그인 상태면 피드로(밴 여부는 앱 재개 시 재확인), 아니면 로그인으로.
        if (!mounted) return;
        if (ref.read(currentUserProvider) != null) {
          context.go(AppRoutes.feed);
        } else {
          context.go(AppRoutes.login);
        }
      }
    });
  }

  @override
  void dispose() {
    _introCtrl.dispose();
    _pulseCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _SplashPalette.base,
      body: Stack(
        children: [
          // ── 물결 배경 ──────────────────────────────────
          const Positioned.fill(child: _WaterBackground()),

          // ── 버전 표시 ──────────────────────────────────
          Positioned(
            bottom: 32,
            left: 0,
            right: 0,
            child: FutureBuilder<PackageInfo>(
              future: PackageInfo.fromPlatform(),
              builder: (_, snap) {
                if (!snap.hasData) return const SizedBox();
                return Text(
                  'v${snap.data!.version}',
                  textAlign: TextAlign.center,
                  style: AppTextStyles.bodySm.copyWith(
                    color: Colors.white.withValues(alpha: 0.5),
                    fontWeight: FontWeight.w300,
                    letterSpacing: 0.5,
                  ),
                );
              },
            ),
          ),

          // ── 로고 + 텍스트 ──────────────────────────────
          Center(
            child: FadeTransition(
              opacity: _fade,
              child: ScaleTransition(
                scale: _scale,
                child: AnimatedBuilder(
                  animation: _glow,
                  builder: (_, __) => Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _NakSvgLogo(glowIntensity: _glow.value),
                      const SizedBox(height: 22),
                      FadeTransition(
                        opacity: _textFade,
                        child: Text(
                          '우리 동네 낚시 리그 & 조과 SNS',
                          style: AppTextStyles.bodySm.copyWith(
                            color: Colors.white.withValues(alpha: 0.55),
                            fontWeight: FontWeight.w300,
                            letterSpacing: 0.8,
                            height: 1.0,
                          ),
                        ),
                      ),
                    ],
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

// ─────────────────────────────────────────────────────────────────
//  물결 배경 CustomPainter
// ─────────────────────────────────────────────────────────────────

class _WaterBackground extends StatelessWidget {
  const _WaterBackground();

  @override
  Widget build(BuildContext context) =>
      CustomPaint(painter: _WaterPainter());
}

class _WaterPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    // 방사형 그라디언트 - 중앙이 약간 밝게
    final rect = Rect.fromLTWH(0, 0, size.width, size.height);
    final gradient = RadialGradient(
      center: Alignment.center,
      radius: 0.85,
      colors: const [_SplashPalette.top, _SplashPalette.base],
    );
    canvas.drawRect(rect, Paint()..shader = gradient.createShader(rect));

    // 미세한 파형 선
    final wavePaint = Paint()
      ..color = _SplashPalette.vignette.withValues(alpha: 0.9)
      ..strokeWidth = 0.6
      ..style = PaintingStyle.stroke;

    final rand = Random(42);
    for (double y = -30; y < size.height + 30; y += 16) {
      final path = Path();
      final offset = rand.nextDouble() * pi * 2;
      path.moveTo(0, y);
      for (double x = 0; x <= size.width; x += 2) {
        final wave = sin(x * 0.018 + offset) * 5 +
            sin(x * 0.04 + offset * 1.3) * 2.5;
        path.lineTo(x, y + wave);
      }
      canvas.drawPath(path, wavePaint);
    }
  }

  @override
  bool shouldRepaint(_) => false;
}

// ─────────────────────────────────────────────────────────────────
//  NAK SVG 로고 (형광 그린 + 글로우)
// ─────────────────────────────────────────────────────────────────

class _NakSvgLogo extends StatelessWidget {
  const _NakSvgLogo({required this.glowIntensity});
  final double glowIntensity;

  static const _neon = _SplashPalette.neon;

  @override
  Widget build(BuildContext context) {
    return Stack(
      alignment: Alignment.center,
      children: [
        // 외부 글로우 — 크고 투명하게 (맥동)
        Opacity(
          opacity: 0.18 * glowIntensity,
          child: AppSvg(
            'assets/images/nak_logo.svg',
            width: 272,
            color: _neon,
          ),
        ),
        // 내부 글로우 — 중간 크기
        Opacity(
          opacity: 0.40 * glowIntensity,
          child: AppSvg(
            'assets/images/nak_logo.svg',
            width: 252,
            color: _neon,
          ),
        ),
        // 선명한 로고
        AppSvg(
          'assets/images/nak_logo.svg',
          width: 240,
          color: _neon,
        ),
      ],
    );
  }
}
