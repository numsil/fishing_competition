import '../../../../core/theme/app_radius.dart';
import '../../../../core/utils/entry_fee.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../../core/router/app_router.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/user_avatar.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_list_row.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../auth/data/auth_repository.dart';
import '../../data/league_model.dart';
import '../../data/league_repository.dart';
import '../../data/league_invite_repository.dart';
import '../../../catch_box/data/capture_target.dart';
import '../../../catch_box/presentation/capture_flow.dart';
import '../../data/league_detail_tabs.dart';
import '../../data/league_end_time.dart';
import '../widgets/catch_review_tab.dart';
import '../widgets/league_blind_tab.dart';
import '../widgets/league_ranking_tab.dart';
import '../widgets/league_team_ranking_tab.dart';
import '../../../../core/widgets/app_snack_bar.dart';
import '../../../../core/widgets/slide_to_confirm.dart';
import '../../../../core/extensions/theme_extensions.dart';
import '../../../../core/widgets/app_app_bar.dart';
import '../../../../core/theme/app_icon_size.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/widgets/app_tappable.dart';
import '../widgets/join_password_dialog.dart';
import '../widgets/league_load_error.dart';
import '../../../../core/utils/load_error_text.dart';

/// 이 리그를 열 때 서버에서 다시 받아야 하는가.
///
/// 캐시를 믿어도 되는 때까지 매번 다시 받으면 리그를 열 때마다 중복
/// 조회가 된다. 그래서 **상태가 바뀌었을 법한 때만** 다시 받는다:
///
/// - 모집중인데 시작 1시간 전을 지났다 → 호스트가 시작했을 수 있다
/// - 진행중인데 종료 시각을 지났다 → 호스트가 끝냈거나 서버 cron 이
///   끝냈을 수 있다 (cron 은 알림을 보내지 않는다)
///
/// 종료·취소된 리그는 더 바뀌지 않으므로 캐시를 그대로 쓴다.
@visibleForTesting
bool shouldRefetchLeague(League l, DateTime now) {
  if (l.status == 'recruiting') {
    return !now.isBefore(l.startTime.subtract(const Duration(hours: 1)));
  }
  if (l.status == 'in_progress') return !now.isBefore(l.endTime);
  return false;
}

class LeagueDetailScreen extends ConsumerWidget {
  const LeagueDetailScreen({super.key, required this.leagueId});
  final String leagueId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {

    return ref.watch(leagueDetailProvider(leagueId)).when(
      data: (league) => _LeagueDetailBody(
        league: league,
        isDark: context.isDark,
        accent: context.accentColor,
      ),
      loading: () => const Scaffold(body: Center(child: CircularProgressIndicator())),
      error: (e, _) => LeagueLoadError(error: e),
    );
  }
}

// ── 메인 바디 ───────────────────────────────────────────
class _LeagueDetailBody extends ConsumerStatefulWidget {
  const _LeagueDetailBody({
    required this.league,
    required this.isDark,
    required this.accent,
  });
  final League league;
  final bool isDark;
  final Color accent;

  @override
  ConsumerState<_LeagueDetailBody> createState() => _LeagueDetailBodyState();
}

