import 'package:flutter/material.dart';
import '../../../../core/utils/load_error_text.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons/lucide_icons.dart';
import '../../../../core/extensions/theme_extensions.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/app_snack_bar.dart';
import '../../../../core/widgets/app_text_field.dart';
import '../../../../core/widgets/confirm_dialog.dart';
import '../../../../core/widgets/user_avatar.dart';
import '../../data/league_repository.dart';
import '../../data/league_team_model.dart';
import '../../data/league_model.dart';
import '../../data/team_assign_options.dart';
import '../../data/team_capacity.dart';
import '../widgets/team_member_add_sheet.dart';
import '../widgets/team_shuffle_slot_dialog.dart';
import '../widgets/team_name_dialog.dart';
import '../../../../core/widgets/app_app_bar.dart';
import '../../../../core/theme/app_icon_size.dart';
import '../../../../core/widgets/app_tappable.dart';
import '../../../../core/theme/app_radius.dart';

/// 셔플 되돌리기가 실패했을 때 스냅샷을 버려야 하는가.
///
/// 스냅샷이 가리키는 팀이 삭제됐거나 참가자가 탈퇴했으면 그 스냅샷으로는
/// 다시는 성공할 수 없다. 버리지 않으면 `되돌리기` 버튼이 남아 사용자가
/// 같은 에러를 반복해서 본다. 일시적 실패(네트워크, 경합)는 유지한다.
@visibleForTesting
bool shouldDropSnapshot(Object error) {
  final s = error.toString();
  return s.contains('TEAM_NOT_IN_LEAGUE') || s.contains('NOT_PARTICIPANT');
}

/// 팀 관리(배정·섞기·만들기·지우기)가 실패했을 때 보여 줄 한 줄.
@visibleForTesting
String teamManageErrorText(Object e) {
  final s = e.toString();
  // UI 가 꽉 찬 팀을 미리 막으므로 TEAM_FULL 이 실제로 뜨는 경우는 경합뿐이다.
  if (s.contains('TEAM_FULL')) return '방금 정원이 찼습니다. 다른 팀을 골라주세요.';
  if (s.contains('CAPACITY_TOO_SMALL')) {
    return '정원이 너무 작습니다. 팀을 늘리거나 정원을 올려주세요.';
  }
  if (s.contains('SELF_PICK_DISABLED')) return '이 리그는 호스트가 팀을 배정합니다.';
  if (s.contains('NOT_LEAGUE_HOST')) return '호스트만 팀을 배정할 수 있습니다.';
  if (s.contains('TEAM_NOT_IN_LEAGUE')) {
    return '팀 정보가 바뀌었습니다. 새로고침 해주세요.';
  }
  if (s.contains('NOT_PARTICIPANT')) return '이 리그의 참가자가 아닙니다.';
  if (s.contains('NO_TEAMS')) return '먼저 팀을 만들어주세요.';
  if (s.contains('AUTH_REQUIRED') || s.contains('LEAGUE_NOT_FOUND')) {
    return '다시 시도해주세요.';
  }
  if (s.contains('league_teams_league_id_name_key')) {
    return '이미 같은 이름의 팀이 있습니다.';
  }
  if (s.contains('league_teams_name_not_blank')) return '팀 이름을 입력해주세요.';
  // 서버가 한국어로 이유를 보낸 경우(예: 끝나는 시각이 지나 팀이 잠김)는
  // 그 문장을 그대로 보여 준다.
  return serverMessage(e) ?? '처리에 실패했습니다: $e';
}

/// 호스트 전용 팀 관리 화면.
///
/// 팀 생성/이름 변경/색 변경/삭제, 참가자 배정(단건·다중), 자동 셔플과
/// 되돌리기, 팀당 정원 조정.
///
/// 참가자 명단은 leagueRankingProvider 를 그대로 재사용한다
/// (승인된 참가자 전원이 조과 0마리여도 0점 행으로 들어 있다).
class LeagueTeamManageScreen extends ConsumerStatefulWidget {
  const LeagueTeamManageScreen({super.key, required this.leagueId});

  final String leagueId;

  @override
  ConsumerState<LeagueTeamManageScreen> createState() =>
      _LeagueTeamManageScreenState();
}

