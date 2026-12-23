import 'package:flutter/material.dart';
import '../../../../core/utils/entry_fee.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/confirm_dialog.dart';
import '../../../../core/widgets/slide_to_confirm.dart';
import '../../../../core/widgets/user_avatar.dart';
import '../../data/league_model.dart';
import '../../data/league_end_time.dart';
import '../../data/league_repository.dart';
import '../../../auth/data/auth_repository.dart';
import '../../../my_league/data/my_league_repository.dart';
import '../../../ranking/data/score_cache_invalidation.dart';
import 'league_create_screen.dart';
import 'league_invite_screen.dart';
import '../../../../core/widgets/app_snack_bar.dart';
import '../../../../core/extensions/theme_extensions.dart';
import '../widgets/catch_review_tab.dart';
import '../widgets/league_ranking_tab.dart';
import '../../../../core/widgets/app_app_bar.dart';
import '../../../../core/theme/app_icon_size.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/widgets/app_tappable.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_radius.dart';
import '../widgets/league_load_error.dart';
import '../../../../core/utils/load_error_text.dart';

// ─────────────────────────────────────────────────────────────────
//  상태 enum
// ─────────────────────────────────────────────────────────────────

enum LeagueManageStatus { upcoming, live, ended }

/// 액션 영역에 띄울 문구. 취소된 대회를 "종료" 라고 말하지 않는다.
///
/// 권한은 종료와 같게 다루지만(심사·추방·삭제 불가) 문구는 달라야 한다 —
/// 중간에 엎어진 대회를 "종료되었습니다" 라고 하면 결과가 확정된 것처럼
/// 보인다.
String leagueEndedNotice({required bool isCanceled}) =>
    isCanceled ? '대회가 취소되었습니다' : '대회가 종료되었습니다';

/// 호스트가 대회를 끝낼 때 묻는 말.
///
/// 인터넷이 안 되는 곳에서 찍은 조과는 아직 참가자 폰에 있을 수 있다.
/// 종료하면 그 조과는 순위에 못 들어가므로, 서두르지 않아도 자동으로 종료된다는
/// 것도 알린다 (2026-12-16). 그 시각은 서버가 계산해 준 [autoEndAt] 으로 적는다 —
/// 규칙(끝나는 날 23:59)이 서버에서 바뀌어도 맞게 (2026-12-22). 블라인드 리그는
/// 종료 = 결과 공개라서 그것도 알린다.
String leagueEndConfirmText({
  DateTime? autoEndAt,
  required bool isBlind,
  required DateTime now,
}) {
  final auto = autoEndAt == null
      ? '종료하지 않아도 자동으로 종료됩니다.\n\n'
      : !now.isBefore(autoEndAt)
          ? '종료하지 않아도 곧 자동으로 종료됩니다.\n\n'
          : '종료하지 않아도 ${formatAutoEnd(autoEndAt, now)}에 자동으로 종료됩니다.\n\n';
  return '대회를 종료하면 더 이상 조과를 등록할 수 없고\n최종 결과가 확정됩니다.\n\n'
      '인터넷이 안 되는 곳에서 찍어 아직 올리지 못한 참가자가 있을 수 있습니다.\n'
      '$auto'
      '${isBlind ? '블라인드 리그라서 종료하면 참가자에게 결과가 공개됩니다.\n\n' : ''}'
      '지금 종료하시겠습니까?';
}

/// 순위 탭 이름. 취소된 대회에는 **확정된 결과가 없다.**
///
/// 취소 전에 올린 조과는 남아 있어서 순위 자체는 보여주지만, '최종' 이라고
/// 부르면 거짓이다.
String leagueManageRankingTabLabel({required bool isCanceled}) =>
    isCanceled ? '순위' : '최종 순위';

LeagueManageStatus _statusFromString(String s) {
  switch (s) {
    case 'in_progress': return LeagueManageStatus.live;
    // 취소된 리그는 종료와 같은 권한(심사·추방·삭제 불가)으로 다룬다.
    // 뱃지 문구만 _StatusCard 에서 isCanceled 로 구분한다.
    case 'completed':
    case 'canceled':    return LeagueManageStatus.ended;
    default:            return LeagueManageStatus.upcoming;
  }
}

// ─────────────────────────────────────────────────────────────────
//  UI 참가자 모델 (표시용)
// ─────────────────────────────────────────────────────────────────

class _Participant {
  _Participant({
    required this.id,
    required this.name,
    required this.username,
    required this.joinDate,
    this.avatarUrl,
    this.record,
    this.rank,
    this.isPending = false,
  });
  final String id, name, username, joinDate;
  final String? avatarUrl;
  final String? record;
  final int? rank;
  final bool isPending;
}