class _LeagueDetailBodyState extends ConsumerState<_LeagueDetailBody>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  TabController? _tab;
  int _currentTabIndex = 0;
  bool _joining = false;
  bool _cancelling = false;
  RealtimeChannel? _partChannel;
  RealtimeChannel? _inviteChannel;

  /// 지금 화면에 그릴 탭. build 에서 leagueDetailTabs 로 계산해 채운다.
  /// 탭바·TabBarView·컨트롤러 길이가 **모두 이 리스트 하나**를 쓴다.
  List<LeagueDetailTab> _tabs = const [];

  bool get _isHost =>
      ref.read(currentUserProvider)?.id == widget.league.hostId;

  /// 탭 컨트롤러를 만들고 인덱스 리스너를 붙인다.
  /// 재생성 시 리스너를 다시 붙이지 않으면 _currentTabIndex 가 얼어붙어
  /// 하단 조과 버튼 표시가 마지막 값에 멈춘다.
  TabController _newTabController(int length) {
    final c = TabController(length: length, vsync: this);
    c.addListener(() {
      if (c.indexIsChanging || !mounted) return;
      setState(() => _currentTabIndex = c.index);
    });
    return c;
  }

  /// 탭 개수가 바뀌면 컨트롤러를 갈아끼운다.
  ///
  /// 모집중 탭은 내 참가 상태(비동기)에 따라 생겼다 없어지므로 initState
  /// 시점에는 길이를 알 수 없다. build 에서 맞추되, 쓰던 컨트롤러를 build
  /// 도중에 dispose 하면 진행 중인 애니메이션이 터지므로 프레임 뒤로 넘긴다.
  void _syncTabController(int length) {
    if (_tab?.length == length) return;
    final old = _tab;
    _tab = length == 0 ? null : _newTabController(length);
    _currentTabIndex = 0;
    if (old != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => old.dispose());
    }
  }

  /// 탭 하나의 본문. _tabs 와 **같은 순서**로 쓰이므로 여기서만 매핑한다.
  Widget _tabBody(LeagueDetailTab t, League league, bool isDark, Color accent,
      bool preStart) {
    switch (t) {
      case LeagueDetailTab.team:
        return LeagueTeamRankingTab(
            league: league,
            isDark: isDark,
            accent: accent,
            preStart: preStart);
      case LeagueDetailTab.participants:
        return LeagueRankingTab(
          league: league,
          isDark: isDark,
          accent: accent,
          showRegisterHint: !preStart,
          preStart: preStart,
        );
      case LeagueDetailTab.blind:
        return LeagueBlindTab(league: league);
      case LeagueDetailTab.review:
        return CatchReviewTab(leagueId: league.id);
      case LeagueDetailTab.info:
        return _InfoTab(league: league, isDark: isDark, accent: accent);
    }
  }

  void _refreshAll() {
    // leagueRanking은 무거운 RPC + 5분 keepAlive로 자동 갱신 + 사용자 액션 시
    // 이미 invalidate됨. resume마다 재페치하지 않음.
    ref.invalidate(leagueDetailProvider(widget.league.id));
    ref.invalidate(isJoinedProvider(widget.league.id));
    ref.invalidate(myParticipantStatusProvider(widget.league.id));
    if (_isHost && widget.league.status == 'in_progress') {
      ref.invalidate(leagueCatchesForReviewProvider(widget.league.id));
    }
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _subscribeRealtime();
    _refreshIfMaybeStarted();
  }

  /// 보조 장치: 상태가 바뀌었을 법한 리그는 들어올 때 한 번 다시 받는다.
  ///
  /// 실시간 신호를 놓쳤을 수 있다(앱이 꺼져 있었거나 연결이 끊겼거나).
  /// 그때 목록은 새로고침으로 맞출 수 있지만 상세는 5분 캐시가 남아
  /// '시작했는데 들어가면 시작 전' 이 된다. 자세한 조건은
  /// [shouldRefetchLeague] 에 있다.
  void _refreshIfMaybeStarted() {
    final l = widget.league;
    if (!shouldRefetchLeague(l, DateTime.now())) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) ref.invalidate(leagueDetailProvider(l.id));
    });
  }

  // 호스트가 참가 승인/거절/초대 취소 등을 했을 때 즉시 반영.
  void _subscribeRealtime() {
    final sb = Supabase.instance.client;
    final myId = sb.auth.currentUser?.id;
    if (myId == null) return;
    final leagueId = widget.league.id;

    // league_participants: 서버 측 user_id 필터로 내 행 변경만 broadcast 받음.
    // (egress 절약. league_id는 클라이언트에서 추가 체크.)
    _partChannel = sb
        .channel('league_part_${leagueId}_$myId')
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'league_participants',
          filter: PostgresChangeFilter(
            type: PostgresChangeFilterType.eq,
            column: 'user_id',
            value: myId,
          ),
          callback: (payload) {
            final row = payload.newRecord.isNotEmpty
                ? payload.newRecord
                : payload.oldRecord;
            if (row['league_id'] != leagueId) return;
            if (!mounted) return;
            ref.invalidate(myParticipantStatusProvider(leagueId));
            ref.invalidate(isJoinedProvider(leagueId));
            ref.invalidate(leagueDetailProvider(leagueId));
          },
        )
        .subscribe();

    // league_invites: 서버 측 invitee_id 필터로 나에게 온 초대만 broadcast.
    _inviteChannel = sb
        .channel('league_inv_${leagueId}_$myId')
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'league_invites',
          filter: PostgresChangeFilter(
            type: PostgresChangeFilterType.eq,
            column: 'invitee_id',
            value: myId,
          ),
          callback: (payload) {
            final row = payload.newRecord.isNotEmpty
                ? payload.newRecord
                : payload.oldRecord;
            if (row['league_id'] != leagueId) return;
            if (!mounted) return;
            ref.invalidate(myPendingInviteForLeagueProvider(leagueId));
            ref.invalidate(receivedLeagueInvitesProvider);
          },
        )
        .subscribe();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _refreshAll();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    final sb = Supabase.instance.client;
    final p = _partChannel;
    final i = _inviteChannel;
    if (p != null) sb.removeChannel(p);
    if (i != null) sb.removeChannel(i);
    _tab?.dispose();
    super.dispose();
  }

  String get _statusText {
    switch (widget.league.status) {
      case 'in_progress': return '🔴 LIVE 진행중';
      case 'recruiting':  return '🟢 모집중';
      case 'completed':   return '⬛ 종료';
      case 'canceled':    return '❌ 취소';
      default:            return widget.league.status;
    }
  }

  Color get _statusColor {
    switch (widget.league.status) {
      case 'in_progress': return AppColors.live;
      case 'recruiting':  return AppColors.success;
      case 'completed':   return Colors.grey;
      case 'canceled':    return AppColors.danger;
      default:            return Colors.grey;
    }
  }

  /// 비밀번호를 받아 참가한다. 맞으면 승인 대기 없이 바로 들어간다.
  Future<void> _joinWithPassword() async {
    final pw = await showJoinPasswordDialog(context);
    if (pw == null || !mounted) return;

    setState(() => _joining = true);
    try {
      final code = await ref
          .read(leagueRepositoryProvider)
          .joinWithPassword(widget.league.id, pw);
      if (!mounted) return;
      if (code == 'joined' || code == 'already') {
        ref.invalidate(leagueDetailProvider(widget.league.id));
        ref.invalidate(isJoinedProvider(widget.league.id));
        ref.invalidate(myParticipantStatusProvider(widget.league.id));
        ref.invalidate(leagueRankingProvider(widget.league.id));
        ref.invalidate(myJoinedLeaguesProvider);
        AppSnackBar.success(
            context, code == 'already' ? '이미 참가 중이에요.' : '참가했습니다!');
      } else {
        AppSnackBar.warning(context, joinPasswordMessage(code));
      }
    } catch (e) {
      if (mounted) AppSnackBar.error(context, e.toString());
    } finally {
      if (mounted) setState(() => _joining = false);
    }
  }

  Future<void> _join() async {
    setState(() => _joining = true);
    try {
      await ref
          .read(leagueRepositoryProvider)
          .joinLeague(widget.league.id);
      ref.invalidate(leagueDetailProvider(widget.league.id));
      ref.invalidate(isJoinedProvider(widget.league.id));
      ref.invalidate(myParticipantStatusProvider(widget.league.id));
      ref.invalidate(leagueRankingProvider(widget.league.id));
      if (mounted) {
        AppSnackBar.success(
          context,
          '참가 신청이 접수되었습니다. 호스트 승인 후 활동 가능합니다.',
        );
      }
    } catch (e) {
      if (mounted) {
        AppSnackBar.error(context, e.toString());
      }
    } finally {
      if (mounted) setState(() => _joining = false);
    }
  }

  static const _leaveBlockedMsg = '대회가 시작되어 참가를 취소할 수 없습니다';

  Future<void> _cancelJoin() async {
    // 화면은 캐시된 상태일 수 있다. 시트를 열기 전에 서버 상태를 확인한다.
    setState(() => _cancelling = true);
    String? status;
    try {
      status = await ref
          .read(leagueRepositoryProvider)
          .getLeagueStatus(widget.league.id);
    } catch (e) {
      if (mounted) AppSnackBar.error(context, actionErrorText(e, failed: '상태를 확인하지 못했어요.'));
      return;
    } finally {
      if (mounted) setState(() => _cancelling = false);
    }
    if (!mounted) return;
    if (status != 'recruiting') {
      AppSnackBar.warning(context, _leaveBlockedMsg);
      _refreshAll();
      return;
    }

    await showDeleteConfirmSheet(
      context,
      title: '참가 취소',
      content: '정말 참가를 취소하시겠습니까?\n취소 후 재신청이 가능합니다.',
      slideLabel: '밀어서 참가 취소',
      icon: LucideIcons.userMinus,
      onConfirmed: () async {
        setState(() => _cancelling = true);
        try {
          final left = await ref
              .read(leagueRepositoryProvider)
              .leaveLeague(widget.league.id);
          ref.invalidate(isJoinedProvider(widget.league.id));
          ref.invalidate(myParticipantStatusProvider(widget.league.id));
          ref.invalidate(leagueDetailProvider(widget.league.id));
          ref.invalidate(leagueRankingProvider(widget.league.id));
          if (!mounted) return;
          // 시트를 연 사이에 시작됐으면 서버가 0건 처리한다.
          if (left) {
            AppSnackBar.info(context, '참가가 취소되었습니다.');
          } else {
            AppSnackBar.warning(context, _leaveBlockedMsg);
          }
        } catch (e) {
          if (mounted) AppSnackBar.error(context, actionErrorText(e, failed: '취소하지 못했어요.'));
        } finally {
          if (mounted) setState(() => _cancelling = false);
        }
      },
    );
  }

  void _shareLeague(BuildContext context) {
    final link = 'https://nakstar.app/league/${widget.league.id}';
    Clipboard.setData(ClipboardData(text: link));
        AppSnackBar.info(context, '초대 링크가 복사되었습니다');
  }

  @override
  Widget build(BuildContext context) {
    final league = widget.league;
    final isDark = widget.isDark;
    final accent = widget.accent;

    // 모집중에는 조과가 없으므로 순위가 아니라 명단으로 그린다.
    final preStart = league.status == 'recruiting';
    _tabs = leagueDetailTabs(
      status: league.status,
      isTeamMode: league.isTeamMode,
      isHost: _isHost,
      myStatus: ref.watch(myParticipantStatusProvider(league.id)).valueOrNull,
      hideResults: hidesResultsFor(league: league),
    );
    _syncTabController(_tabs.length);
    final hasTabs = _tabs.isNotEmpty;

    return Scaffold(
      body: NestedScrollView(
        headerSliverBuilder: (context, innerBoxIsScrolled) => [
          // ── 앱바 ──────────────────────────────────────
          SliverAppBar(
            pinned: true,
            forceElevated: innerBoxIsScrolled,
            actions: [
              IconButton(
                icon: const Icon(LucideIcons.share2),
                onPressed: () => _shareLeague(context),
              ),
            ],
          ),

          // ── 리그 기본 정보 ──────────────────────────
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: _statusColor.withValues(alpha: 0.15),
                      borderRadius: AppRadius.brLg,
                    ),
                    child: Text(_statusText,
                        style: AppTextStyles.bodySm.copyWith(color: _statusColor, fontWeight: FontWeight.w700)),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Text(league.title,
                            style: AppTextStyles.h2),
                      ),
                      if (league.hostUsername.isNotEmpty) ...[
                        const SizedBox(width: 12),
                        AppTappable(
                          onTap: () => context.push('${AppRoutes.userProfile}/${league.hostId}'),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Text(
                                '리그 개설자',
                                style: AppTextStyles.label.copyWith(color: isDark ? AppColors.textSecondary : AppColors.lightTextSub),
                              ),
                              const SizedBox(height: 4),
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  UserAvatar(
                                    username: league.hostUsername,
                                    avatarUrl: league.hostAvatarUrl,
                                    radius: 13,
                                    isDark: isDark,
                                  ),
                                  const SizedBox(width: 5),
                                  Text(
                                    league.hostUsername,
                                    style: AppTextStyles.bodySm.copyWith(fontWeight: FontWeight.w600, color: isDark ? Colors.white70 : Colors.black87),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(children: [
                    Icon(LucideIcons.mapPin, size: AppIconSize.sm, color: accent),
                    const SizedBox(width: 4),
                    Text(league.location,
                        style: AppTextStyles.bodySm.copyWith(color: isDark ? AppColors.textSecondary : AppColors.lightTextSub)),
                  ]),
                  const SizedBox(height: 4),
                  Row(children: [
                    Icon(LucideIcons.calendar, size: AppIconSize.sm, color: accent),
                    const SizedBox(width: 4),
                    Text(
                      '${DateFormat('yyyy.MM.dd').format(league.startTime)}  ~  ${DateFormat('yyyy.MM.dd').format(league.endTime)}',
                      style: AppTextStyles.bodySm.copyWith(color: isDark ? AppColors.textSecondary : AppColors.lightTextSub),
                    ),
                  ]),
                  if (league.startTime.hour != 0 || league.startTime.minute != 0 ||
                      league.endTime.hour != 0 || league.endTime.minute != 0) ...[
                    const SizedBox(height: 4),
                    Row(children: [
                      Icon(LucideIcons.clock, size: AppIconSize.sm, color: accent),
                      const SizedBox(width: 4),
                      Text(
                        '${DateFormat('HH:mm').format(league.startTime)}  ~  ${DateFormat('HH:mm').format(league.endTime)}',
                        style: AppTextStyles.bodySm.copyWith(color: isDark ? AppColors.textSecondary : AppColors.lightTextSub),
                      ),
                    ]),
                  ],
                  if (showsBlindHostNotice(league: league, isHost: _isHost)) ...[
                    const SizedBox(height: 10),
                    blindHostBand(
                      onTap: () =>
                          context.push('${AppRoutes.leagueManage}/${league.id}'),
                    ),
                  ],
                  const SizedBox(height: 8),
                ],
              ),
            ),
          ),

          // ── 탭바 (고정) ─────────────────────────────
          if (hasTabs)
            SliverPersistentHeader(
              pinned: true,
              delegate: _StickyTabBarDelegate(
                tabBar: TabBar(
                  controller: _tab,
                  tabs: [
                    for (final t in _tabs)
                      Tab(text: leagueDetailTabLabel(t, league.status)),
                  ],
                ),
                isDark: isDark,
              ),
            ),
        ],

        // ── 탭 바디 ─────────────────────────────────
        body: hasTabs
            ? TabBarView(
                controller: _tab,
                children: [
                  for (final t in _tabs)
                    _tabBody(t, league, isDark, accent, preStart),
                ],
              )
            : _InfoTab(league: league, isDark: isDark, accent: accent),
      ),

      // ── 하단 버튼 ──────────────────────────────────
      bottomNavigationBar: _BottomBar(
        league: league,
        isDark: isDark,
        accent: accent,
        joining: _joining,
        cancelling: _cancelling,
        onJoin: _join,
        onJoinWithPassword: _joinWithPassword,
        onCancelJoin: _cancelJoin,
        isHost: _isHost,
        showCatchButton: showsCatchButton(_tabs, _currentTabIndex),
      ),
    );
  }
}