class _LeagueTeamManageScreenState
    extends ConsumerState<LeagueTeamManageScreen> {
  /// 펼친 팀 id. 20팀에서 전부 펼치면 화면이 성립하지 않으므로 기본은
  /// 전부 접힘이다. (팀 순위 탭의 기본 펼침 규칙과는 별개다 — 그쪽은
  /// 점수를 보는 화면이고 여기는 배정하는 화면이다)
  final _expanded = <String>{};

  /// 직전 셔플의 **이전** 배정. 화면을 나가면 사라진다 — DB 에 저장하지
  /// 않는다. 커버 범위는 "방금 셔플이 실수였다" 하나다.
  List<TeamAssignment>? _undoSnapshot;

  /// 이 화면에서 띄운 스낵바를 치우기 위해 들고 있는다.
  ///
  /// `ScaffoldMessenger` 는 앱 전역이라, 띄워 둔 채 화면을 나가면 스낵바가
  /// 다음 화면까지 따라간다. 게다가 셔플을 여러 번 누르면 **줄을 서서**
  /// 하나씩 6초씩 뜬다. 실제로 '나의 리그' 화면에 '2명을 다시 배정했습니다'
  /// 가 계속 떠 있었다. dispose 에서 치우려면 그때는 context 로 찾을 수
  /// 없으므로 미리 잡아 둔다.
  ScaffoldMessengerState? _messenger;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _messenger = ScaffoldMessenger.of(context);
  }

  @override
  void dispose() {
    // 이 화면을 떠나면 이 화면의 알림도 끝난다. '되돌리기' 는 화면 안에도
    // 버튼이 있으므로 여기서 치워도 잃는 것이 없다.
    _messenger?.removeCurrentSnackBar();
    super.dispose();
  }

  /// 정원 스테퍼의 낙관적 값. null 이면 서버 값을 그대로 쓴다.
  ///
  /// 서버 값만 보고 그리면 왕복이 끝날 때까지 숫자가 그대로여서, 호스트가
  /// 빠르게 다섯 번 누르면 다섯 번 모두 같은 값(current+1)을 보내고
  /// 결과는 1 이 된다. 왕복도 5회 낭비된다.
  int? _capacityDraft;

  /// 진행 중인 정원 저장. 마지막 값만 서버에 반영한다.
  bool _savingCapacity = false;

  String get leagueId => widget.leagueId;

  /// 팀 변경 후 갱신. 팀 소속이 바뀌어도 개인 점수는 바뀌지 않으므로
  /// 무거운 get_league_ranking RPC 는 다시 호출하지 않는다
  /// (호스트가 한 명씩 배정할 때마다 돌면 낭비다).
  void _refreshTeams() {
    ref.invalidate(leagueTeamsProvider(leagueId));
  }

  /// 당겨서 새로고침. 사용자가 명시적으로 최신 데이터를 요청한 경우라
  /// 참가자 명단(순위)과 리그 정보까지 다시 받는다.
  void _refreshAll() {
    ref.invalidate(leagueTeamsProvider(leagueId));
    ref.invalidate(leagueRankingProvider(leagueId));
    ref.invalidate(leagueDetailProvider(leagueId));
  }

  @override
  Widget build(BuildContext context) {
    final isDark = context.isDark;
    final sub = isDark ? AppColors.textSecondary : AppColors.lightTextSub;
    final divColor = isDark ? AppColors.surface3 : AppColors.lightDivider;
    final teamsAsync = ref.watch(leagueTeamsProvider(leagueId));
    final rankingAsync = ref.watch(leagueRankingProvider(leagueId));
    // 정원은 리그 단위다. 리그 상세는 호스트가 관리 화면으로 들어오는
    // 경로에서 이미 캐시돼 있으므로 사실상 추가 쿼리가 아니다.
    final serverCapacity = ref
            .watch(leagueDetailProvider(leagueId))
            .valueOrNull
            ?.teamCapacity ??
        0;
    // 낙관적 값이 있으면 그걸 쓴다 (연속 탭이 유실되지 않게).
    final capacity = _capacityDraft ?? serverCapacity;

    return Scaffold(
      appBar: const AppAppBar(title: '팀 관리'),
      body: teamsAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text(loadErrorText(e, subject: '팀 정보').title)),
        data: (teams) => rankingAsync.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (e, _) => Center(child: Text(loadErrorText(e, subject: '참가자').title)),
          data: (participants) {
            final byUserId = {for (final p in participants) p.userId: p};
            final assigned = <String>{};
            for (final t in teams) {
              assigned.addAll(t.memberUserIds);
            }
            final unassigned =
                participants.where((p) => !assigned.contains(p.userId)).toList();
            // 팀 카드·시트가 같은 수를 보도록 한 곳에서 센다.
            final memberCountByTeamId = <String, int>{
              for (final t in teams)
                t.id: t.memberUserIds
                    .where((uid) => byUserId.containsKey(uid))
                    .length,
            };

            return RefreshIndicator(
              onRefresh: () async => _refreshAll(),
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 40),
                children: [
                  // ── 요약 바 ──
                  Row(children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('참가자 ${participants.length}명 · ${teams.length}팀',
                              style:
                                  AppTextStyles.bodySm.copyWith(color: sub)),
                          const SizedBox(height: 2),
                          Text(
                            '미배정 ${unassigned.length}명',
                            style: AppTextStyles.bodySm.copyWith(
                              color: unassigned.isEmpty
                                  ? context.accentColor
                                  : AppColors.warning,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (_undoSnapshot != null) ...[
                      AppButton(
                        label: '되돌리기',
                        variant: AppButtonVariant.outline,
                        size: AppButtonSize.sm,
                        fullWidth: false,
                        onPressed: _undoShuffle,
                      ),
                      const SizedBox(width: 8),
                    ],
                    AppButton(
                      label: '자동 셔플',
                      variant: AppButtonVariant.outline,
                      size: AppButtonSize.sm,
                      fullWidth: false,
                      onPressed: teams.isEmpty
                          ? null
                          : () => _shuffle(teams, participants),
                    ),
                  ]),
                  const SizedBox(height: 14),

                  // ── 팀당 정원 ──
                  //
                  // 정원이 팀 카드의 `N / M` 표시와 다중 추가의 `N자리 남음` 을
                  // 모두 지배하므로 팀 목록 앞에 둔다. 화면 하단에 두면 20팀을
                  // 스크롤해야 닿는다.
                  AppCard(
                    variant: AppCardVariant.surface,
                    radius: 12,
                    borderColor: divColor,
                    padding: const EdgeInsets.fromLTRB(14, 4, 4, 4),
                    child: Row(children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('팀당 정원', style: AppTextStyles.body.copyWith(fontWeight: FontWeight.w700)),
                            const SizedBox(height: 2),
                            Text(capacity == 0 ? '무제한' : '$capacity명',
                                style:
                                    AppTextStyles.bodySm.copyWith(color: sub)),
                          ],
                        ),
                      ),
                      IconButton(
                        onPressed:
                            capacity <= 0 ? null : () => _setCapacity(capacity - 1),
                        icon: const Icon(LucideIcons.minus, size: AppIconSize.md),
                        tooltip: '정원 줄이기',
                      ),
                      IconButton(
                        onPressed: capacity >= 50
                            ? null
                            : () => _setCapacity(capacity + 1),
                        icon: const Icon(LucideIcons.plus, size: AppIconSize.md),
                        tooltip: '정원 늘리기',
                      ),
                    ]),
                  ),
                  const SizedBox(height: 14),

                  // ── 미배정 ──
                  if (unassigned.isNotEmpty) ...[
                    AppCard(
                      variant: AppCardVariant.tinted,
                      tintColor: AppColors.warning,
                      tintAlpha: 0.08,
                      borderColor: AppColors.warning.withValues(alpha: 0.35),
                      radius: 12,
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(children: [
                            const Icon(LucideIcons.alertCircle,
                                size: AppIconSize.sm, color: AppColors.warning),
                            const SizedBox(width: 8),
                            Text('미배정 ${unassigned.length}명',
                                style: AppTextStyles.bodySm.copyWith(
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.warning)),
                          ]),
                          const SizedBox(height: 6),
                          for (final p in unassigned)
                            _MemberRow(
                              username: p.username,
                              avatarUrl: p.avatarUrl,
                              trailingLabel: '팀 선택',
                              trailingColor: AppColors.warning,
                              isDark: isDark,
                              onTap: teams.isEmpty
                                  ? null
                                  : () => _pickTeam(teams, p.userId, null,
                                      capacity, memberCountByTeamId),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                  ],

                  // ── 팀 목록 ──
                  for (final t in teams) ...[
                    _TeamCard(
                      team: t,
                      members: [
                        for (final uid in t.memberUserIds)
                          if (byUserId[uid] != null) byUserId[uid]!,
                      ],
                      expanded: _expanded.contains(t.id),
                      onToggle: () => setState(() {
                        if (!_expanded.remove(t.id)) _expanded.add(t.id);
                      }),
                      capacity: capacity,
                      isDark: isDark,
                      divColor: divColor,
                      sub: sub,
                      onRename: () => _editTeam(t),
                      onRecolor: () => _editTeamColor(t),
                      onDelete: () => _deleteTeam(t),
                      onTapMember: (uid) => _pickTeam(
                          teams, uid, t.id, capacity, memberCountByTeamId),
                      onAddMembers: () =>
                          _addMembers(t, teams, participants, capacity),
                    ),
                    const SizedBox(height: 12),
                  ],

                  AppButton(
                    fullWidth: true,
                    label: '팀 추가',
                    variant: AppButtonVariant.outline,
                    onPressed: () => _createTeam(teams),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  /// 정원을 현재 인원보다 작게 줄여도 멤버를 강제로 빼지 않는다.
  /// 그 팀은 "6 / 5" 로 표시되고 신규 진입만 막힌다.
  ///
  /// 화면에는 즉시 반영하고(_capacityDraft), 저장은 직렬화해서 **마지막 값만**
  /// 보낸다. 연속 탭마다 왕복을 걸면 탭이 유실되고 호출이 낭비된다.
  void _setCapacity(int next) {
    final clamped = next < 0 ? 0 : (next > 50 ? 50 : next);
    setState(() => _capacityDraft = clamped);
    _flushCapacity();
  }

  Future<void> _flushCapacity() async {
    if (_savingCapacity) return; // 진행 중이면 끝날 때 최신값으로 다시 돈다
    _savingCapacity = true;
    try {
      while (true) {
        final target = _capacityDraft;
        if (target == null) break;
        await ref
            .read(leagueRepositoryProvider)
            .updateLeague(id: leagueId, teamCapacity: target);
        // 저장하는 동안 더 눌렀으면 그 값으로 한 번 더 돈다.
        if (_capacityDraft != target) continue;
        // 재조회가 끝날 때까지 기다린 뒤에 비운다. 먼저 비우면 캐시에 남은
        // 이전 값이 한 프레임 보여서 6 → 5 → 6 으로 깜빡인다.
        final League fresh;
        try {
          fresh = await ref.refresh(leagueDetailProvider(leagueId).future);
        } catch (_) {
          // 저장은 됐고 재조회만 실패했다. draft 를 그대로 두면 사용자가 올린
          // 값이 유지되고, 다음 갱신에서 서버 값이 따라온다.
          return;
        }
        if (!mounted) return;
        if (canClearCapacityDraft(
            draft: _capacityDraft, serverCapacity: fresh.teamCapacity)) {
          setState(() => _capacityDraft = null);
        }
        break;
      }
    } catch (e) {
      if (mounted) {
        setState(() => _capacityDraft = null);
        AppSnackBar.error(context, _message(e));
      }
      ref.invalidate(leagueDetailProvider(leagueId));
    } finally {
      _savingCapacity = false;
    }
  }

  /// 자동 셔플. 결과는 서버가 정하고, 이 화면은 그걸 슬롯머신으로 보여준다.
  ///
  /// 슬롯을 돌리는 동안 RPC 를 **미리** 쏴 둔다. `결과 확인` 을 누른 뒤에
  /// 부르면 네트워크를 기다리느라 착지가 끊긴다.
  Future<void> _shuffle(
    List<LeagueTeam> teams,
    List<LeagueRankEntry> participants,
  ) async {
    final ok = await showConfirmDialog(
      context,
      title: '자동 셔플',
      content: '승인된 참가자를 팀에 균등하게 다시 배정합니다.\n\n'
          '현재 배정은 모두 덮어씌워집니다. 되돌리기로 복구할 수 있습니다.',
      confirmText: '셔플',
    );
    if (!ok || !mounted) return;

    // 슬롯에 쓸 재료는 셔플 **전** 상태로 굳혀 둔다. 도중에 provider 가
    // 갱신돼도 `이동` 판정 기준이 흔들리지 않게 한다.
    final beforeTeamId = <String, String?>{};
    for (final t in teams) {
      for (final uid in t.memberUserIds) {
        beforeTeamId[uid] = t.id;
      }
    }
    final slotTeams = [
      for (final t in teams)
        ShuffleSlotTeam(id: t.id, name: t.name, colorKey: t.color),
    ];
    final people = [
      for (final p in participants)
        ShuffleSlotPerson(
          userId: p.userId,
          name: p.username,
          beforeTeamId: beforeTeamId[p.userId],
        ),
    ];

    final repo = ref.read(leagueRepositoryProvider);
    List<TeamAssignment>? snapshot;
    final result = () async {
      snapshot = await repo.shuffleLeagueTeams(leagueId);
      final fresh = await repo.getLeagueTeams(leagueId);
      return <String, String?>{
        for (final t in fresh)
          for (final uid in t.memberUserIds) uid: t.id,
      };
    }();

    final error = await showTeamShuffleSlotDialog(
      context: context,
      teams: slotTeams,
      people: people,
      result: result,
    );
    if (!mounted) return;

    // 셔플은 됐는데 결과 재조회만 실패했을 수 있다. 그때도 되돌리기는
    // 살아 있어야 한다.
    final snap = snapshot;
    if (snap != null) setState(() => _undoSnapshot = snap);
    _refreshTeams();

    if (error != null) {
      AppSnackBar.error(context, _message(error));
      return;
    }

    // 앞의 것을 치우고 띄운다. 안 치우면 셔플한 횟수만큼 줄을 서서
    // 6초씩 차례로 뜬다.
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        content: Text('${snap?.length ?? people.length}명을 다시 배정했습니다'),
        action: SnackBarAction(label: '되돌리기', onPressed: _undoShuffle),
        duration: const Duration(seconds: 6),
      ));
  }

  /// 스냅샷을 그대로 되돌린다. 스냅샷이 가리키는 팀이 삭제됐거나 참가자가
  /// 탈퇴했으면 다시는 성공할 수 없으므로 폐기해 버튼을 없앤다.
  Future<void> _undoShuffle() async {
    final snapshot = _undoSnapshot;
    if (snapshot == null) return;
    try {
      await ref.read(leagueRepositoryProvider).assignLeagueTeams(
            leagueId: leagueId,
            assignments: snapshot,
          );
      if (mounted) setState(() => _undoSnapshot = null);
      _refreshTeams();
      if (mounted) AppSnackBar.success(context, '셔플 전으로 되돌렸습니다.');
    } catch (e) {
      if (shouldDropSnapshot(e) && mounted) {
        setState(() => _undoSnapshot = null);
      }
      // 되돌리기는 팀을 고르는 동작이 아니므로 일반 TEAM_FULL 문구
      // ("다른 팀을 골라주세요")는 따를 수 없는 지시가 된다.
      if (mounted) {
        AppSnackBar.error(context, undoFailureMessage(e) ?? _message(e));
      }
    }
  }

  /// 팀에 여러 명을 한 번에 넣는다. 확인 시 RPC 1회.
  ///
  /// 후보는 이 팀의 현재 멤버를 뺀 전원이다 (미배정 + 다른 팀 소속).
  /// 다른 팀 소속도 검색으로 찾아 옮길 수 있어야 한다.
  Future<void> _addMembers(
    LeagueTeam team,
    List<LeagueTeam> teams,
    List<LeagueRankEntry> participants,
    int capacity,
  ) async {
    final nameByUserId = <String, String>{};
    final teamIdByUserId = <String, String?>{
      for (final p in participants) p.userId: null,
    };
    for (final t in teams) {
      for (final uid in t.memberUserIds) {
        nameByUserId[uid] = t.name;
        teamIdByUserId[uid] = t.id;
      }
    }
    // 멤버 수는 카드 표시와 같은 기준(순위에 있는 승인 참가자)으로 센다.
    final mine = team.memberUserIds
        .where((uid) => teamIdByUserId.containsKey(uid))
        .toSet();

    final picked = await showTeamMemberAddSheet(
      context: context,
      team: team,
      participants: participants,
      teamIdByUserId: teamIdByUserId,
      teamNameByUserId: nameByUserId,
      remaining: remainingSlots(capacity: capacity, memberCount: mine.length),
      isDark: context.isDark,
    );
    if (picked == null || picked.isEmpty || !mounted) return;

    try {
      await ref.read(leagueRepositoryProvider).assignLeagueTeams(
            leagueId: leagueId,
            assignments: [
              for (final uid in picked)
                TeamAssignment(userId: uid, teamId: team.id),
            ],
          );
      _refreshTeams();
      if (mounted) {
        AppSnackBar.success(context, '${picked.length}명을 ${team.name}에 넣었습니다.');
      }
    } catch (e) {
      if (mounted) AppSnackBar.error(context, _message(e));
    }
  }

  Future<void> _createTeam(List<LeagueTeam> teams) async {
    // 이름 짓는 수고를 덜어 준다. A, B, C … 가 미리 채워져 있고 그대로
    // 확인만 눌러도 된다. 바꾸고 싶으면 지우고 치면 된다.
    final name = await promptTeamName(
      context,
      title: '팀 추가',
      initial: nextDefaultTeamName(teams.map((t) => t.name)),
    );
    if (name == null || !mounted) return;
    try {
      await ref.read(leagueRepositoryProvider).createLeagueTeam(
            leagueId: leagueId,
            name: name,
            color: AppColors.nextUnusedTeamColorKey(teams.map((t) => t.color)),
            sortOrder: nextTeamSortOrder(teams),
          );
      _refreshTeams();
    } catch (e) {
      if (mounted) AppSnackBar.error(context, _message(e));
    }
  }

  Future<void> _editTeam(LeagueTeam t) async {
    final name = await promptTeamName(context, title: '팀 이름 변경', initial: t.name);
    if (name == null || !mounted) return;
    try {
      await ref
          .read(leagueRepositoryProvider)
          .updateLeagueTeam(teamId: t.id, name: name);
      _refreshTeams();
    } catch (e) {
      if (mounted) AppSnackBar.error(context, _message(e));
    }
  }

  /// 팀 색 변경. 색은 팀 탭·개인 탭 배지의 식별 수단이라 겹쳤을 때
  /// 호스트가 직접 고칠 수 있어야 한다.
  Future<void> _editTeamColor(LeagueTeam t) async {
    final picked = await showModalBottomSheet<String>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: Text('팀 색 변경', style: AppTextStyles.body.copyWith(fontWeight: FontWeight.w700)),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
            child: Wrap(
              spacing: 14,
              runSpacing: 14,
              children: [
                for (final key in AppColors.teamColors.keys)
                  Semantics(
                    label: key,
                    button: true,
                    selected: key == t.color,
                    child: AppTappable(
                      onTap: () => Navigator.pop(ctx, key),
                      // 원형 색 스와치 — 오버레이를 원으로 깎는다
                      radius: BorderRadius.circular(AppRadius.pill),
                      child: Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          color: AppColors.teamColors[key],
                          shape: BoxShape.circle,
                          border: key == t.color
                              ? Border.all(color: AppColors.textPrimary, width: 3)
                              : null,
                        ),
                        child: key == t.color
                            ? const Icon(LucideIcons.check,
                                size: AppIconSize.md, color: Colors.white)
                            : null,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ]),
      ),
    );
    if (picked == null || !mounted || picked == t.color) return;
    try {
      await ref
          .read(leagueRepositoryProvider)
          .updateLeagueTeam(teamId: t.id, color: picked);
      _refreshTeams();
    } catch (e) {
      if (mounted) AppSnackBar.error(context, _message(e));
    }
  }

  Future<void> _deleteTeam(LeagueTeam t) async {
    final ok = await showConfirmDialog(
      context,
      title: '팀 삭제',
      content: '${t.name} 을(를) 삭제합니다.\n\n'
          '팀원들은 미배정으로 돌아가고, 등록된 조과는 그대로 유지됩니다.',
      confirmText: '삭제',
      confirmColor: AppColors.danger,
    );
    if (!ok || !mounted) return;
    try {
      await ref.read(leagueRepositoryProvider).deleteLeagueTeam(t.id);
      // 삭제한 팀이 스냅샷에 들어 있으면 되돌리기가 영구히 실패한다.
      // 누르기 전에 미리 폐기해 쓸모없는 버튼을 남기지 않는다.
      if ((_undoSnapshot?.any((a) => a.teamId == t.id) ?? false) && mounted) {
        setState(() => _undoSnapshot = null);
      }
      _refreshTeams();
    } catch (e) {
      if (mounted) AppSnackBar.error(context, _message(e));
    }
  }

  /// 단건 이동. 팀이 8개를 넘으면 스크롤만으로는 못 찾으므로 검색을 넣는다.
  ///
  /// 정원과 꽉 찬 상태를 **시트에서** 보여준다. 안 보여주면 호스트가 이미
  /// 꽉 찬 팀을 눌러 "방금 정원이 찼습니다" 를 받는데, 시트를 열기 전부터
  /// 꽉 차 있었으므로 거짓말이고, 어느 팀에 자리가 있는지도 알 수 없다.
  Future<void> _pickTeam(
    List<LeagueTeam> teams,
    String userId,
    String? currentTeamId,
    int capacity,
    Map<String, int> memberCountByTeamId,
  ) async {
    final ctrl = TextEditingController();
    final picked = await showModalBottomSheet<_TeamPick>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom),
        child: SafeArea(
          child: StatefulBuilder(
            builder: (ctx, setSheetState) {
              final q = ctrl.text.trim().toLowerCase();
              final shown = q.isEmpty
                  ? teams
                  : teams
                      .where((t) => t.name.toLowerCase().contains(q))
                      .toList(growable: false);
              return ConstrainedBox(
                constraints: BoxConstraints(
                  maxHeight: MediaQuery.of(ctx).size.height * 0.8,
                ),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Padding(
                    padding: const EdgeInsets.all(16),
                    child: Text('팀 선택', style: AppTextStyles.body.copyWith(fontWeight: FontWeight.w700)),
                  ),
                  if (teams.length >= 8)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                      child: AppTextField(
                        controller: ctrl,
                        hint: '팀 이름으로 찾기',
                        onChanged: (_) => setSheetState(() {}),
                      ),
                    ),
                  Flexible(
                    child: ListView(
                      shrinkWrap: true,
                      children: [
                        for (final t in shown)
                          _buildTeamPickRow(ctx, t, currentTeamId, capacity,
                              memberCountByTeamId[t.id] ?? 0),
                        if (shown.isEmpty)
                          const Padding(
                            padding: EdgeInsets.all(24),
                            child: Center(child: Text('검색 결과가 없습니다')),
                          ),
                        if (currentTeamId != null)
                          ListTile(
                            leading: const Icon(LucideIcons.userMinus, size: AppIconSize.md),
                            title: const Text('미배정으로'),
                            onTap: () =>
                                Navigator.pop(ctx, const _TeamPick(null)),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 8),
                ]),
              );
            },
          ),
        ),
      ),
    );
    ctrl.dispose();
    if (picked == null || !mounted) return;
    if (picked.teamId == currentTeamId) return;
    try {
      await ref.read(leagueRepositoryProvider).assignParticipantTeam(
            leagueId: leagueId,
            userId: userId,
            teamId: picked.teamId,
          );
      _refreshTeams();
    } catch (e) {
      if (mounted) AppSnackBar.error(context, _message(e));
    }
  }

  /// 단건 이동 시트의 팀 한 줄. 꽉 찬 팀은 탭할 수 없다.
  Widget _buildTeamPickRow(
    BuildContext ctx,
    LeagueTeam t,
    String? currentTeamId,
    int capacity,
    int memberCount,
  ) {
    final isCurrent = t.id == currentTeamId;
    final pickable = canPickTeam(
      isCurrentTeam: isCurrent,
      capacity: capacity,
      memberCount: memberCount,
    );
    final over = isOverCapacity(capacity: capacity, memberCount: memberCount);
    final sub =
        context.isDark ? AppColors.textSecondary : AppColors.lightTextSub;

    return Opacity(
      opacity: pickable ? 1 : 0.45,
      child: ListTile(
        enabled: pickable,
        leading: Container(
          width: 14,
          height: 14,
          decoration: BoxDecoration(
              color: AppColors.teamColor(t.color), shape: BoxShape.circle),
        ),
        title: Text(t.name),
        subtitle: Text(
          pickable
              ? capacityLabel(capacity: capacity, memberCount: memberCount)
              : '${capacityLabel(capacity: capacity, memberCount: memberCount)} · 정원 마감',
          style: AppTextStyles.bodySm.copyWith(
            color: pickable
                ? (over ? AppColors.warning : sub)
                : AppColors.warning,
            fontWeight: pickable && !over ? null : FontWeight.w700,
          ),
        ),
        trailing: isCurrent
            ? const Icon(LucideIcons.check, size: AppIconSize.md)
            : (pickable
                ? null
                : Icon(LucideIcons.lock, size: AppIconSize.sm, color: sub)),
        onTap: pickable ? () => Navigator.pop(ctx, _TeamPick(t.id)) : null,
      ),
    );
  }

  String _message(Object e) => teamManageErrorText(e);
}