List<_Participant> _rankEntriesToParticipants(List<LeagueRankEntry> entries) {
  return entries.asMap().entries.map((e) {
    final idx = e.key;
    final entry = e.value;
    final hasRecord = entry.bestLength != null && entry.bestLength! > 0;
    return _Participant(
      id: entry.userId,
      name: entry.username,
      username: entry.username,
      avatarUrl: entry.avatarUrl,
      joinDate: '-',
      record: hasRecord ? '${entry.bestLength!.toStringAsFixed(1)}cm' : null,
      rank: hasRecord ? idx + 1 : null,
    );
  }).toList();
}

List<_Participant> _pendingEntriesToParticipants(List<LeaguePendingEntry> entries) {
  return entries.map((e) => _Participant(
    id: e.userId,
    name: e.username,
    username: e.username,
    avatarUrl: e.avatarUrl,
    joinDate: DateFormat('MM.dd').format(e.joinedAt),
    isPending: true,
  )).toList();
}

// ─────────────────────────────────────────────────────────────────
//  메인 화면
// ─────────────────────────────────────────────────────────────────

class LeagueManageScreen extends ConsumerStatefulWidget {
  const LeagueManageScreen({super.key, required this.leagueId});
  final String leagueId;

  @override
  ConsumerState<LeagueManageScreen> createState() => _LeagueManageScreenState();
}