// ── 탭바 고정 헤더 delegate ──────────────────────────────
class _StickyTabBarDelegate extends SliverPersistentHeaderDelegate {
  const _StickyTabBarDelegate({required this.tabBar, required this.isDark});
  final TabBar tabBar;
  final bool isDark;

  @override
  double get minExtent => tabBar.preferredSize.height;
  @override
  double get maxExtent => tabBar.preferredSize.height;

  @override
  Widget build(BuildContext context, double shrinkOffset, bool overlapsContent) {
    return Container(
      color: isDark ? AppColors.bg : Colors.white,
      child: tabBar,
    );
  }

  @override
  bool shouldRebuild(_StickyTabBarDelegate oldDelegate) =>
      tabBar != oldDelegate.tabBar || isDark != oldDelegate.isDark;
}

// ── 대회 정보 탭 ─────────────────────────────────────────
class _InfoTab extends StatelessWidget {
  const _InfoTab({required this.league, required this.isDark, required this.accent});
  final League league;
  final bool isDark;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    final feeStr = formatEntryFee(league.entryFee);
    final divColor = isDark ? AppColors.surface3 : AppColors.lightDivider;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 100),
      children: [
        // ── 핵심 정보 ─────────────────────────────────
        // 초록 틴트 블록 4개를 2x2 로 깔았었다 — spec 이 "AI 대시보드
        // 패턴"으로 금지한 균등분할이다(stat_block.dart 주석).
        // 나란한 사실들이므로 카드 하나에 라벨/값 행으로 쌓는다.
        //
        // "참가자 N/M명" 칸은 뺐다. 바로 아래 참가 현황 바가 같은 수를
        // 다시 보여줘 중복이었다.
        AppListGroup(children: [
          AppListRow(label: '참가비', value: feeStr),
          AppListRow(label: '순위 방식', value: _ruleLabel(league)),
          AppListRow(
            label: '공개',
            value: league.isPublic ? '공개 리그' : '비공개',
          ),
          if (league.isBlind)
            const AppListRow(label: '순위 공개', value: '대회가 끝나면 공개'),
        ]),
        const SizedBox(height: AppSpacing.xxl),

        // ── 참가 현황 바 ─────────────────────────────
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text('참가 현황',
                style: AppTextStyles.body.copyWith(fontWeight: FontWeight.w700)),
            Text(
              '${league.participantsCount} / ${league.maxParticipants}명',
              style: AppTextStyles.bodySm.copyWith(color: accent, fontWeight: FontWeight.w700),
            ),
          ],
        ),
        const SizedBox(height: 8),
        ClipRRect(
          borderRadius: AppRadius.brXs,
          child: LinearProgressIndicator(
            value: league.maxParticipants > 0
                ? league.participantsCount / league.maxParticipants
                : 0,
            backgroundColor: isDark ? AppColors.surface3 : AppColors.lightDivider,
            valueColor: AlwaysStoppedAnimation(accent),
            minHeight: 8,
          ),
        ),
        const SizedBox(height: 24),

        // ── 순위 결정 방식 ────────────────────────────
        _InfoSection(
          title: '순위 결정 방식',
          icon: LucideIcons.trophy,
          accent: accent,
          isDark: isDark,
          child: AppCard(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            radius: 10,
            borderColor: divColor,
            child: Row(children: [
              Icon(LucideIcons.barChart2, size: AppIconSize.sm, color: accent),
              const SizedBox(width: 8),
              Text(_ruleLabel(league),
                  style: AppTextStyles.body.copyWith(fontWeight: FontWeight.w700)),
            ]),
          ),
        ),
        const SizedBox(height: 16),

        if (league.prizeInfo != null && league.prizeInfo!.isNotEmpty) ...[
          _InfoSection(
            title: '시상',
            icon: LucideIcons.gift,
            accent: accent,
            isDark: isDark,
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: AppColors.gold.withValues(alpha: 0.05),
                borderRadius: AppRadius.brSm,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: league.prizeInfo!.split('\n').map((line) =>
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 2),
                    child: Row(children: [
                      Icon(LucideIcons.medal, size: AppIconSize.sm, color: AppColors.gold),
                      const SizedBox(width: 8),
                      Text(line,
                          style: AppTextStyles.bodySm.copyWith(fontWeight: FontWeight.w600)),
                    ]),
                  ),
                ).toList(),
              ),
            ),
          ),
          const SizedBox(height: 16),
        ],

        if (league.description != null && league.description!.isNotEmpty) ...[
          _InfoSection(
            title: '대회 소개',
            icon: LucideIcons.fileText,
            accent: accent,
            isDark: isDark,
            child: AppCard(
              padding: const EdgeInsets.all(14),
              radius: 12,
              borderColor: divColor,
              child: Text(
                league.description!,
                style: AppTextStyles.body.copyWith(height: 1.7, color: isDark ? AppColors.textPrimary : AppColors.lightText),
              ),
            ),
          ),
          const SizedBox(height: 16),
        ],

        // ── 소개 이미지 ───────────────────────────────
        if (league.introImageUrls.isNotEmpty) ...[
          _InfoSection(
            title: '소개 이미지',
            icon: LucideIcons.image,
            accent: accent,
            isDark: isDark,
            child: _IntroImageGallery(
              imageUrls: league.introImageUrls,
              divColor: divColor,
            ),
          ),
          const SizedBox(height: 16),
        ],
      ],
    );
  }
}

