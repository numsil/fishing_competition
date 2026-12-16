import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../router/app_router.dart';
import '../../services/catch_camera_service.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../../widgets/app_snack_bar.dart';
import '../../../features/auth/data/auth_repository.dart';
import '../../../features/catch_box/data/capture_target.dart';
import '../../../features/catch_box/data/catch_box_item.dart';
import '../../../features/catch_box/data/catch_box_providers.dart';
import '../../../features/catch_box/data/catch_box_uploader.dart';
import '../../../features/catch_box/data/league_end_reminder.dart';
import '../../../features/catch_box/data/my_league_cache.dart';
import '../../../features/catch_box/presentation/capture_flow.dart';
import '../../../features/feed/data/feed_repository.dart';
import '../../../features/feed/presentation/providers/feed_tab_provider.dart';
import '../../../features/league/data/league_live_sync.dart';
import '../../../features/league/data/league_repository.dart';
import '../../../features/profile/data/profile_repository.dart';
import '../../../features/ranking/data/score_cache_invalidation.dart';
import '../widgets/app_bottom_nav.dart';
import '../widgets/live_league_bar.dart';
import '../widgets/long_press_hint.dart';

/// 가운데 버튼 길게 누르기로 바로 찍을 수 있는가 (스펙 §5-5): 로그인했고
/// 추가 정보 입력을 마쳤을 때만. 상태를 아직 모르면(오프라인 첫 실행 등)
/// 막지 않는다 — 가입 직후가 아니면 대부분 마친 계정이다.
bool canQuickCapture({required bool signedIn, required MyAccountStatus? status}) =>
    signedIn && (status?.profileCompleted ?? true);

class MainScreen extends ConsumerStatefulWidget {
  const MainScreen({super.key, required this.child});
  final Widget child;

  @override
  ConsumerState<MainScreen> createState() => _MainScreenState();
}