class _LeagueManageScreenState extends ConsumerState<LeagueManageScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tab;

  @override
  void initState() {
    super.initState();
    _tab = TabController(length: 2, vsync: this);
  }

  @override
  void dispose() {
    _tab.dispose();
    super.dispose();
  }

  // ── DB 액션들 ──────────────────────────────────────────────────

  void _startLeague() async {
    // 혼자서는 대회가 아니다. 서버도 같은 값으로 막지만(트리거), 눌러 놓고
    // 오류를 보는 것보다 누르기 전에 알려 주는 편이 낫다.
    final approved = ref
            .read(leagueDetailProvider(widget.leagueId))
            .valueOrNull
            ?.participantsCount ??
        0;
    if (approved < kMinLeagueParticipants) {
      AppSnackBar.warning(
        context,
        '참가자가 $kMinLeagueParticipants명 이상이어야 시작할 수 있어요. '
        '(현재 $approved명)',
      );
      return;
    }

    final confirmed = await showConfirmDialog(
      context,
      title: '대회 시작',
      content: '대회를 시작하면 참가자들에게 알림이 전송되고\n순위표가 활성화됩니다.\n\n지금 시작하시겠습니까?',
      confirmText: '대회 시작',
      confirmColor: AppColors.live,
    );
    if (!confirmed || !mounted) return;
    await ref.read(leagueRepositoryProvider).updateLeagueStatus(widget.leagueId, 'in_progress');
    ref.invalidate(leagueDetailProvider(widget.leagueId));
    ref.invalidate(leagueRankingProvider(widget.leagueId));
    if (mounted) {
            AppSnackBar.success(context, '🎣 대회가 시작되었습니다!');
    }
  }

  void _endLeague() async {
    final league = ref.read(leagueDetailProvider(widget.leagueId)).valueOrNull;
    final confirmed = await showConfirmDialog(
      context,
      title: '대회 종료',
      content: leagueEndConfirmText(
        autoEndAt: league?.autoEndAt,
        isBlind: league?.isBlind ?? false,
        now: DateTime.now(),
      ),
      confirmText: '대회 종료',
      confirmColor: Colors.grey[700],
    );
    if (!confirmed || !mounted) return;
    await ref.read(leagueRepositoryProvider).updateLeagueStatus(widget.leagueId, 'completed');
    ref.invalidate(leagueDetailProvider(widget.leagueId));
    ref.invalidate(leagueRankingProvider(widget.leagueId));
    invalidateScoreCaches(ref);
    if (mounted) {
            AppSnackBar.info(context, '대회가 종료되었습니다. 최종 결과가 확정됩니다.');
    }
  }

  void _kickParticipant(_Participant p) async {
    try {
      await ref.read(leagueRepositoryProvider).removeParticipant(widget.leagueId, p.id);
      ref.invalidate(leagueRankingProvider(widget.leagueId));
      ref.invalidate(leagueDetailProvider(widget.leagueId));
      if (mounted) {
                AppSnackBar.info(context, '${p.name} 님이 추방되었습니다.');
      }
    } catch (e) {
      if (mounted) {
                AppSnackBar.error(context, actionErrorText(e, failed: '내보내지 못했어요.'));
      }
    }
  }

  void _approvePending(_Participant p) async {
    await ref.read(leagueRepositoryProvider)
        .approveParticipant(widget.leagueId, p.id);
    ref.invalidate(leaguePendingProvider(widget.leagueId));
    ref.invalidate(leagueRankingProvider(widget.leagueId));
    ref.invalidate(leagueDetailProvider(widget.leagueId));
    if (mounted) {
            AppSnackBar.success(context, '${p.name} 님의 참가 신청을 수락했습니다.');
    }
  }

  void _rejectPending(_Participant p) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('참가 신청 거절'),
        content: Text('${p.name} 님의 참가 신청을 거절하시겠습니까?\n거절된 사용자는 다시 신청해야 합니다.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('취소'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: TextButton.styleFrom(foregroundColor: AppColors.danger),
            child: const Text('거절'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    await ref.read(leagueRepositoryProvider)
        .removeParticipant(widget.leagueId, p.id);
    ref.invalidate(leaguePendingProvider(widget.leagueId));
    ref.invalidate(leagueDetailProvider(widget.leagueId));
    if (mounted) {
      AppSnackBar.info(context, '${p.name} 님의 참가 신청을 거절했습니다.');
    }
  }

  /// 리그 삭제 / 취소.
  ///
  /// 조과나 다른 참가자가 있는 리그는 삭제하지 않고 '취소됨' 으로 돌린다.
  /// 삭제해버리면 참가자들의 기록이 사라지고, 과거에는 남은 조과의
  /// league_id 가 비워져 공개 피드로 유출되기도 했다.
  Future<void> _deleteLeague(BuildContext context, League league) async {
    if (league.status == 'completed') {
      AppSnackBar.error(context, '종료된 리그는 삭제할 수 없습니다.\n참가자 전적 데이터가 보호됩니다.');
      return;
    }

    final repo = ref.read(leagueRepositoryProvider);

    bool canDelete;
    try {
      canDelete = await repo.canDeleteLeague(league.id, league.hostId);
    } catch (e) {
      if (!context.mounted) return;
      AppSnackBar.error(context, actionErrorText(e, failed: '확인하지 못했어요.'));
      return;
    }
    if (!context.mounted) return;

    if (canDelete) {
      _confirmHardDelete(context, league, repo);
    } else {
      _confirmCancel(context, league, repo);
    }
  }

  /// 기록이 전혀 없는 리그 → 완전 삭제.
  void _confirmHardDelete(
    BuildContext context,
    League league,
    LeagueRepository repo,
  ) {
    showDeleteConfirmSheet(
      context,
      title: '리그 삭제',
      content: '"${league.title}"\n\n등록된 조과와 참가자가 없어 완전히 삭제됩니다.',
      onConfirmed: () async {
        final navigator = Navigator.of(context);
        try {
          await repo.deleteLeague(league.id);
          ref.invalidate(myLeaguesProvider);
          ref.invalidate(leaguesProvider);
          if (context.mounted) {
            AppSnackBar.success(context, '리그가 삭제되었습니다.');
            navigator.pop();
          }
        } catch (e) {
          if (context.mounted) {
            AppSnackBar.error(context, actionErrorText(e, failed: '삭제하지 못했어요.'));
          }
        }
      },
    );
  }

  /// 조과·참가자가 있는 리그 → 취소(기록 보존).
  void _confirmCancel(
    BuildContext context,
    League league,
    LeagueRepository repo,
  ) {
    showDeleteConfirmSheet(
      context,
      title: '리그 취소',
      content: '"${league.title}"\n\n'
          '이미 등록된 조과나 참가자가 있어 삭제할 수 없습니다.\n'
          '대신 리그를 취소하면 더 이상 진행되지 않고, 참가자들의 기록은 그대로 보존됩니다.',
      slideLabel: '밀어서 취소',
      icon: LucideIcons.ban,
      onConfirmed: () async {
        final navigator = Navigator.of(context);
        try {
          await repo.cancelLeague(league.id);
          ref.invalidate(myLeaguesProvider);
          ref.invalidate(leaguesProvider);
          ref.invalidate(leagueDetailProvider(widget.leagueId));
          if (context.mounted) {
            AppSnackBar.success(context, '리그가 취소되었습니다.');
            navigator.pop();
          }
        } catch (e) {
          if (context.mounted) {
            AppSnackBar.error(context, actionErrorText(e, failed: '취소하지 못했어요.'));
          }
        }
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final sub = context.isDark ? AppColors.textSecondary : AppColors.lightTextSub;
    final cardBg = context.isDark ? AppColors.surface1 : Colors.white;
    final divColor = context.isDark ? AppColors.surface3 : AppColors.lightDivider;
    final bg = context.isDark ? AppColors.bg : AppColors.lightBg;

    // leagueDetailProvider만 watch — ranking/pending은 각 탭 ConsumerWidget이 담당
    final leagueAsync = ref.watch(leagueDetailProvider(widget.leagueId));

    return leagueAsync.when(
      loading: () => const Scaffold(body: Center(child: CircularProgressIndicator())),
      error: (e, _) => LeagueLoadError(error: e),
      data: (league) {
        final status = _statusFromString(league.status);
        final dateRange =
            '${DateFormat('yyyy.MM.dd').format(league.startTime)} ~ ${DateFormat('MM.dd').format(league.endTime)}';

        return Scaffold(
          backgroundColor: bg,
          appBar: AppAppBar(
            title: '대회 관리',
            actions: [
              if (league.status != 'completed' && league.status != 'canceled')
                TextButton(
                  onPressed: () => _deleteLeague(context, league),
                  child: Text('리그삭제',
                      style: AppTextStyles.body.copyWith(color: AppColors.danger, fontWeight: FontWeight.w700)),
                ),
              TextButton(
                onPressed: () async {
                  await Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => LeagueCreateScreen(league: league),
                    ),
                  );
                  ref.invalidate(leagueDetailProvider(widget.leagueId));
                },
                child: Text('수정',
                    style: AppTextStyles.body.copyWith(color: context.accentColor, fontWeight: FontWeight.w700)),
              ),
            ],
          ),
          body: Column(
            children: [

              // ── 대회 정보 카드 ──────────────────────────────────
              _StatusCard(
                status: status,
                isCanceled: league.status == 'canceled',
                name: league.title,
                location: league.location,
                dateRange: dateRange,
                rule: league.rule,
                maxParticipants: league.maxParticipants,
                fee: league.entryFee,
                // leagueDetailProvider에서 직접 가져옴 (rankingProvider 불필요)
                currentParticipants: league.participantsCount,
                isDark: context.isDark,
                accent: context.accentColor,
                sub: sub,
                cardBg: cardBg,
                divColor: divColor,
                onStart: _startLeague,
                onEnd: _endLeague,
              ),

              // ── 팀 관리 (팀전 리그만, 끝나기 전까지) ────────────
              //
              // 끝난 뒤에는 숨긴다. 팀 점수는 현재 team_id 로 실시간
              // 집계되므로, 종료 후 셔플 한 번이면 끝난 대회의 팀 순위가
              // 뒤집힌다. 서버도 막지만(trg_lock_team_after_end) 버튼이
              // 보이면 누르고 오류를 보게 된다.
              if (league.isTeamMode && status != LeagueManageStatus.ended)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                  child: AppButton(
                    fullWidth: true,
                    label: '팀 관리',
                    variant: AppButtonVariant.outline,
                    onPressed: () =>
                        context.push('/league/teams/${widget.leagueId}'),
                  ),
                ),

              // ── 유저 초대 버튼 (@아이디) ─────────────────────────
              // 공개·비공개 모두 동일하게 @user_key 초대 화면으로.
              if (status != LeagueManageStatus.ended)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                  child: AppButton(
                    label: '유저 초대',
                    variant: AppButtonVariant.outline,
                    // AppButton 기본값이 fullWidth: false 라, 빼면 글자 폭
                    // 만큼만 그려져 위아래 전체폭 요소들 사이에서 작아 보인다.
                    fullWidth: true,
                    onPressed: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => LeagueInviteScreen(
                            leagueId: league.id,
                            leagueTitle: league.title,
                            inviterUsername: league.hostUsername,
                          ),
                        ),
                      );
                    },
                  ),
                ),

              // ── 탭바 ───────────────────────────────────────────
              Container(
                color: context.isDark ? AppColors.bg : AppColors.lightBg,
                child: TabBar(
                  controller: _tab,
                  tabs: status == LeagueManageStatus.live
                      ? const [
                          Tab(text: '실시간 순위'),
                          Tab(text: '심사'),
                        ]
                      : status == LeagueManageStatus.ended
                          ? [
                              Tab(text: leagueManageRankingTabLabel(
                                  isCanceled: league.status == 'canceled')),
                              const Tab(text: '참가자 목록'),
                            ]
                          : [
                              _RankingTabLabel(leagueId: widget.leagueId),
                              _PendingTabLabel(leagueId: widget.leagueId),
                            ],
                ),
              ),

              // ── 탭 콘텐츠 ──────────────────────────────────────
              Expanded(
                child: TabBarView(
                  controller: _tab,
                  children: status == LeagueManageStatus.live
                      ? [
                          // 진행 중: 실시간 순위 + 심사
                          LeagueRankingTab(
                            league: league,
                            isDark: context.isDark,
                            accent: context.accentColor,
                          ),
                          CatchReviewTab(leagueId: widget.leagueId),
                        ]
                      : status == LeagueManageStatus.ended
                          ? [
                              // 종료: 최종 순위 + 참가자 목록
                              LeagueRankingTab(
                                league: league,
                                isDark: context.isDark,
                                accent: context.accentColor,
                              ),
                              _RankingTabBody(
                                leagueId: widget.leagueId,
                                status: status,
                                isDark: context.isDark,
                                accent: context.accentColor,
                                sub: sub,
                                cardBg: cardBg,
                                divColor: divColor,
                                onKick: (_) {},
                                onRefresh: () async {
                                  ref.invalidate(leagueRankingProvider(widget.leagueId));
                                  ref.invalidate(leagueDetailProvider(widget.leagueId));
                                },
                              ),
                            ]
                          : [
                              // 모집 중: 참가자 관리 + 참가 신청
                              _RankingTabBody(
                                leagueId: widget.leagueId,
                                status: status,
                                isDark: context.isDark,
                                accent: context.accentColor,
                                sub: sub,
                                cardBg: cardBg,
                                divColor: divColor,
                                onKick: _kickParticipant,
                                onRefresh: () async {
                                  ref.invalidate(leagueRankingProvider(widget.leagueId));
                                  ref.invalidate(leagueDetailProvider(widget.leagueId));
                                },
                              ),
                              _PendingTabBody(
                                leagueId: widget.leagueId,
                                isDark: context.isDark,
                                accent: context.accentColor,
                                sub: sub,
                                cardBg: cardBg,
                                divColor: divColor,
                                onApprove: _approvePending,
                                onReject: _rejectPending,
                                onRefresh: () async {
                                  ref.invalidate(leaguePendingProvider(widget.leagueId));
                                  ref.invalidate(leagueDetailProvider(widget.leagueId));
                                },
                              ),
                            ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

// ─────────────────────────────────────────────────────────────────
//  탭 라벨 ConsumerWidget — leagueRankingProvider 전용
// ─────────────────────────────────────────────────────────────────

class _RankingTabLabel extends ConsumerWidget {
  const _RankingTabLabel({required this.leagueId});
  final String leagueId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final count = ref.watch(leagueRankingProvider(leagueId)).maybeWhen(
      data: (entries) => entries.length,
      orElse: () => 0,
    );
    return Tab(text: '참가자 관리 ($count명)');
  }
}

// ─────────────────────────────────────────────────────────────────
//  탭 라벨 ConsumerWidget — leaguePendingProvider 전용
// ─────────────────────────────────────────────────────────────────

class _PendingTabLabel extends ConsumerWidget {
  const _PendingTabLabel({required this.leagueId});
  final String leagueId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final pending = ref.watch(leaguePendingProvider(leagueId)).maybeWhen(
      data: (entries) => entries,
      orElse: () => <LeaguePendingEntry>[],
    );
    return Tab(
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text('참가 신청'),
          if (pending.isNotEmpty) ...[
            const SizedBox(width: 6),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(
                color: AppColors.live,
                borderRadius: AppRadius.brSm,
              ),
              child: Text(
                '${pending.length}',
                style: AppTextStyles.label.copyWith(color: Colors.white),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────
//  탭 바디 ConsumerWidget — leagueRankingProvider 전용
// ─────────────────────────────────────────────────────────────────

class _RankingTabBody extends ConsumerWidget {
  const _RankingTabBody({
    required this.leagueId,
    required this.status,
    required this.isDark,
    required this.accent,
    required this.sub,
    required this.cardBg,
    required this.divColor,
    required this.onKick,
    required this.onRefresh,
  });
  final String leagueId;
  final LeagueManageStatus status;
  final bool isDark;
  final Color accent, sub, cardBg, divColor;
  final void Function(_Participant) onKick;
  final Future<void> Function() onRefresh;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final participants = ref.watch(leagueRankingProvider(leagueId)).maybeWhen(
      data: (entries) => _rankEntriesToParticipants(entries),
      orElse: () => <_Participant>[],
    );
    return _ParticipantsTab(
      participants: participants,
      status: status,
      isDark: isDark,
      accent: accent,
      sub: sub,
      cardBg: cardBg,
      divColor: divColor,
      onKick: onKick,
      onRefresh: onRefresh,
    );
  }
}

// ─────────────────────────────────────────────────────────────────
//  탭 바디 ConsumerWidget — leaguePendingProvider 전용
// ─────────────────────────────────────────────────────────────────

class _PendingTabBody extends ConsumerWidget {
  const _PendingTabBody({
    required this.leagueId,
    required this.isDark,
    required this.accent,
    required this.sub,
    required this.cardBg,
    required this.divColor,
    required this.onApprove,
    required this.onReject,
    required this.onRefresh,
  });
  final String leagueId;
  final bool isDark;
  final Color accent, sub, cardBg, divColor;
  final void Function(_Participant) onApprove;
  final void Function(_Participant) onReject;
  final Future<void> Function() onRefresh;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final pending = ref.watch(leaguePendingProvider(leagueId)).maybeWhen(
      data: (entries) => _pendingEntriesToParticipants(entries),
      orElse: () => <_Participant>[],
    );
    return _PendingTab(
      pending: pending,
      isDark: isDark,
      accent: accent,
      sub: sub,
      cardBg: cardBg,
      divColor: divColor,
      onApprove: onApprove,
      onReject: onReject,
      onRefresh: onRefresh,
    );
  }
}

// ─────────────────────────────────────────────────────────────────
//  대회 상태 카드
// ─────────────────────────────────────────────────────────────────

class _StatusCard extends StatelessWidget {
  const _StatusCard({
    required this.status,
    required this.isCanceled,
    required this.name,
    required this.location,
    required this.dateRange,
    required this.rule,
    required this.maxParticipants,
    required this.fee,
    required this.currentParticipants,
    required this.isDark,
    required this.accent,
    required this.sub,
    required this.cardBg,
    required this.divColor,
    required this.onStart,
    required this.onEnd,
  });

  final LeagueManageStatus status;
  final bool isCanceled;
  final String name, location, dateRange, rule;
  final int maxParticipants, fee, currentParticipants;
  final bool isDark;
  final Color accent, sub, cardBg, divColor;
  final VoidCallback onStart, onEnd;

  @override
  Widget build(BuildContext context) {
    final (statusLabel, statusColor) = isCanceled
        ? ('취소됨', sub)
        : switch (status) {
            LeagueManageStatus.upcoming => ('진행 예정', accent),
            LeagueManageStatus.live     => ('진행중', AppColors.live),
            LeagueManageStatus.ended    => ('종료', sub),
          };

    return Container(
      margin: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: AppRadius.brLg,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.2 : 0.04),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [

          // 상태 뱃지 + 대회명
          Row(
            children: [
              _StatusBadge(label: statusLabel, color: statusColor,
                  showDot: status == LeagueManageStatus.live),
              const SizedBox(width: 10),
              Expanded(
                child: Text(name,
                    style: AppTextStyles.body.copyWith(fontWeight: FontWeight.w700),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis),
              ),
            ],
          ),
          const SizedBox(height: 6),

          // 장소 + 날짜
          Text('$location  ·  $dateRange',
              style: AppTextStyles.bodySm.copyWith(color: sub),
              maxLines: 1,
              overflow: TextOverflow.ellipsis),
          const SizedBox(height: 14),

          // 정보 칩 3개
          Row(
            children: [
              _filledChip(LucideIcons.users,
                  '$currentParticipants/$maxParticipants명', accent),
              const SizedBox(width: 8),
              _filledChip(LucideIcons.banknote, formatEntryFee(fee), accent),
            ],
          ),
          const SizedBox(height: 14),

          // 액션 버튼
          if (status == LeagueManageStatus.upcoming)
            _StartButton(onPressed: onStart)
          else if (status == LeagueManageStatus.live)
            _EndButton(onPressed: onEnd)
          else
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: 14),
              decoration: BoxDecoration(
                color: isDark ? AppColors.surface1 : AppColors.lightBg,
                borderRadius: AppRadius.brMd,
              ),
              child: Center(
                child: Text(leagueEndedNotice(isCanceled: isCanceled),
                    style: AppTextStyles.body.copyWith(fontWeight: FontWeight.w600, color: sub)),
              ),
            ),
        ],
      ),
    );
  }
}

class _StatusBadge extends StatelessWidget {
  const _StatusBadge({
    required this.label,
    required this.color,
    required this.showDot,
  });
  final String label;
  final Color color;
  final bool showDot;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: AppRadius.brXs,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (showDot) ...[
            Container(
              width: 6, height: 6,
              decoration: BoxDecoration(color: color, shape: BoxShape.circle),
            ),
            const SizedBox(width: 5),
          ],
          Text(label,
              style: AppTextStyles.bodySm.copyWith(fontWeight: FontWeight.w700, color: color)),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────
//  참가자 관리 탭
// ─────────────────────────────────────────────────────────────────

class _ParticipantsTab extends StatelessWidget {
  const _ParticipantsTab({
    required this.participants,
    required this.status,
    required this.isDark,
    required this.accent,
    required this.sub,
    required this.cardBg,
    required this.divColor,
    required this.onKick,
    required this.onRefresh,
  });

  final List<_Participant> participants;
  final LeagueManageStatus status;
  final bool isDark;
  final Color accent, sub, cardBg, divColor;
  final void Function(_Participant) onKick;
  final Future<void> Function() onRefresh;

  @override
  Widget build(BuildContext context) {
    if (participants.isEmpty) {
      return RefreshIndicator(
        onRefresh: onRefresh,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          children: [
            SizedBox(
              height: MediaQuery.of(context).size.height * 0.5,
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Container(
                    width: 72, height: 72,
                    decoration: BoxDecoration(
                      color: sub.withValues(alpha: 0.08),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(LucideIcons.users, size: 36, color: sub),
                  ),
                  const SizedBox(height: 16),
                  Text('참가자가 없습니다',
                      style: AppTextStyles.body.copyWith(fontWeight: FontWeight.w600, color: sub)),
                  const SizedBox(height: 6),
                  Text('초대 버튼을 눌러 참가자를 초대해보세요',
                      style: AppTextStyles.bodySm.copyWith(color: sub.withValues(alpha: 0.7))),
                ],
              ),
            ),
          ],
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: onRefresh,
      child: ListView.separated(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      itemCount: participants.length,
      separatorBuilder: (_, __) => const Divider(height: 1),
      itemBuilder: (_, i) {
        final p = participants[i];
        return _ParticipantRow(
          participant: p,
          rank: i + 1,
          status: status,
          isDark: isDark,
          accent: accent,
          sub: sub,
          onKick: () => onKick(p),
        );
      },
      ),
    );
  }
}

class _ParticipantRow extends ConsumerWidget {
  const _ParticipantRow({
    required this.participant,
    required this.rank,
    required this.status,
    required this.isDark,
    required this.accent,
    required this.sub,
    required this.onKick,
  });

  final _Participant participant;
  final int rank;
  final LeagueManageStatus status;
  final bool isDark;
  final Color accent, sub;
  final VoidCallback onKick;

  Color get _rankColor {
    if (rank == 1) return AppColors.gold;
    if (rank == 2) return AppColors.silver;
    if (rank == 3) return AppColors.bronze;
    return accent;
  }

  String get _rankLabel {
    if (rank == 1) return '1위';
    if (rank == 2) return '2위';
    if (rank == 3) return '3위';
    return '$rank위';
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final canKick = status != LeagueManageStatus.ended;
    final currentUserId = ref.watch(currentUserProvider)?.id;
    final isMe = currentUserId == participant.id;

    return AppTappable(
      onTap: isMe ? null : () => context.push('/user/${participant.id}'),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Row(
          children: [
            // 프로필 아바타
            Stack(
              clipBehavior: Clip.none,
              children: [
                UserAvatar(
                  username: participant.name,
                  avatarUrl: participant.avatarUrl,
                  radius: 22,
                  isDark: isDark,
                ),
                if (status != LeagueManageStatus.upcoming && rank <= 3)
                  Positioned(
                    bottom: -4, right: -4,
                    child: Container(
                      width: 18, height: 18,
                      decoration: BoxDecoration(
                        color: _rankColor,
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: isDark ? AppColors.bg : Colors.white,
                          width: 1.5,
                        ),
                      ),
                      child: Center(
                        child: Text(
                          '$rank',
                          style: AppTextStyles.label.copyWith(color: Colors.white),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(participant.name,
                          style: AppTextStyles.body.copyWith(fontWeight: FontWeight.w700)),
                      if (isMe) ...[
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                          decoration: BoxDecoration(
                            color: accent.withValues(alpha: 0.15),
                            borderRadius: AppRadius.brXs,
                          ),
                          child: Text('나', style: AppTextStyles.label.copyWith(color: accent)),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 2),
                  if (status == LeagueManageStatus.upcoming)
                    Text('참가 신청', style: AppTextStyles.bodySm.copyWith(color: sub))
                  else if (participant.record != null)
                    Text(participant.record!,
                        style: AppTextStyles.bodySm.copyWith(fontWeight: FontWeight.w600, color: _rankColor))
                  else
                    Text('조과 없음', style: AppTextStyles.bodySm.copyWith(color: sub)),
                ],
              ),
            ),
            // 순위 칩 (모집중엔 숨김)
            if (status != LeagueManageStatus.upcoming)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: _rankColor.withValues(alpha: 0.1),
                  borderRadius: AppRadius.brXs,
                ),
                child: Text(
                  _rankLabel,
                  style: AppTextStyles.bodySm.copyWith(fontWeight: FontWeight.w700, color: _rankColor),
                ),
              ),
            if (canKick && !isMe) ...[
              const SizedBox(width: 4),
              IconButton(
                onPressed: () => showDeleteConfirmSheet(
                  context,
                  title: '참가자 추방',
                  content: '${participant.name} 님을\n대회에서 추방하시겠습니까?',
                  slideLabel: '밀어서 추방',
                  onConfirmed: onKick,
                ),
                icon: const Icon(LucideIcons.userMinus, size: AppIconSize.md),
                color: AppColors.danger,
                tooltip: '추방',
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────
//  참가 신청 탭
// ─────────────────────────────────────────────────────────────────

class _PendingTab extends StatelessWidget {
  const _PendingTab({
    required this.pending,
    required this.isDark,
    required this.accent,
    required this.sub,
    required this.cardBg,
    required this.divColor,
    required this.onApprove,
    required this.onReject,
    required this.onRefresh,
  });

  final List<_Participant> pending;
  final bool isDark;
  final Color accent, sub, cardBg, divColor;
  final void Function(_Participant) onApprove;
  final void Function(_Participant) onReject;
  final Future<void> Function() onRefresh;

  @override
  Widget build(BuildContext context) {
    if (pending.isEmpty) {
      return RefreshIndicator(
        onRefresh: onRefresh,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          children: [
            SizedBox(
              height: MediaQuery.of(context).size.height * 0.5,
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Container(
                    width: 72, height: 72,
                    decoration: BoxDecoration(
                      color: sub.withValues(alpha: 0.08),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(LucideIcons.inbox, size: 36, color: sub),
                  ),
                  const SizedBox(height: 16),
                  Text('대기 중인 참가 신청이 없습니다',
                      style: AppTextStyles.body.copyWith(fontWeight: FontWeight.w600, color: sub)),
                ],
              ),
            ),
          ],
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: onRefresh,
      child: ListView.separated(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: EdgeInsets.zero,
        itemCount: pending.length + 1,
        separatorBuilder: (_, i) => i == 0 ? const SizedBox.shrink() : const Divider(height: 1),
        itemBuilder: (_, i) {
          if (i == 0) {
            return Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
              child: Row(
                children: [
                  Text('${pending.length}건 대기 중',
                      style: AppTextStyles.bodySm.copyWith(fontWeight: FontWeight.w600, color: sub)),
                  const Spacer(),
                  TextButton(
                    onPressed: () {
                      for (final p in List<_Participant>.from(pending)) {
                        onApprove(p);
                      }
                    },
                    child: Text('전체 수락',
                        style: AppTextStyles.bodySm.copyWith(fontWeight: FontWeight.w700, color: accent)),
                  ),
                ],
              ),
            );
          }
          final p = pending[i - 1];
          return Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: Row(
              children: [
                AppTappable(
                  onTap: () => context.push('/user/${p.id}'),
                  child: UserAvatar(
                    username: p.name,
                    avatarUrl: p.avatarUrl,
                    radius: 22,
                    isDark: isDark,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(p.name, style: AppTextStyles.body.copyWith(fontWeight: FontWeight.w700)),
                      Text('신청 ${p.joinDate}', style: AppTextStyles.bodySm.copyWith(color: sub)),
                    ],
                  ),
                ),
                AppButton(
                  label: '거절',
                  onPressed: () => onReject(p),
                  variant: AppButtonVariant.outline,
                  tone: AppButtonTone.error,
                  size: AppButtonSize.sm,
                  fullWidth: false,
                ),
                const SizedBox(width: 8),
                AppButton(
                  label: '수락',
                  onPressed: () => onApprove(p),
                  size: AppButtonSize.sm,
                  fullWidth: false,
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

// ── 대회 시작 버튼 ────────────────────────────────────────
class _StartButton extends StatelessWidget {
  const _StartButton({required this.onPressed});
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Material(
      borderRadius: AppRadius.brMd,
      clipBehavior: Clip.antiAlias,
      // 빨강→주황 그라데이션이었다. 가운데 정렬된 흰 글자가 주황 쪽에서
      // 1.8:1 로 무너졌고(AA 미달), 대회를 "시작" 하는 것은 파괴적 동작이
      // 아니라 호스트의 주 동작이다. accent 단색 + onAccent 글자로 바꾼다
      // — 대비 AAA, 앱의 주 동작 색과 일치한다.
      child: Ink(
        decoration: const BoxDecoration(color: AppColors.accent),
        child: AppTappable(
          onTap: onPressed,
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(vertical: 15),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  width: 28,
                  height: 28,
                  decoration: BoxDecoration(
                    color: AppColors.onAccent.withValues(alpha: 0.12),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(LucideIcons.play,
                      size: AppIconSize.sm, color: AppColors.onAccent),
                ),
                const SizedBox(width: 10),
                Text(
                  '대회 시작하기',
                  style: AppTextStyles.body.copyWith(
                      fontWeight: FontWeight.w700,
                      color: AppColors.onAccent,
                      letterSpacing: 0.3),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ── 대회 종료 버튼 ────────────────────────────────────────
class _EndButton extends StatelessWidget {
  const _EndButton({required this.onPressed});
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    // 빨강 4겹(테두리 + 틴트 배경 + 아이콘 + 글자)이었다. danger 는
    // 글자만 빨강 1겹이다 (spec §3.4) — 파괴적 동작은 한 번만 외친다.
    return AppButton(
      label: '대회 종료',
      variant: AppButtonVariant.danger,
      fullWidth: true,
      onPressed: onPressed,
    );
  }
}

/// 틴트 배경 + 아이콘 + 글자 칩. 폐기된 `InfoChipFilled` 을 대체한다.
///
/// 테두리는 두지 않는다 — 틴트 배경 한 겹으로 경계를 만든다.
Widget _filledChip(IconData icon, String label, Color color) {
  return Container(
    padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.lg, vertical: AppSpacing.sm),
    decoration: BoxDecoration(
      color: color.withValues(alpha: 0.12),
      borderRadius: BorderRadius.circular(AppRadius.sm),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: AppIconSize.sm, color: color),
        const SizedBox(width: AppSpacing.sm),
        Text(
          label,
          style: AppTextStyles.bodySm
              .copyWith(fontWeight: FontWeight.w700, color: color),
        ),
      ],
    ),
  );
}