// ── 소개 이미지 갤러리 ───────────────────────────────────
class _IntroImageGallery extends StatefulWidget {
  const _IntroImageGallery({required this.imageUrls, required this.divColor});
  final List<String> imageUrls;
  final Color divColor;

  @override
  State<_IntroImageGallery> createState() => _IntroImageGalleryState();
}

class _IntroImageGalleryState extends State<_IntroImageGallery> {
  int _currentIndex = 0;
  final _pageController = PageController();

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  void _openFullscreen(int index) {
    Navigator.of(context).push(
      MaterialPageRoute(
        fullscreenDialog: true,
        builder: (_) => _FullscreenImageViewer(
          imageUrls: widget.imageUrls,
          initialIndex: index,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final urls = widget.imageUrls;
    return Column(
      children: [
        ClipRRect(
          borderRadius: AppRadius.brMd,
          child: AspectRatio(
            aspectRatio: 3 / 4,
            child: PageView.builder(
              controller: _pageController,
              itemCount: urls.length,
              onPageChanged: (i) => setState(() => _currentIndex = i),
              itemBuilder: (_, i) => AppTappable(
                onTap: () => _openFullscreen(i),
                child: CachedNetworkImage(
                  imageUrl: urls[i],
                  fit: BoxFit.cover,
                  placeholder: (_, __) => const Center(child: CircularProgressIndicator()),
                  errorWidget: (_, __, ___) => Container(
                    color: widget.divColor,
                    child: const Center(
                      child: Icon(LucideIcons.imageOff, size: 36, color: Colors.grey),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
        if (urls.length > 1) ...[
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: List.generate(urls.length, (i) => AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              margin: const EdgeInsets.symmetric(horizontal: 3),
              width: _currentIndex == i ? 16 : 6,
              height: 6,
              decoration: BoxDecoration(
                color: _currentIndex == i ? Colors.grey[600] : Colors.grey[400],
                borderRadius: AppRadius.brXs,
              ),
            )),
          ),
        ],
      ],
    );
  }
}

// ── 이미지 전체화면 뷰어 ─────────────────────────────────
class _FullscreenImageViewer extends StatefulWidget {
  const _FullscreenImageViewer({required this.imageUrls, required this.initialIndex});
  final List<String> imageUrls;
  final int initialIndex;

  @override
  State<_FullscreenImageViewer> createState() => _FullscreenImageViewerState();
}

class _FullscreenImageViewerState extends State<_FullscreenImageViewer> {
  late int _current;
  late final PageController _ctrl;

  @override
  void initState() {
    super.initState();
    _current = widget.initialIndex;
    _ctrl = PageController(initialPage: widget.initialIndex);
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.bg,
      appBar: AppAppBar(
          leadingIcon: LucideIcons.x,
          leadingSemanticLabel: '닫기',
          title: '${_current + 1} / ${widget.imageUrls.length}'),
      body: PageView.builder(
        controller: _ctrl,
        itemCount: widget.imageUrls.length,
        onPageChanged: (i) => setState(() => _current = i),
        itemBuilder: (_, i) => InteractiveViewer(
          child: Center(
            child: CachedNetworkImage(
              imageUrl: widget.imageUrls[i],
              fit: BoxFit.contain,
              errorWidget: (_, __, ___) => const Icon(
                LucideIcons.imageOff, size: 64, color: Colors.white54),
            ),
          ),
        ),
      ),
    );
  }
}

// ── 섹션 헤더 래퍼 ───────────────────────────────────────
class _InfoSection extends StatelessWidget {
  const _InfoSection({
    required this.title,
    required this.icon,
    required this.accent,
    required this.isDark,
    required this.child,
  });
  final String title;
  final IconData icon;
  final Color accent;
  final bool isDark;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [
        Icon(icon, size: AppIconSize.sm, color: accent),
        const SizedBox(width: 6),
        Text(title,
            style: AppTextStyles.body.copyWith(fontWeight: FontWeight.w700)),
      ]),
      const SizedBox(height: 10),
      child,
    ]);
  }
}

// ── 개설자 띠 ────────────────────────────────────────────
/// 블라인드 리그 제목 아래, 개설자에게만 보이는 띠. 누르면 '대회 관리' 로 간다.
///
/// 리그 화면에서는 개설자도 순위를 못 본다(2026-12-22 결정) — 순위는 대회 관리의
/// 실시간 순위 탭에 있다. 대회 관리는 '나의 리그' 에서만 들어갈 수 있었으므로
/// 띠가 바로 가는 길이 된다.
@visibleForTesting
Widget blindHostBand({required VoidCallback onTap}) =>
    _BlindHostBand(onTap: onTap);

class _BlindHostBand extends StatelessWidget {
  const _BlindHostBand({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final sub =
        context.isDark ? AppColors.textSecondary : AppColors.lightTextSub;
    return AppCard(
      variant: AppCardVariant.inset,
      radius: AppRadius.sm,
      padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.lg, vertical: AppSpacing.md),
      onTap: onTap,
      child: Row(children: [
        Icon(LucideIcons.lock,
            size: AppIconSize.xs, color: context.accentColor),
        const SizedBox(width: AppSpacing.sm),
        Expanded(
          child: Text(
            '블라인드 리그 · 순위는 대회 관리에서 볼 수 있어요',
            style: AppTextStyles.bodySm.copyWith(color: sub),
          ),
        ),
        Icon(LucideIcons.chevronRight, size: AppIconSize.xs, color: sub),
      ]),
    );
  }
}

// ── 하단 버튼 ────────────────────────────────────────────
/// 진행중 리그 상세의 하단. 무엇을 그릴지는 [catchBarMode] 가 정한다.
///
/// 찍기 버튼은 낚스타 카메라로만 간다(앨범 올리기는 없다). 끝나는 시각이
/// 지나면 버튼을 거두고, 이미 찍어 둔 사진을 보관함에서 언제까지 올릴 수
/// 있는지 한 줄로 알린다 — 그 뒤에 찍은 사진은 서버가 받지 않는다.
@visibleForTesting
Widget leagueCatchBar({
  required CatchBarMode mode,
  required League league,
  required DateTime now,
  required VoidCallback onCapture,
}) {
  switch (mode) {
    case CatchBarMode.none:
      return const SizedBox.shrink();
    case CatchBarMode.captureButton:
      return SafeArea(
        minimum: const EdgeInsets.only(bottom: 16),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 0),
          child: AppButton(
            fullWidth: true,
            label: '조과 사진 등록',
            onPressed: onCapture,
          ),
        ),
      );
    case CatchBarMode.pastEndNotice:
      return SafeArea(
        minimum: const EdgeInsets.only(bottom: 16),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 0),
          child: Builder(builder: (context) {
            final sub = context.isDark
                ? AppColors.textSecondary
                : AppColors.lightTextSub;
            return AppCard(
              variant: AppCardVariant.inset,
              padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.xl, vertical: AppSpacing.lg),
              child: Row(children: [
                Icon(LucideIcons.clock, size: AppIconSize.sm, color: sub),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Text(
                    pastEndNotice(league.autoEndAt, now),
                    style:
                        AppTextStyles.bodySm.copyWith(color: sub, height: 1.4),
                  ),
                ),
              ]),
            );
          }),
        ),
      );
  }
}