class _MainScreenState extends ConsumerState<MainScreen>
    with WidgetsBindingObserver {
  /// LIVE 바가 떠 있는 동안만 도는 재확인 타이머.
  ///
  /// 바가 안 내려가는 길이 두 가지였다.
  ///
  /// 1. [pickLiveLeague] 는 종료 시각을 보고 거르지만, 그 판단에 쓰는
  ///    `DateTime.now()` 는 build 가 한 번 돌 때의 값이다. 리그가 끝나도
  ///    다시 그릴 일이 없으면 바는 그대로 남는다.
  /// 2. 호스트가 '대회 종료'를 눌러 status 가 바뀌어도, 그 사실은
  ///    Realtime 으로만 온다. 끊겨 있거나 한 번 놓치면 캐시는 계속
  ///    `in_progress` 다 — 실제로 종료된 리그의 바가 떠 있었다.
  ///
  /// 그래서 Realtime 하나에 기대지 않고, 바가 떠 있는 동안만 1분마다
  /// 다시 확인한다. 참가 목록 조회는 가벼운 단일 쿼리이고, 타이머는
  /// **바가 있을 때만** 돈다.
  Timer? _liveBarTimer;

  /// 실패한 보관함 항목을 다시 보낼 때를 기다리는 타이머. 하나만 건다.
  Timer? _retryTimer;

  StreamSubscription<UploadRunResult>? _uploadResults;

  /// 처음 한 번 띄우는 "길게 누르면 바로 촬영" 말풍선.
  bool _showHint = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    // 업로드 결과는 누가 돌렸든(이 화면·보관함·입력 화면) 여기서 알린다.
    _uploadResults =
        ref.read(catchBoxUploaderProvider).results.listen(_onUploadResult);
    // 리그 종료 알림은 보관함이 바뀔 때마다 맞춘다.
    ref.listenManual<AsyncValue<List<CatchBoxItem>>>(
      catchBoxItemsProvider,
      (_, next) {
        final items = next.valueOrNull;
        if (items == null) return;
        unawaited(ref
            .read(leagueEndReminderSchedulerProvider)
            .sync(remindersFor(items, DateTime.now())));
      },
      fireImmediately: true,
    );
    // 로그인 후 첫 화면. 다른 어떤 이미지 피커보다 먼저 안드로이드 유실
    // 사진을 꺼낸다 (CatchCamera.recover 주석 참고). 되찾은 사진까지 넣은
    // 뒤 보관함을 올린다.
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      await _recoverLostCatch();
      if (!mounted) return;
      // 기다리던 간격이 남아 있어도 바로 보낸다 — 그 사이 인터넷이 돌아왔을
      // 수 있고, 늦으면 리그가 닫힌다 (2026-12-16).
      unawaited(kickCatchBoxUpload(ref, force: true));
      unawaited(_maybeShowHint());
    });
  }

  @override
  void dispose() {
    _liveBarTimer?.cancel();
    _retryTimer?.cancel();
    _uploadResults?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  /// 업로드가 한 번 끝날 때마다: 알리고, 올라간 화면을 새로 받고, 다음
  /// 재시도 타이머를 건다.
  void _onUploadResult(UploadRunResult r) {
    if (!mounted) return;
    if (r.uploaded > 0) {
      final uid = ref.read(currentUserProvider)?.id;
      for (final id in r.leagueIds) {
        ref.invalidate(leagueRankingProvider(id));
        ref.invalidate(leagueDetailProvider(id));
        if (uid != null) ref.invalidate(leagueUserPostsProvider(id, uid));
      }
      ref.invalidate(feedPostsProvider);
      ref.invalidate(myPostsProvider);
      ref.invalidate(myPersonalRecordsProvider);
      invalidateScoreCaches(ref);
    }
    // 안내는 한 번에 하나만 보인다(새 안내가 앞의 것을 지운다). 손을 써야
    // 하는 거절이 먼저, 그다음 보류(호스트 확인 대기), 그다음 성공.
    if (r.rejected > 0) {
      AppSnackBar.warning(
        context,
        r.uploaded > 0
            ? '조과 ${r.uploaded}건을 올렸어요. 올리지 못한 조과는 보관함을 확인해 주세요'
            : '올리지 못한 조과가 있어요. 보관함을 확인해 주세요',
      );
    } else if (r.held > 0) {
      AppSnackBar.warning(
        context,
        '조과 ${r.uploaded}건을 올렸어요. 촬영 시각을 확인하지 못한 ${r.held}건은 호스트가 확인한 뒤 순위에 들어가요',
      );
    } else if (r.uploaded > 0) {
      AppSnackBar.success(context, '조과 ${r.uploaded}건을 올렸어요 🎣');
    }
    unawaited(_scheduleRetry());
  }

  Future<void> _scheduleRetry() async {
    final uid = ref.read(currentUserProvider)?.id;
    if (uid == null) return;
    final Duration? wait;
    try {
      wait = await ref.read(catchBoxUploaderProvider).nextRetryIn(uid);
    } catch (e) {
      debugPrint('[MainScreen] 다음 재시도 시간을 못 읽음: $e');
      return;
    }
    if (!mounted) return;
    _retryTimer?.cancel();
    _retryTimer = wait == null
        ? null
        : Timer(wait, () {
            if (mounted) unawaited(kickCatchBoxUpload(ref));
          });
  }

  Future<void> _maybeShowHint() async {
    if (!canQuickCapture(
        signedIn: ref.read(currentUserProvider) != null,
        status: AuthRepository.cachedAccountStatus)) {
      return;
    }
    if (await takeLongPressHintTurn() && mounted) {
      setState(() => _showHint = true);
    }
  }

  void _dismissHint() {
    if (_showHint) setState(() => _showHint = false);
  }

  /// 가운데 버튼 길게 누르기 → 진동 → 바로 카메라 (스펙 §5-5).
  void _onCenterLongPress() {
    _dismissHint();
    if (!canQuickCapture(
        signedIn: ref.read(currentUserProvider) != null,
        status: AuthRepository.cachedAccountStatus)) {
      return;
    }
    HapticFeedback.mediumImpact();
    unawaited(startCaptureFlow(context, ref));
  }

  /// 바가 떠 있으면 재확인 타이머를 켜고, 없으면 끈다.
  ///
  /// build 마다 불리므로 **이미 돌고 있으면 그대로 둔다** — 매번 새로
  /// 걸면 영원히 안 터진다.
  void _syncLiveBarTimer({required bool hasLive}) {
    if (!hasLive) {
      _liveBarTimer?.cancel();
      _liveBarTimer = null;
      return;
    }
    if (_liveBarTimer?.isActive == true) return;

    _liveBarTimer = Timer.periodic(const Duration(minutes: 1), (_) {
      if (!mounted) return;
      // setState 는 DateTime.now() 를 다시 읽게 하고(종료 시각 경과),
      // invalidate 는 서버의 status 를 다시 받아 온다(수동 종료).
      ref.invalidate(myJoinedLeaguesProvider);
      setState(() {});
    });
  }

  /// 백그라운드 동안 놓친 시작·승인·종료를 LIVE 바에 반영 (단일 가벼운 쿼리).
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      ref.invalidate(myJoinedLeaguesProvider);
      // 보관함이 비어 있으면 서버를 부르지 않는다(무거운 호출 아님).
      // 다시 열면 기다리던 간격이 남아 있어도 바로 보낸다 (2026-12-16).
      unawaited(kickCatchBoxUpload(ref, force: true));
    }
  }

  /// 카메라 도중 앱이 꺼져 되찾은 것을 제자리에 둔다 — 조과 사진은 다른
  /// 촬영처럼 보관함에, 글쓰기 사진·동영상은 사진첩에. 말없이 버리지 않는다
  /// (2026-12-16).
  Future<void> _recoverLostCatch() async {
    final recovered = await CatchCamera.recover();
    if (recovered == null || !mounted) return;
    switch (recovered) {
      case RecoveredCapture():
        await _putRecoveredCatch(recovered);
      case RecoveredFeedMedia():
        await _saveRecoveredFeedMedia(recovered);
    }
  }

  /// 리그가 끝났는지는 올릴 때 서버가 촬영 시각으로 판단한다.
  Future<void> _putRecoveredCatch(RecoveredCapture recovered) async {
    final uid = ref.read(currentUserProvider)?.id;
    if (uid == null) return;
    final store = ref.read(catchBoxStoreProvider);
    try {
      final target = await _recoveredTarget(uid, recovered.capture);
      final item = await store.add(
        userId: uid,
        target: target,
        photo: recovered.file,
        stamp: recovered.stamp,
      );
      await attachAspectRatio(store, item);
      if (mounted) AppSnackBar.info(context, '촬영한 조과 사진을 보관함에 넣었어요');
    } catch (e) {
      debugPrint('[MainScreen] 되찾은 조과 사진을 보관함에 넣지 못함: $e');
      if (mounted) AppSnackBar.error(context, catchBoxAddErrorText(e));
    }
  }

  Future<void> _saveRecoveredFeedMedia(RecoveredFeedMedia media) async {
    final what = media.isVideo ? '동영상' : '사진';
    try {
      await CatchCamera.saveToGallery(media);
      if (mounted) AppSnackBar.info(context, '올리던 $what을 사진첩에 저장해 뒀어요');
    } catch (e) {
      debugPrint('[MainScreen] 되찾은 글쓰기 $what을 사진첩에 넣지 못함: $e');
      if (mounted) {
        AppSnackBar.error(context, '올리던 $what을 사진첩에 저장하지 못했어요');
      }
    }
  }

  /// 리그는 폰에 적어 둔 내 리그에서 찾는다(오프라인일 수 있다). 없으면
  /// 리그 ID 만 남긴다.
  static Future<CaptureTarget> _recoveredTarget(
      String uid, PendingCapture capture) async {
    final leagueId = capture.leagueId;
    if (capture.kind == CatchKind.personal || leagueId == null) {
      return const CaptureTarget.personal();
    }
    for (final l in await const MyLeagueCache().load(uid)) {
      if (l.id == leagueId) return CaptureTarget.league(l);
    }
    return CaptureTarget.unknownLeague(leagueId);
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
    // 숨김 처리(hideLiveBarOn) 전에 잡는다 — 그 리그 상세를 보는 동안
    // 바는 가려지지만, 끝났는지는 계속 확인해야 한다.
    _syncLiveBarTimer(hasLive: live != null);

    if (live != null && hideLiveBarOn(path, live.id)) live = null;
    final navH = AppBottomNav.reservedHeight(context);

    return PopScope(
      // 피드(첫 탭)에서는 시스템이 처리하게 둔다 — 안드로이드에서 최상단의
      // 뒤로가기는 '앱을 떠난다' 가 기본 계약이다. 전에는 여기서 종료 확인
      // 팝업을 띄웠는데, 지키는 것이 없다: 안드로이드는 앱을 메모리에
      // 남겨 두므로 다시 열면 보던 화면 그대로고, 저장 안 된 것도 없다.
      // 게다가 targetSdk 36 은 예측형 뒤로가기라 홈이 미리 보이며 밀려나던
      // 화면이 팝업 때문에 다시 튕겨 들어와 고장난 것처럼 보인다.
      //
      // 다른 탭에서는 가로챈다. 안 그러면 랭킹 탭에서 뒤로가기를 눌렀을 때
      // 피드로 가지 않고 앱이 꺼진다.
      canPop: idx == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        context.go(AppRoutes.feed);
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
                onCenterTap: () {
                  _dismissHint();
                  context.go(AppRoutes.myLeague);
                },
                onCenterLongPress: _onCenterLongPress,
              ),
            ),
            if (_showHint)
              Positioned(
                left: 0,
                right: 0,
                bottom: MediaQuery.of(context).padding.bottom +
                    AppBottomNav.fabOffsetFromBottom +
                    AppBottomNav.fabSize +
                    AppSpacing.xs,
                child: Center(child: LongPressHint(onDismiss: _dismissHint)),
              ),
          ],
        ),
      ),
    );
  }
}
