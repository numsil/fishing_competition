import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons/lucide_icons.dart';
import '../../router/app_router.dart';
import '../../services/catch_camera_service.dart';
import '../../theme/app_colors.dart';
import '../../widgets/app_snack_bar.dart';
import '../../widgets/confirm_dialog.dart';
import '../../../features/feed/presentation/providers/feed_tab_provider.dart';
import '../../../features/league/data/league_live_sync.dart';
import '../../../features/league/data/league_repository.dart';
import '../../../features/league/presentation/screens/league_catch_screen.dart';
import '../widgets/app_bottom_nav.dart';
import '../widgets/live_league_bar.dart';

class MainScreen extends ConsumerStatefulWidget {
  const MainScreen({super.key, required this.child});
  final Widget child;

  @override
  ConsumerState<MainScreen> createState() => _MainScreenState();
}

class _MainScreenState extends ConsumerState<MainScreen>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    // 로그인 후 첫 화면. 다른 어떤 이미지 피커보다 먼저 안드로이드 유실
    // 사진을 꺼낸다 (CatchCamera.recover 주석 참고).
    WidgetsBinding.instance.addPostFrameCallback((_) => _recoverLostCatch());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  /// 백그라운드 동안 놓친 시작·승인·종료를 LIVE 바에 반영 (단일 가벼운 쿼리).
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      ref.invalidate(myJoinedLeaguesProvider);
    }
  }

  Future<void> _recoverLostCatch() async {
    final recovered = await CatchCamera.recover();
    if (recovered == null || !mounted) return;

    switch (recovered.capture.kind) {
      case CatchKind.personal:
        await context.push(AppRoutes.personalCatch, extra: recovered.file);
      case CatchKind.league:
        await _reopenLeagueCatch(recovered);
    }
  }

  /// 리그가 아직 진행중이고 내가 승인된 참가자일 때만 등록 화면을 연다.
  /// 종료 후 복구된 사진은 등록하지 않는다 (종료 후 등록 시비 방지).
  Future<void> _reopenLeagueCatch(RecoveredCapture recovered) async {
    final leagueId = recovered.capture.leagueId!;
    final repo = ref.read(leagueRepositoryProvider);
    try {
      final league = await repo.getLeague(leagueId);
      final status = await repo.getMyParticipantStatus(leagueId);
      if (!mounted) return;
      if (status != 'approved') return;
      if (league.status != 'in_progress') {
        AppSnackBar.warning(context, '대회가 종료되어 촬영한 조과를 등록할 수 없습니다');
        return;
      }
      AppSnackBar.info(context, '촬영한 조과 사진을 불러왔습니다');
      final result = await Navigator.of(context, rootNavigator: true).push<bool>(
        MaterialPageRoute(
          fullscreenDialog: true,
          builder: (_) =>
              LeagueCatchScreen(league: league, initialImage: recovered.file),
        ),
      );
      if (result == true) ref.invalidate(leagueRankingProvider(leagueId));
    } catch (e) {
      debugPrint('[MainScreen] 조과 사진 복구 후 리그 확인 실패: $e');
      if (mounted) AppSnackBar.error(context, '촬영한 조과를 불러오지 못했습니다');
    }
  }

  int _tabIndex(BuildContext context) {
    final path = GoRouterState.of(context).uri.path;
    if (path.startsWith(AppRoutes.feed)) return 0;
    if (path.startsWith(AppRoutes.league)) return 1;
    if (path.startsWith(AppRoutes.myLeague)) return 2;
    if (path.startsWith(AppRoutes.ranking)) return 3;
    if (path.startsWith(AppRoutes.profile)) return 4;
    return 0;
  }

  /// 홈 탭은 두 번째 탭부터 하위 탭(피드 ↔ 중고거래) 토글로 동작한다.
  /// 이 동작은 Phase 3 이전과 동일하게 유지한다.
  void _onTabTap(BuildContext context, WidgetRef ref, int idx, int target) {
    switch (target) {
      case 0:
        if (idx == 0) {
          final cur = ref.read(feedSubTabProvider);
          ref.read(feedSubTabProvider.notifier).state = cur == 0 ? 1 : 0;
        } else {
          ref.read(feedSubTabProvider.notifier).state = 0;
          context.go(AppRoutes.feed);
        }
      case 1:
        context.go(AppRoutes.league);
      case 3:
        context.go(AppRoutes.ranking);
      case 4:
        context.go(AppRoutes.profile);
    }
  }

  @override
  Widget build(BuildContext context) {
    // 대회 시작 신호 구독 (league_live_sync.dart 참고).
    ref.watch(leagueLiveSyncProvider);
    final idx = _tabIndex(context);
    final path = GoRouterState.of(context).uri.path;
    var live = pickLiveLeague(
      ref.watch(myJoinedLeaguesProvider).valueOrNull ?? const [],
      DateTime.now(),
    );
    if (live != null && hideLiveBarOn(path, live.id)) live = null;
    final navH = AppBottomNav.reservedHeight(context);

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        if (idx != 0) {
          context.go(AppRoutes.feed);
          return;
        }
        final shouldExit = await showConfirmDialog(
          context,
          title: '앱 종료',
          content: '앱을 종료하시겠습니까?',
          confirmText: '종료',
          confirmColor: AppColors.danger,
          icon: LucideIcons.power,
        );
        if (shouldExit) SystemNavigator.pop();
      },
      child: Scaffold(
        backgroundColor: AppColors.bg,
        body: Stack(
          clipBehavior: Clip.none,
          children: [
            Positioned.fill(
              bottom: navH + (live != null ? LiveLeagueBar.height : 0),
              child: widget.child,
            ),
            if (live != null)
              Positioned(
                left: 0,
                right: 0,
                bottom: navH,
                child: LiveLeagueBar(
                  league: live,
                  onTap: () =>
                      context.push('${AppRoutes.myLeagueDetail}/${live!.id}'),
                ),
              ),
            Positioned(
              bottom: 0,
              left: 0,
              right: 0,
              child: AppBottomNav(
                activeIndex: idx,
                onTabTap: (target) => _onTabTap(context, ref, idx, target),
                onCenterTap: () => context.go(AppRoutes.myLeague),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