class _BottomBar extends ConsumerWidget {
  const _BottomBar({
    required this.league,
    required this.isDark,
    required this.accent,
    required this.joining,
    required this.cancelling,
    required this.onJoin,
    required this.onJoinWithPassword,
    required this.onCancelJoin,
    required this.isHost,
    this.showCatchButton = true,
  });
  final League league;
  final bool isDark;
  final Color accent;
  final bool joining;
  final bool cancelling;
  final VoidCallback onJoin;
  final VoidCallback onJoinWithPassword;
  final VoidCallback onCancelJoin;
  final bool isHost;
  final bool showCatchButton;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (league.status == 'completed' || league.status == 'canceled') {
      return const SizedBox.shrink();
    }

    // ── 받은 pending 초대 있으면 수락/거절 우선 노출 (공개·비공개 공통) ──
    // (참가자 status가 아직 approved 아닐 때만; approved면 일반 흐름)
    {
      final inviteAsync =
          ref.watch(myPendingInviteForLeagueProvider(league.id));
      final partStatus = ref.watch(myParticipantStatusProvider(league.id));
      final invite = inviteAsync.valueOrNull;
      final pStatus = partStatus.valueOrNull;
      if (invite != null && pStatus != 'approved') {
        return SafeArea(
          minimum: const EdgeInsets.only(bottom: 16),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 0),
            child: _InviteResponseSection(invite: invite, league: league),
          ),
        );
      }
    }

    // ── 진행중: 참가자에게만 카메라 버튼 (순위·블라인드 탭에서만) ─────
    // 끝나는 시각이 지나면 버튼 대신 한 줄 안내 (catchBarMode).
    if (league.status == 'in_progress') {
      if (!showCatchButton) return const SizedBox.shrink();
      return ref.watch(myParticipantStatusProvider(league.id)).when(
        data: (status) {
          final now = DateTime.now();
          return leagueCatchBar(
            mode: catchBarMode(
              league: league,
              isApprovedParticipant: status == 'approved',
              now: now,
            ),
            league: league,
            now: now,
            // 찍은 사진은 먼저 보관함에 들어가고, 저장됨 시트에서
            // 한 장 더·바꾸기·길이 입력을 고른다.
            onCapture: () => startCaptureFlow(context, ref,
                target: CaptureTarget.league(league)),
          );
        },
        loading: () => const SizedBox.shrink(),
        error: (_, __) => const SizedBox.shrink(),
      );
    }

    // ── 모집중: 참가 신청 / 참가 취소 ────────────────
    return SafeArea(
      minimum: const EdgeInsets.only(bottom: 16),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 0),
        child: ref.watch(myParticipantStatusProvider(league.id)).when(
          data: (status) {
            // 승인 대기 중 → 안내 + 취소 버튼
            if (status == 'pending') {
              return Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
                    decoration: BoxDecoration(
                      color: AppColors.warning.withValues(alpha: 0.12),
                      borderRadius: AppRadius.brMd,
                    ),
                    child: Row(
                      children: [
                        Icon(LucideIcons.clock, size: AppIconSize.md, color: AppColors.warning),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            '호스트 승인을 기다리는 중입니다',
                            style: AppTextStyles.bodySm.copyWith(fontWeight: FontWeight.w600),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 8),
                  AppButton(
                    fullWidth: true,
                    label: '신청 취소',
                    onPressed: cancelling ? null : onCancelJoin,
                    variant: AppButtonVariant.outline,
                    tone: AppButtonTone.error,
                    loading: cancelling,
                  ),
                ],
              );
            }
            // 거절·강퇴된 상태 → 비활성 안내
            if (status == 'rejected') {
              return Container(
                width: double.infinity,
                height: 54,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: AppColors.danger.withValues(alpha: 0.08),
                  borderRadius: AppRadius.brMd,
                ),
                child: Text(
                  '참가가 거절되었습니다',
                  style: AppTextStyles.body.copyWith(fontWeight: FontWeight.w600, color: AppColors.danger),
                ),
              );
            }
            if (status == 'approved') {
              // 참가 완료 상태 → 취소 버튼
              return AppButton(
                fullWidth: true,
                label: '참가 취소',
                onPressed: cancelling ? null : onCancelJoin,
                variant: AppButtonVariant.outline,
                tone: AppButtonTone.error,
                loading: cancelling,
              );
            }
            // 미참가 → 비공개 리그.
            if (!league.isPublic) {
              // 개설자는 자기 리그에 그냥 들어간다. 예전에는 호스트에게도
              // '초대받은 사람만' 이 떠서 자기 리그에 못 들어갔다.
              if (isHost) {
                return AppButton(
                  fullWidth: true,
                  label: '참가하기',
                  onPressed: joining ? null : onJoin,
                  loading: joining,
                );
              }
              // 비공개 리그는 비번방이다. 초대 전용 모드는 없앴다 —
              // 두 갈래를 두면 설명할 것도, 빈 화면도 하나씩 늘어난다.
              // 초대는 그대로 쓸 수 있다(초대받은 사람은 비번 없이 들어온다).
              return AppButton(
                fullWidth: true,
                label: '비밀번호 입력하고 참가',
                onPressed: joining ? null : onJoinWithPassword,
                loading: joining,
              );
            }
            // 미참가 → 정원 초과 여부 확인
            final isFull = league.maxParticipants > 0 &&
                league.participantsCount >= league.maxParticipants;
            if (isFull) {
              return AppButton(
                fullWidth: true,
                label: '모집 마감',
                onPressed: null,
                disabledColor:
                    isDark ? AppColors.surface3 : AppColors.lightDivider,
                disabledLabelColor:
                    isDark ? AppColors.textSecondary : AppColors.lightTextSub,
              );
            }
            return AppButton(
              fullWidth: true,
              label: '참가 신청하기',
              onPressed: joining ? null : onJoin,
              loading: joining,
            );
          },
          loading: () => const AppButton(
            fullWidth: true,
            label: '참가 신청하기',
            onPressed: null,
            loading: true,
          ),
          error: (_, __) => AppButton(
            fullWidth: true,
            label: '참가 신청하기',
            onPressed: onJoin,
          ),
        ),
      ),
    );
  }
}

