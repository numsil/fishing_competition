import 'package:flutter/material.dart';
import '../../../../core/utils/load_error_text.dart';
import '../../../../core/theme/app_radius.dart';
import '../../../../core/utils/entry_fee.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons/lucide_icons.dart';
import '../../../../core/theme/app_colors.dart';
import '../widgets/league_mode_badge.dart';
import '../../data/league_model.dart';
import '../../data/league_repository.dart';
import '../../data/league_live_sync.dart';
import '../../data/my_league_pins.dart';
import '../../../my_league/data/my_league_repository.dart';
import '../../../../core/extensions/theme_extensions.dart';
import '../../../../core/widgets/app_app_bar.dart';
import '../../../../core/theme/app_icon_size.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/widgets/app_tappable.dart';

class LeagueScreen extends ConsumerStatefulWidget {
  const LeagueScreen({super.key});

  @override
  ConsumerState<LeagueScreen> createState() => _LeagueScreenState();
}

class _LeagueScreenState extends ConsumerState<LeagueScreen> {
  int _filter = 0;
  String _query = '';
  final _searchCtrl = TextEditingController();
  final _scrollCtrl = ScrollController();

  // 0=전체, 1=모집중, 2=진행중, 3=종료
  static const _filters = ['전체', '모집중', '진행중', '종료'];
  static const _filterStatuses = ['', 'recruiting', 'in_progress', 'completed'];

  @override
  void initState() {
    super.initState();
    _scrollCtrl.addListener(_onScroll);
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    _scrollCtrl
      ..removeListener(_onScroll)
      ..dispose();
    super.dispose();
  }

  void _onScroll() {
    // 검색/필터 활성 시는 페이지네이션 비활성 (현재 페이지에서만 필터)
    if (_query.isNotEmpty || _filter != 0) return;
    if (!_scrollCtrl.hasClients) return;
    final pos = _scrollCtrl.position;
    if (pos.pixels >= pos.maxScrollExtent - 300) {
      ref.read(leaguesProvider.notifier).loadMore();
    }
  }

  List<League> _applyFilter(List<League> all) {
    var result = all;

    // 상태 필터
    final status = _filterStatuses[_filter];
    if (status.isNotEmpty) {
      result = result.where((l) => l.status == status).toList();
    }

    // 검색어
    final q = _query.trim().toLowerCase();
    if (q.isNotEmpty) {
      result = result
          .where((l) =>
              l.title.toLowerCase().contains(q) ||
              l.location.toLowerCase().contains(q))
          .toList();
    }

    return result;
  }

  /// 당겨서 새로고침. 목록만 다시 받으면 들어갔을 때 상세가 옛 화면이라
  /// '새로고침이 안 먹는다' 로 보인다 — 상세 캐시도 같이 버린다.
  Future<void> _refreshAll() async {
    ref.invalidate(leagueDetailProvider);
    // 목록 셋(전체·참가·개설)을 같이 버린다. 전체 목록만 버리면 하단
    // LIVE 바가 안 내려간다 (invalidateLeagueLists 주석 참고).
    invalidateLeagueLists(ref.invalidate);
    // invalidate 뒤 read 로 기다린다. refresh 는 반환값을 쓰지 않으면
    // unused_result 경고가 나고, 여기서는 목록이 다 올 때까지만 기다리면 된다.
    await ref.read(leaguesProvider.future);
  }

  Widget _leagueCard(League l, {bool isPending = false}) {
    final startStr = DateFormat('M/d').format(l.startTime);
    final endStr = DateFormat('M/d').format(l.endTime);

    _Status stat = _Status.open;
    if (l.status == 'in_progress') {
      stat = _Status.live;
    } else if (l.status == 'completed') {
      stat = _Status.ended;
    } else if (l.status == 'canceled') {
      stat = _Status.canceled;
    }

    return _LeagueItem(
      id: l.id,
      title: l.title,
      location: l.location,
      date: startStr == endStr ? startStr : '$startStr ~ $endStr',
      participants: l.participantsCount,
      max: l.maxParticipants,
      prize: formatEntryFee(l.entryFee, freeLabel: '무료 참가'),
      status: stat,
      rule: l.shortDescription ?? '',
      hostUsername: l.hostUsername,
      startTime: l.startTime,
      endTime: l.endTime,
      isPublic: l.isPublic,
      isTeamMode: l.isTeamMode,
      showBlindBadge: showsBlindBadge(l),
      isPending: isPending,
    );
  }