class _TeamPick {
  const _TeamPick(this.teamId);
  final String? teamId;
}

class _TeamCard extends StatelessWidget {
  const _TeamCard({
    required this.team,
    required this.members,
    required this.expanded,
    required this.onToggle,
    required this.capacity,
    required this.isDark,
    required this.divColor,
    required this.sub,
    required this.onRename,
    required this.onRecolor,
    required this.onDelete,
    required this.onTapMember,
    required this.onAddMembers,
  });

  final LeagueTeam team;
  final List<LeagueRankEntry> members;
  final bool expanded;
  final VoidCallback onToggle;
  final int capacity;
  final bool isDark;
  final Color divColor;
  final Color sub;
  final VoidCallback onRename;
  final VoidCallback onRecolor;
  final VoidCallback onDelete;
  final void Function(String userId) onTapMember;
  final VoidCallback onAddMembers;

  @override
  Widget build(BuildContext context) {
    final over = isOverCapacity(capacity: capacity, memberCount: members.length);
    final left = remainingSlots(capacity: capacity, memberCount: members.length);
    final full = isTeamFull(capacity: capacity, memberCount: members.length);

    return AppCard(
      variant: AppCardVariant.surface,
      radius: 14,
      borderColor: divColor,
      padding: EdgeInsets.zero,
      child: Column(children: [
        AppTappable(
          onTap: onToggle,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 6, 6, 6),
            child: Row(children: [
              Semantics(
                label: '${team.name} 색 변경',
                button: true,
                child: AppTappable(
                  onTap: onRecolor,
                  // 원형 색 점 — 오버레이를 원으로 깎는다
                  radius: BorderRadius.circular(AppRadius.pill),
                  child: Padding(
                    padding: const EdgeInsets.all(6),
                    child: Container(
                      width: 14,
                      height: 14,
                      decoration: BoxDecoration(
                          color: AppColors.teamColor(team.color),
                          shape: BoxShape.circle),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 4),
              Expanded(
                child: Row(children: [
                  Flexible(
                    child: Text(team.name,
                        overflow: TextOverflow.ellipsis,
                        style: AppTextStyles.body.copyWith(fontWeight: FontWeight.w700)),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    capacityLabel(
                        capacity: capacity, memberCount: members.length),
                    style: AppTextStyles.bodySm.copyWith(
                      color: over ? AppColors.warning : sub,
                      fontWeight: over ? FontWeight.w700 : null,
                    ),
                  ),
                ]),
              ),
              IconButton(
                onPressed: onRename,
                icon: const Icon(LucideIcons.pencil, size: AppIconSize.sm),
                tooltip: '${team.name} 이름 변경',
              ),
              IconButton(
                onPressed: onDelete,
                icon: const Icon(LucideIcons.trash2,
                    size: AppIconSize.sm, color: AppColors.danger),
                tooltip: '${team.name} 삭제',
              ),
              Icon(expanded ? LucideIcons.chevronUp : LucideIcons.chevronDown,
                  size: AppIconSize.md, color: sub),
              const SizedBox(width: 6),
            ]),
          ),
        ),
        if (expanded) ...[
          const Divider(height: 1),
          for (final m in members)
            _MemberRow(
              username: m.username,
              avatarUrl: m.avatarUrl,
              trailingLabel: team.name,
              trailingColor: sub,
              isDark: isDark,
              onTap: () => onTapMember(m.userId),
            ),
          if (members.isEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 10, 14, 0),
              child: Row(children: [
                Text('아직 팀원이 없습니다',
                    style: AppTextStyles.bodySm.copyWith(color: sub)),
              ]),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
            child: AppButton(
              label: full
                  ? '정원이 찼습니다'
                  : (left < 0 ? '팀원 추가' : '팀원 추가 · $left자리 남음'),
              variant: AppButtonVariant.outline,
              size: AppButtonSize.sm,
              onPressed: full ? null : onAddMembers,
            ),
          ),
        ],
      ]),
    );
  }
}

class _MemberRow extends StatelessWidget {
  const _MemberRow({
    required this.username,
    required this.avatarUrl,
    required this.trailingLabel,
    required this.trailingColor,
    required this.isDark,
    this.onTap,
  });

  final String username;
  final String? avatarUrl;
  final String trailingLabel;
  final Color trailingColor;
  final bool isDark;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return AppTappable(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
        child: Row(children: [
          UserAvatar(
              username: username,
              avatarUrl: avatarUrl,
              radius: 14,
              isDark: isDark),
          const SizedBox(width: 10),
          Expanded(
            child: Text(username,
                overflow: TextOverflow.ellipsis, style: AppTextStyles.body),
          ),
          Text(trailingLabel,
              style: AppTextStyles.bodySm.copyWith(
                  color: trailingColor, fontWeight: FontWeight.w600)),
          const SizedBox(width: 4),
          Icon(LucideIcons.chevronDown, size: AppIconSize.sm, color: trailingColor),
        ]),
      ),
    );
  }
}