// ── 초대 수락/거절 섹션 ────────────────────────────────
class _InviteResponseSection extends ConsumerStatefulWidget {
  const _InviteResponseSection({required this.invite, required this.league});
  final LeagueInvite invite;
  final League league;

  @override
  ConsumerState<_InviteResponseSection> createState() =>
      _InviteResponseSectionState();
}

class _InviteResponseSectionState
    extends ConsumerState<_InviteResponseSection> {
  bool _busy = false;

  Future<void> _respond(bool accept) async {
    setState(() => _busy = true);
    try {
      await ref
          .read(leagueInviteRepositoryProvider)
          .respondInvite(widget.invite.id, accept: accept);
      ref.invalidate(myPendingInviteForLeagueProvider(widget.league.id));
      ref.invalidate(receivedLeagueInvitesProvider);
      if (accept) {
        ref.invalidate(myParticipantStatusProvider(widget.league.id));
        ref.invalidate(isJoinedProvider(widget.league.id));
        ref.invalidate(leagueDetailProvider(widget.league.id));
        ref.invalidate(leagueRankingProvider(widget.league.id));
      }
      if (mounted) {
        AppSnackBar.success(
          context,
          accept ? '초대를 수락했어요! 🎣' : '초대를 거절했어요',
        );
      }
    } catch (e) {
      if (mounted) AppSnackBar.error(context, _humanize(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  String _humanize(Object e) {
    final s = e.toString();
    final m = RegExp(r'message:\s*([^,}]+)').firstMatch(s);
    if (m != null) return m.group(1)!.trim();
    return s;
  }

  @override
  Widget build(BuildContext context) {
    final accent = context.accentColor;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
          decoration: BoxDecoration(
            color: accent.withValues(alpha: 0.10),
            borderRadius: AppRadius.brMd,
          ),
          child: Row(
            children: [
              Icon(LucideIcons.mail, size: AppIconSize.md, color: accent),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  '이 리그에 초대받았어요',
                  style:
                      AppTextStyles.bodySm.copyWith(fontWeight: FontWeight.w700),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: AppButton(
                label: '거절',
                onPressed: _busy ? null : () => _respond(false),
                variant: AppButtonVariant.outline,
                tone: AppButtonTone.error,
                loading: _busy,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              flex: 2,
              child: AppButton(
                label: '수락하고 참가',
                onPressed: _busy ? null : () => _respond(true),
                loading: _busy,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

// ── 룰 레이블 헬퍼 ───────────────────────────────────────
String _ruleLabel(League league) {
  if (league.rule == '마릿수') return '마릿수';
  final limit = league.catchLimit;
  final limitStr = limit == 0 ? '전체' : '${limit}마리';
  switch (league.rule) {
    case '최대어':   return '$limitStr 최대어';
    case '합산 길이': return '$limitStr 합산 길이';
    case '무게':     return '$limitStr 무게 합산';
    default:        return '$limitStr ${league.rule}';
  }
}