  @override
  Widget build(BuildContext context) {
    final sub = context.isDark ? AppColors.textSecondary : AppColors.lightTextSub;

    return Scaffold(
      appBar: AppAppBar(
        title: '리그',
        actions: [
          TextButton.icon(
            onPressed: () => context.push('/league/create'),
            icon: Icon(LucideIcons.plus, size: AppIconSize.md, color: context.accentColor),
            label: Text('개설', style: TextStyle(color: context.accentColor, fontWeight: FontWeight.w700)),
          ),
        ],
      ),
      body: Column(
        children: [
          // 검색
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
            child: TextField(
              controller: _searchCtrl,
              onChanged: (v) => setState(() => _query = v),
              decoration: InputDecoration(
                hintText: '지역, 대회명으로 검색',
                hintStyle: AppTextStyles.body.copyWith(color: sub),
                prefixIcon: Icon(LucideIcons.search, color: sub, size: AppIconSize.md),
                suffixIcon: _query.isNotEmpty
                    ? IconButton(
                        icon: Icon(LucideIcons.x, color: sub, size: AppIconSize.sm),
                        onPressed: () {
                          _searchCtrl.clear();
                          setState(() => _query = '');
                        },
                      )
                    : null,
                contentPadding: const EdgeInsets.symmetric(vertical: 12),
              ),
            ),
          ),
          // 필터
          SizedBox(
            height: 36,
            child: ListView.builder(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              itemCount: _filters.length,
              itemBuilder: (_, i) => AppTappable(
                onTap: () => setState(() => _filter = i),
                child: Container(
                  margin: const EdgeInsets.only(right: 8),
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  decoration: BoxDecoration(
                    color: _filter == i ? context.accentColor : (context.isDark ? AppColors.surface2 : AppColors.lightBg),
                    borderRadius: AppRadius.brLg,
                  ),
                  child: Center(
                    child: Text(
                      _filters[i],
                      style: AppTextStyles.bodySm.copyWith(fontWeight: FontWeight.w600, color: _filter == i
                            ? (context.isDark ? Colors.black : Colors.white)
                            : AppColors.textSecondary),
                    ),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 16),
          // 리스트
          Expanded(
            child: ref.watch(leaguesProvider).when(
              skipLoadingOnReload: true,
              data: (leaguesData) {
                // 내 리그는 **따로 받는다.** 전체 목록은 created_at 역순
                // 페이지네이션이라, 참여중인 리그가 뒤 페이지에 있으면
                // 스크롤해 불러올 때까지 아예 보이지 않는다.
                //
                // 로그아웃 상태면 myLeagues 는 에러다 — valueOrNull 로
                // 빈 목록이 되어 섹션이 그려지지 않는다.
                final my = ref.watch(myLeaguesProvider).valueOrNull;
                final pinned = _applyFilter(pinnedMyLeagues(
                  hosted: my?['hosted'] ?? const [],
                  participated: my?['participated'] ?? const [],
                ));
                final pinnedIds = {for (final l in pinned) l.id};
                final waiting = pendingPinnedIds(
                  pinned: pinned,
                  pending: my?['pending'] ?? const [],
                );
                final rest = _applyFilter(leaguesData)
                    .where((l) => !pinnedIds.contains(l.id))
                    .toList();

                if (pinned.isEmpty && rest.isEmpty) {
                  return RefreshIndicator(
                    onRefresh: _refreshAll,
                    child: ListView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      children: [
                        const SizedBox(height: 160),
                        Center(
                          child: Text(
                            _query.isNotEmpty
                                ? '검색 결과가 없습니다.'
                                : '해당하는 리그가 없습니다.',
                            style: const TextStyle(color: Colors.grey),
                          ),
                        ),
                      ],
                    ),
                  );
                }

                final showLoadMore = _query.isEmpty &&
                    _filter == 0 &&
                    ref.read(leaguesProvider.notifier).hasMore &&
                    leaguesData.isNotEmpty;

                // 머리글·카드·로더를 한 줄 목록으로 펴서 ListView 가 그대로
                // 게으르게 그리게 한다 (Column 으로 묶으면 전부 한 번에
                // 만들어진다).
                final rows = <_Row>[
                  if (pinned.isNotEmpty) _Row.header('나의 리그', pinned.length),
                  for (final l in pinned) _Row.league(l),
                  // 내 리그가 없으면 머리글도 없다 — 리그를 아직 안 해 본
                  // 사용자에게는 지금과 똑같은 화면이다.
                  if (pinned.isNotEmpty && rest.isNotEmpty)
                    const _Row.header('전체 리그'),
                  for (final l in rest) _Row.league(l),
                  if (showLoadMore) const _Row.loader(),
                ];

                return RefreshIndicator(
                  onRefresh: _refreshAll,
                  child: ListView.builder(
                    controller: _scrollCtrl,
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    itemCount: rows.length,
                    itemBuilder: (context, index) {
                      final row = rows[index];
                      if (row.isLoader) {
                        return const Padding(
                          padding: EdgeInsets.symmetric(vertical: 16),
                          child: Center(child: CircularProgressIndicator()),
                        );
                      }
                      final title = row.header;
                      if (title != null) {
                        return _SectionHeader(title: title, count: row.count);
                      }
                      final league = row.league!;
                      return _leagueCard(
                        league,
                        isPending: waiting.contains(league.id),
                      );
                    },
                  ),
                );
              },
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (e, st) => RefreshIndicator(
                onRefresh: _refreshAll,
                child: ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  children: [
                    const SizedBox(height: 160),
                    Center(
                      child: Text(loadErrorText(e, subject: '리그').title,
                        style: const TextStyle(color: Colors.grey),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

enum _Status { live, open, ended, canceled }

class _LeagueItem extends StatelessWidget {
  const _LeagueItem({
    required this.id,
    required this.title,
    required this.location,
    required this.date,
    required this.participants,
    required this.max,
    required this.prize,
    required this.status,
    required this.rule,
    required this.hostUsername,
    required this.startTime,
    required this.endTime,
    required this.isPublic,
    required this.isTeamMode,
    required this.showBlindBadge,
    this.isPending = false,
  });

  final String id, title, location, date, prize, rule, hostUsername;
  final int participants, max;
  final _Status status;
  final DateTime startTime, endTime;
  final bool isPublic;
  final bool isTeamMode;

  /// 모집중·진행중인 블라인드 리그라 '블라인드' 배지를 붙이는가.
  final bool showBlindBadge;

  /// 내 참가 신청이 호스트 승인을 기다리는 중인가. 모집중 배지만으로는
  /// 이미 참가한 리그와 구분이 안 된다.
  final bool isPending;

  @override
  Widget build(BuildContext context) {
    final sub = context.isDark ? AppColors.textSecondary : AppColors.lightTextSub;
    final bg = context.isDark ? AppColors.surface1 : AppColors.lightSurface;

    final (statusText, statusColor) = switch (status) {
      _Status.live => ('LIVE', AppColors.live),
      _Status.open => ('모집중', AppColors.success),
      _Status.ended => ('종료', sub),
      _Status.canceled => ('취소', AppColors.danger),
    };

    return AppTappable(
      onTap: () => context.push('/league/detail/$id'),
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: AppRadius.brLg,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // 상단: 상태 + 제목
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                  decoration: BoxDecoration(
                    color: statusColor.withValues(alpha: 0.12),
                    borderRadius: AppRadius.brXs,
                  ),
                  child: Text(
                    statusText,
                    style: AppTextStyles.label.copyWith(color: statusColor),
                  ),
                ),
                const SizedBox(width: 6),
                if (isPending) ...[
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                    decoration: BoxDecoration(
                      color: AppColors.warning.withValues(alpha: 0.12),
                      borderRadius: AppRadius.brXs,
                    ),
                    child: Text(
                      '승인 대기',
                      style: AppTextStyles.label.copyWith(color: AppColors.warning),
                    ),
                  ),
                  const SizedBox(width: 6),
                ],
                _VisibilityBadge(isPublic: isPublic, sub: sub),
                if (isTeamMode) ...[
                  const SizedBox(width: 6),
                  const LeagueModeBadge(isTeamMode: true),
                ],
                if (showBlindBadge) ...[
                  const SizedBox(width: 6),
                  const LeagueBlindBadge(),
                ],
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    title,
                    style: AppTextStyles.body.copyWith(fontWeight: FontWeight.w700),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            // 중간: 정보
            Row(
              children: [
                Icon(LucideIcons.mapPin, size: AppIconSize.xs, color: sub),
                const SizedBox(width: 4),
                Flexible(
                  child: Text(location,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.bodySm.copyWith(color: sub)),
                ),
                const SizedBox(width: 12),
                Icon(LucideIcons.calendar, size: AppIconSize.xs, color: sub),
                const SizedBox(width: 4),
                Text(date, style: AppTextStyles.bodySm.copyWith(color: sub)),
                if (hostUsername.isNotEmpty) ...[
                  const SizedBox(width: 12),
                  Icon(LucideIcons.user, size: AppIconSize.xs, color: sub),
                  const SizedBox(width: 4),
                  Flexible(
                    child: Text(hostUsername,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTextStyles.bodySm.copyWith(color: sub)),
                  ),
                ],
              ],
            ),
            if (startTime.hour != 0 || startTime.minute != 0 ||
                endTime.hour != 0 || endTime.minute != 0) ...[
              const SizedBox(height: 4),
              Row(
                children: [
                  Icon(LucideIcons.clock, size: AppIconSize.xs, color: sub),
                  const SizedBox(width: 4),
                  Text(
                    '${DateFormat('HH:mm').format(startTime)} ~ ${DateFormat('HH:mm').format(endTime)}',
                    style: AppTextStyles.bodySm.copyWith(color: sub),
                  ),
                ],
              ),
            ],
            const SizedBox(height: 12),
            // 하단: 참가 바 + 상금 + 규칙
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('$participants / $max명', style: AppTextStyles.bodySm.copyWith(color: sub)),
                      const SizedBox(height: 4),
                      ClipRRect(
                        borderRadius: AppRadius.brXs,
                        child: LinearProgressIndicator(
                          value: participants / max,
                          backgroundColor: context.isDark
                              ? AppColors.surface2
                              : AppColors.lightBg,
                          valueColor: AlwaysStoppedAnimation(context.accentColor),
                          minHeight: 3,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 16),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      prize,
                      style: AppTextStyles.bodySm.copyWith(fontWeight: FontWeight.w700, color: context.accentColor),
                    ),
                    Text(rule, style: AppTextStyles.bodySm.copyWith(color: sub)),
                  ],
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _VisibilityBadge extends StatelessWidget {
  const _VisibilityBadge({required this.isPublic, required this.sub});
  final bool isPublic;
  final Color sub;

  @override
  Widget build(BuildContext context) {
    final color = isPublic ? AppColors.success : sub;
    final icon = isPublic ? LucideIcons.globe : LucideIcons.lock;
    final label = isPublic ? '공개' : '비공개';
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.10),
        borderRadius: AppRadius.brXs,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: AppIconSize.xs, color: color),
          const SizedBox(width: 3),
          Text(
            label,
            style: AppTextStyles.label.copyWith(color: color),
          ),
        ],
      ),
    );
  }
}

/// 리그 목록의 한 줄. 머리글·리그 카드·더 불러오기 로더 중 하나다.
class _Row {
  const _Row.header(this.header, [this.count])
      : league = null,
        isLoader = false;
  const _Row.league(this.league)
      : header = null,
        count = null,
        isLoader = false;
  const _Row.loader()
      : header = null,
        count = null,
        league = null,
        isLoader = true;

  final String? header;

  /// 머리글 옆에 보일 개수. 전체 리그는 총 개수를 모르므로 null 이다.
  final int? count;
  final League? league;
  final bool isLoader;
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({required this.title, this.count});

  final String title;
  final int? count;

  @override
  Widget build(BuildContext context) {
    final sub =
        context.isDark ? AppColors.textSecondary : AppColors.lightTextSub;
    return Padding(
      padding: const EdgeInsets.only(top: 4, bottom: 8),
      child: Row(
        children: [
          Text(
            title,
            style: AppTextStyles.body.copyWith(fontWeight: FontWeight.w700),
          ),
          if (count != null) ...[
            const SizedBox(width: 6),
            Text('$count',
                style: AppTextStyles.bodySm
                    .copyWith(color: sub, fontWeight: FontWeight.w700)),
          ],
        ],
      ),
    );
  }
}
