import 'dart:io';
import '../../../../core/theme/app_radius.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import '../../../../core/utils/load_error_text.dart';
import '../../../../core/widgets/empty_state.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import '../../../../core/services/catch_camera_service.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:intl/intl.dart';
import '../../../../core/router/app_router.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../league/presentation/widgets/league_mode_badge.dart';
import '../../../../core/widgets/app_snack_bar.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_icon_button.dart';
import '../../../../core/widgets/app_app_bar.dart';
import '../../../../core/widgets/app_card.dart';
import '../../data/my_league_repository.dart';
import '../../../league/data/league_invite_repository.dart';
import '../../../league/data/league_model.dart';
import '../../../feed/data/post_model.dart';
import '../../../profile/data/profile_repository.dart';
import '../../../../core/extensions/theme_extensions.dart';
import '../../../../core/theme/app_icon_size.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/widgets/app_tappable.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../league/data/league_live_sync.dart';

/// 개인 기록 일괄 등록 시 한 번에 고를 수 있는 최대 사진 수.
/// 순차 업로드라 장수가 늘수록 대기 시간이 길어져 상한을 둔다.
const int _kMaxBatchPhotos = 10;

class MyLeagueScreen extends ConsumerStatefulWidget {
  const MyLeagueScreen({super.key});

  @override
  ConsumerState<MyLeagueScreen> createState() => _MyLeagueScreenState();
}

class _MyLeagueScreenState extends ConsumerState<MyLeagueScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tab;

  @override
  void initState() {
    super.initState();
    _tab = TabController(length: 3, vsync: this);
  }

  @override
  void dispose() {
    _tab.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final sub = context.isDark ? AppColors.textSecondary : AppColors.lightTextSub;
    final cardBg = context.isDark ? AppColors.surface1 : Colors.white;
    final divColor = context.isDark ? AppColors.surface2 : AppColors.lightDivider;

    // Scaffold는 myLeaguesProvider 밖에 위치 — AppBar/TabBar는 rebuild되지 않음
    return Scaffold(
      appBar: AppAppBar(
        title: '나의 리그',
        bottom: TabBar(
          controller: _tab,
          tabs: const [
            Tab(text: '개인 기록'),
            Tab(text: '참여 리그'),
            Tab(text: '개설한 리그'),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tab,
        children: [
          _PersonalRecordTab(
            isDark: context.isDark,
            accent: context.accentColor,
            sub: sub,
            cardBg: cardBg,
            divColor: divColor,
          ),
          // 각 탭이 myLeaguesProvider를 독립적으로 구독
          _ActiveTabConsumer(
            isDark: context.isDark,
            accent: context.accentColor,
            sub: sub,
            cardBg: cardBg,
            divColor: divColor,
          ),
          _MyLeaguesConsumer(
            isDark: context.isDark,
            accent: context.accentColor,
            sub: sub,
            cardBg: cardBg,
            divColor: divColor,
          ),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────
//  참여 리그 탭 ConsumerWidget — myLeaguesProvider 전용
// ─────────────────────────────────────────────────────────────────

class _ActiveTabConsumer extends ConsumerWidget {
  const _ActiveTabConsumer({
    required this.isDark,
    required this.accent,
    required this.sub,
    required this.cardBg,
    required this.divColor,
  });
  final bool isDark;
  final Color accent, sub, cardBg, divColor;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return ref.watch(myLeaguesProvider).when(
      skipLoadingOnReload: true,
      data: (myLeaguesMap) {
        final participated = myLeaguesMap['participated'] ?? [];
        return _ActiveTab(
          leagues: participated,
          isDark: isDark,
          accent: accent,
          sub: sub,
          cardBg: cardBg,
          divColor: divColor,
          onRefresh: () async {
            // 목록 셋을 같이 버린다. 하나만 버리면 하단 LIVE 바가
            // 안 내려간다 (invalidateLeagueLists 주석 참고).
            invalidateLeagueLists(ref.invalidate);
            ref.invalidate(mySeasonStatsProvider);
            ref.invalidate(myProfileProvider);
          },
        );
      },
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, st) => Center(child: Text(loadErrorText(e, subject: '기록').title)),
    );
  }
}

// ─────────────────────────────────────────────────────────────────
//  개설한 리그 탭 ConsumerWidget — myLeaguesProvider 전용
// ─────────────────────────────────────────────────────────────────

class _MyLeaguesConsumer extends ConsumerWidget {
  const _MyLeaguesConsumer({
    required this.isDark,
    required this.accent,
    required this.sub,
    required this.cardBg,
    required this.divColor,
  });
  final bool isDark;
  final Color accent, sub, cardBg, divColor;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return ref.watch(myLeaguesProvider).when(
      skipLoadingOnReload: true,
      data: (myLeaguesMap) {
        final hosted = myLeaguesMap['hosted'] ?? [];
        return _MyLeaguesTab(
          leagues: hosted,
          isDark: isDark,
          accent: accent,
          sub: sub,
          cardBg: cardBg,
          divColor: divColor,
          onRefresh: () async => invalidateLeagueLists(ref.invalidate),
        );
      },
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, st) => Center(child: Text(loadErrorText(e, subject: '기록').title)),
    );
  }
}

// ── 참여중 탭 ─────────────────────────────────────────────
class _ActiveTab extends StatelessWidget {
  const _ActiveTab({
    required this.leagues,
    required this.isDark,
    required this.accent,
    required this.sub,
    required this.cardBg,
    required this.divColor,
    required this.onRefresh,
  });
  final List<League> leagues;
  final bool isDark;
  final Color accent, sub, cardBg, divColor;
  final Future<void> Function() onRefresh;

  @override
  Widget build(BuildContext context) {
    if (leagues.isEmpty) {
      return RefreshIndicator(
        onRefresh: onRefresh,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
          children: [
            const _ReceivedInvitesBanner(),
            SizedBox(
              height: MediaQuery.of(context).size.height * 0.55,
              child: _EmptyStateWithCta(
                isDark: isDark,
                sub: sub,
                message: '참여중인 리그가 없습니다',
                buttonLabel: '리그 찾아보기',
                onTap: () => context.go(AppRoutes.league),
              ),
            ),
          ],
        ),
      );
    }

    final liveLeagues = leagues.where((l) => l.status == 'in_progress').toList();
    final recruitingLeagues = leagues.where((l) => l.status == 'recruiting').toList();
    final completedLeagues = leagues.where((l) => l.status == 'completed').toList();

    return RefreshIndicator(
      onRefresh: onRefresh,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(16),
        children: [
          const _ReceivedInvitesBanner(),
          _MySummaryCard(activeCount: leagues.length, isDark: isDark, accent: accent, sub: sub, cardBg: cardBg, divColor: divColor),

          // ── 진행중 리그 섹션 ─────────────────────────
          if (liveLeagues.isNotEmpty) ...[
            const SizedBox(height: 20),
            Row(children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                decoration: BoxDecoration(
                  color: AppColors.live,
                  borderRadius: AppRadius.brXs,
                ),
                child: Text('LIVE',
                    style: AppTextStyles.label.copyWith(color: Colors.white)),
              ),
              const SizedBox(width: 8),
              Text('진행중 리그 ${liveLeagues.length}개',
                  style: AppTextStyles.bodySm.copyWith(fontWeight: FontWeight.w700, color: sub)),
            ]),
            const SizedBox(height: 10),
            ...liveLeagues.map((e) => _ActiveLeagueCard(
                  league: e,
                  isDark: isDark,
                  accent: accent,
                  sub: sub,
                  cardBg: cardBg,
                  divColor: divColor,
                )),
          ],

          // ── 모집중 리그 섹션 ─────────────────────────
          if (recruitingLeagues.isNotEmpty) ...[
            const SizedBox(height: 20),
            Text('참여중인 리그 ${recruitingLeagues.length}개',
                style: AppTextStyles.bodySm.copyWith(fontWeight: FontWeight.w700, color: sub)),
            const SizedBox(height: 10),
            ...recruitingLeagues.map((e) => _ActiveLeagueCard(
                  league: e,
                  isDark: isDark,
                  accent: accent,
                  sub: sub,
                  cardBg: cardBg,
                  divColor: divColor,
                )),
          ],

          // ── 종료된 리그 섹션 ─────────────────────────
          if (completedLeagues.isNotEmpty) ...[
            const SizedBox(height: 20),
            Text('종료된 리그 ${completedLeagues.length}개',
                style: AppTextStyles.bodySm.copyWith(fontWeight: FontWeight.w700, color: sub)),
            const SizedBox(height: 10),
            ...completedLeagues.map((e) => _ActiveLeagueCard(
                  league: e,
                  isDark: isDark,
                  accent: accent,
                  sub: sub,
                  cardBg: cardBg,
                  divColor: divColor,
                )),
          ],
        ],
      ),
    );
  }
}

class _MySummaryCard extends ConsumerWidget {
  const _MySummaryCard({
    required this.activeCount,
    required this.isDark,
    required this.accent,
    required this.sub,
    required this.cardBg,
    required this.divColor,
  });
  final int activeCount;
  final bool isDark;
  final Color accent, sub, cardBg, divColor;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final statsAsync = ref.watch(mySeasonStatsProvider);

    final profileAsync = ref.watch(myProfileProvider);

    String totalFishValue = '...';
    String fishValue = '...';
    statsAsync.whenData((stats) {
      totalFishValue = stats.totalFishCount != null ? '${stats.totalFishCount}마리' : '-';
      fishValue = stats.maxFishLength != null
          ? '${stats.maxFishLength!.toStringAsFixed(1)}cm'
          : '-';
    });
    if (statsAsync.hasError) {
      totalFishValue = '-';
      fishValue = '-';
    }
    final leagueScoreValue = profileAsync.maybeWhen(
      data: (p) => '${p.leagueScore}pt',
      orElse: () => '-',
    );

    return AppCard(
      padding: const EdgeInsets.all(16),
      radius: 16,
      borderColor: context.isDark ? AppColors.surface2 : AppColors.lightDivider,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(LucideIcons.trophy, size: AppIconSize.sm, color: AppColors.gold),
              const SizedBox(width: 8),
              Text('내 시즌 현황', style: AppTextStyles.bodySm.copyWith(fontWeight: FontWeight.w700, color: sub)),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              _SummaryItem(value: '$activeCount', label: '참여중', accent: accent),
              _Divider(divColor: divColor),
              _SummaryItem(value: totalFishValue, label: '총 마리수', accent: accent),
              _Divider(divColor: divColor),
              _SummaryItem(value: fishValue, label: '최대어', accent: accent),
              _Divider(divColor: divColor),
              _SummaryItem(value: leagueScoreValue, label: '누적 점수', accent: accent),
            ],
          ),
        ],
      ),
    );
  }
}

class _SummaryItem extends StatelessWidget {
  const _SummaryItem({required this.value, required this.label, required this.accent});
  final String value, label;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(
        children: [
          Text(value, style: AppTextStyles.h3.copyWith(fontWeight: FontWeight.w700, color: accent)),
          const SizedBox(height: 2),
          Text(label, style: AppTextStyles.label.copyWith(color: AppColors.textSecondary)),
        ],
      ),
    );
  }
}

class _Divider extends StatelessWidget {
  const _Divider({required this.divColor});
  final Color divColor;

  @override
  Widget build(BuildContext context) {
    return Container(width: 1, height: 28, color: divColor);
  }
}

class _ActiveLeagueCard extends StatelessWidget {
  const _ActiveLeagueCard({
    required this.league,
    required this.isDark,
    required this.accent,
    required this.sub,
    required this.cardBg,
    required this.divColor,
  });
  final League league;
  final bool isDark;
  final Color accent, sub, cardBg, divColor;

  @override
  Widget build(BuildContext context) {
    final isLive = league.status == 'in_progress';
    final isUpcoming = league.status == 'recruiting';
    final type = isLive ? 'live' : isUpcoming ? 'upcoming' : 'history';

    final startStr = DateFormat('yyyy.MM.dd').format(league.startTime);
    final endStr = DateFormat('yyyy.MM.dd').format(league.endTime);

    return AppTappable(
      onTap: () => context.push(
        '${AppRoutes.myLeagueDetail}/${league.id}?type=$type',
      ),
      child: AppCard(
        margin: const EdgeInsets.only(bottom: 12),
        padding: EdgeInsets.zero,
        radius: 16,
        borderColor: isLive ? accent.withValues(alpha: 0.4) : (isDark ? AppColors.surface2 : AppColors.lightDivider),
        borderWidth: isLive ? 1.5 : 1,
        child: Column(
        children: [
          // 헤더
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 14, 14, 0),
            child: Row(
              children: [
                // 상태 뱃지
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: isLive
                        ? AppColors.live.withValues(alpha: 0.12)
                        : isUpcoming
                            ? accent.withValues(alpha: 0.1)
                            : sub.withValues(alpha: 0.12),
                    borderRadius: AppRadius.brXs,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (isLive) ...[
                        Container(
                          width: 6, height: 6,
                          decoration: const BoxDecoration(
                            color: AppColors.live,
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 4),
                        Text('진행중',
                            style: AppTextStyles.label.copyWith(color: AppColors.live)),
                      ] else if (isUpcoming) ...[
                        Text('모집중',
                            style: AppTextStyles.label.copyWith(color: accent)),
                      ] else ...[
                        Text('종료',
                            style: AppTextStyles.label.copyWith(color: sub)),
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: 6),
                _VisibilityBadge(isPublic: league.isPublic, sub: sub),
                if (league.isTeamMode) ...[
                  const SizedBox(width: 6),
                  const LeagueModeBadge(isTeamMode: true),
                ],
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    league.title,
                    style: AppTextStyles.body.copyWith(fontWeight: FontWeight.w700),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
          ),

          // 정보 행
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 8, 14, 0),
            child: Row(
              children: [
                Icon(LucideIcons.mapPin, size: AppIconSize.xs, color: sub),
                const SizedBox(width: 4),
                Flexible(
                  child: Text(
                    league.location,
                    style: AppTextStyles.bodySm.copyWith(color: sub),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const SizedBox(width: 12),
                Icon(LucideIcons.calendar, size: AppIconSize.xs, color: sub),
                const SizedBox(width: 4),
                Flexible(
                  child: Text(
                    '$startStr ~ $endStr',
                    style: AppTextStyles.bodySm.copyWith(color: sub),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                if (league.startTime.hour != 0 || league.startTime.minute != 0 ||
                    league.endTime.hour != 0 || league.endTime.minute != 0) ...[
                  const SizedBox(width: 12),
                  Icon(LucideIcons.clock, size: AppIconSize.xs, color: sub),
                  const SizedBox(width: 4),
                  Text(
                    '${DateFormat('HH:mm').format(league.startTime)} ~ ${DateFormat('HH:mm').format(league.endTime)}',
                    style: AppTextStyles.bodySm.copyWith(color: sub),
                  ),
                ],
              ],
            ),
          ),

          const SizedBox(height: 12),
          const Divider(height: 1),

          // 내 기록
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
            child: Row(
              children: [
                _RecordChip(
                  label: '내 순위',
                  value: '-',
                  color: accent,
                  sub: sub,
                  isDark: isDark,
                  divColor: divColor,
                ),
                const SizedBox(width: 10),
                _RecordChip(
                  label: '내 최대어',
                  value: '-',
                  color: accent,
                  sub: sub,
                  isDark: isDark,
                  divColor: divColor,
                ),
                const SizedBox(width: 10),
                _RecordChip(
                  label: '참가자',
                  value: '${league.participantsCount}명',
                  color: accent,
                  sub: sub,
                  isDark: isDark,
                  divColor: divColor,
                ),
                const Spacer(),
                Icon(LucideIcons.chevronRight, size: AppIconSize.sm, color: sub),
              ],
            ),
          ),
        ],
      ),
      ),
    );
  }
}

class _RecordChip extends StatelessWidget {
  const _RecordChip({
    required this.label,
    required this.value,
    required this.color,
    required this.sub,
    required this.isDark,
    required this.divColor,
  });
  final String label, value;
  final Color color, sub, divColor;
  final bool isDark;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        color: isDark ? AppColors.surface1 : AppColors.lightBg,
        borderRadius: AppRadius.brSm,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: AppTextStyles.label.copyWith(color: sub)),
          const SizedBox(height: 2),
          Text(value, style: AppTextStyles.bodySm.copyWith(fontWeight: FontWeight.w700, color: color)),
        ],
      ),
    );
  }
}

// ── 개인 기록 탭 ─────────────────────────────────────────
class _PersonalRecordTab extends ConsumerStatefulWidget {
  const _PersonalRecordTab({
    required this.isDark,
    required this.accent,
    required this.sub,
    required this.cardBg,
    required this.divColor,
  });
  final bool isDark;
  final Color accent, sub, cardBg, divColor;

  @override
  ConsumerState<_PersonalRecordTab> createState() => _PersonalRecordTabState();
}

class _PersonalRecordTabState extends ConsumerState<_PersonalRecordTab> {
  bool _selectMode = false;
  final List<Post> _orderedSelected = [];

  void _toggleSelect(Post post) {
    final already = _orderedSelected.any((p) => p.id == post.id);
    if (!already && _orderedSelected.length >= 5) return;
    setState(() {
      if (already) {
        _orderedSelected.removeWhere((p) => p.id == post.id);
      } else {
        _orderedSelected.add(post);
      }
    });
  }

  void _exitSelectMode() {
    setState(() {
      _selectMode = false;
      _orderedSelected.clear();
    });
  }

  bool get isDark => widget.isDark;
  Color get accent => widget.accent;
  Color get sub => widget.sub;
  Color get cardBg => widget.cardBg;
  Color get divColor => widget.divColor;

  @override
  Widget build(BuildContext context) {
    final profileAsync = ref.watch(myProfileProvider);
    final postsAsync = ref.watch(myPersonalRecordsProvider);

    ref.listen(myPersonalRecordsProvider, (_, next) {
      if (next.hasValue && _selectMode) {
        _exitSelectMode();
      }
    });

    return Stack(
      children: [
        RefreshIndicator(
          color: accent,
          onRefresh: () async {
            ref.invalidate(myProfileProvider);
            ref.invalidate(myPersonalRecordsProvider);
          },
          child: postsAsync.when(
            skipLoadingOnReload: true,
            data: (posts) {
              final verifiedCount = posts.where((p) => p.reviewStatus == 'approved').length;
              final lunkerCount = posts.where((p) => p.isLunker).length;
              double? maxLen;
              Post? maxPost;
              for (final p in posts) {
                if (p.length != null && (maxLen == null || p.length! > maxLen)) {
                  maxLen = p.length;
                  maxPost = p;
                }
              }

              return CustomScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                slivers: [
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                      child: _CatchDashboard(
                        isDark: isDark,
                        accent: accent,
                        sub: sub,
                        cardBg: cardBg,
                        divColor: divColor,
                        postsCount: posts.length,
                        verifiedCount: verifiedCount,
                        lunkerCount: lunkerCount,
                        maxLength: maxLen,
                        maxPost: maxPost,
                        anglerScore: profileAsync.valueOrNull?.anglerScore ?? 0,
                      ),
                    ),
                  ),
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                      child: Row(
                        children: [
                          Icon(LucideIcons.image, size: AppIconSize.sm, color: sub),
                          const SizedBox(width: 6),
                          Text('내 조과 앨범 ${posts.length}장',
                              style: AppTextStyles.bodySm.copyWith(fontWeight: FontWeight.w700, color: sub)),
                          const Spacer(),
                          if (posts.isNotEmpty)
                            AppTappable(
                              onTap: () {
                                if (_selectMode) {
                                  _exitSelectMode();
                                } else {
                                  setState(() => _selectMode = true);
                                }
                              },
                              child: Text(
                                _selectMode ? '취소' : '선택',
                                style: AppTextStyles.bodySm.copyWith(fontWeight: FontWeight.w600, color: accent),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                  if (posts.isEmpty)
                    SliverToBoxAdapter(
                      child: _EmptyCatchAlbum(isDark: isDark, sub: sub),
                    )
                  else
                    SliverPadding(
                      padding: const EdgeInsets.fromLTRB(2, 0, 2, 16),
                      sliver: SliverGrid(
                        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 3,
                          crossAxisSpacing: 2,
                          mainAxisSpacing: 2,
                        ),
                        delegate: SliverChildBuilderDelegate(
                          (_, i) {
                            final post = posts[i];
                            final isSelected = _orderedSelected.any((p) => p.id == post.id);
                            final selectedIndex = _orderedSelected.indexWhere((p) => p.id == post.id);
                            final maxReached = _orderedSelected.length >= 5;
                            final dimmed = _selectMode && !isSelected && maxReached;

                            return AppTappable(
                              onTap: () {
                                if (_selectMode) {
                                  if (!isSelected && maxReached) return;
                                  _toggleSelect(post);
                                } else {
                                  context.push(AppRoutes.personalRecordDetail, extra: post);
                                }
                              },
                              child: Opacity(
                                opacity: dimmed ? 0.4 : 1.0,
                                child: Stack(
                                  fit: StackFit.expand,
                                  children: [
                                    CachedNetworkImage(
                                      imageUrl: post.imageUrl,
                                      fit: BoxFit.cover,
                                      errorWidget: (_, __, ___) => Container(
                                        color: isDark ? AppColors.surface2 : AppColors.lightDivider,
                                        child: Icon(LucideIcons.image, size: AppIconSize.lg, color: sub),
                                      ),
                                    ),
                                    // 선택 오버레이
                                    if (_selectMode && isSelected)
                                      Container(color: Colors.blue.withValues(alpha: 0.35)),
                                    // 선택 순번 뱃지
                                    if (_selectMode)
                                      Positioned(
                                        top: 6, right: 6,
                                        child: isSelected
                                            ? Container(
                                                width: 22, height: 22,
                                                decoration: BoxDecoration(
                                                  color: Colors.blue,
                                                  shape: BoxShape.circle,
                                                  border: Border.all(color: Colors.white, width: 1.5),
                                                ),
                                                child: Center(
                                                  child: Text(
                                                    '${selectedIndex + 1}',
                                                    style: AppTextStyles.bodySm.copyWith(color: Colors.white, fontWeight: FontWeight.w700),
                                                  ),
                                                ),
                                              )
                                            : Container(
                                                width: 22, height: 22,
                                                decoration: BoxDecoration(
                                                  shape: BoxShape.circle,
                                                  border: Border.all(color: Colors.white, width: 1.5),
                                                  color: Colors.black.withValues(alpha: 0.3),
                                                ),
                                              ),
                                      ),
                                    // 런커 뱃지
                                    if (post.isLunker)
                                      Positioned(
                                        bottom: 4, right: 4,
                                        child: Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                                          decoration: BoxDecoration(
                                            color: AppColors.gold,
                                            borderRadius: AppRadius.brXs,
                                          ),
                                          child: Text(
                                            post.length != null ? '${post.length}cm' : '런커',
                                            style: AppTextStyles.label.copyWith(color: Colors.black),
                                          ),
                                        ),
                                      ),
                                    // 인증 / 거부 / 인증중 뱃지
                                    if (post.reviewStatus == 'approved')
                                      Positioned(
                                        bottom: 4, left: 4,
                                        child: Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                                          decoration: BoxDecoration(
                                            color: Colors.green.withValues(alpha: 0.85),
                                            borderRadius: AppRadius.brXs,
                                          ),
                                          child: Icon(LucideIcons.badgeCheck, size: AppIconSize.xs, color: Colors.white),
                                        ),
                                      )
                                    else if (post.reviewStatus == 'rejected')
                                      Positioned(
                                        bottom: 4, left: 4,
                                        child: Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                                          decoration: BoxDecoration(
                                            color: AppColors.dangerSolid.withValues(alpha: 0.9),
                                            borderRadius: AppRadius.brXs,
                                          ),
                                          child: Text('거부',
                                              style: AppTextStyles.label.copyWith(color: Colors.white)),
                                        ),
                                      )
                                    else if (post.reviewStatus == 'pending')
                                      Positioned(
                                        bottom: 4, left: 4,
                                        child: Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                                          decoration: BoxDecoration(
                                            color: Colors.orange.withValues(alpha: 0.9),
                                            borderRadius: AppRadius.brXs,
                                          ),
                                          child: Text('인증중',
                                              style: AppTextStyles.label.copyWith(color: Colors.white)),
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                            );
                          },
                          childCount: posts.length,
                        ),
                      ),
                    ),
                  // 하단 버튼 영역 확보
                  const SliverToBoxAdapter(child: SizedBox(height: 90)),
                ],
              );
            },
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (e, _) => _loadError(context, e, '기록'),
          ),
        ),
        // ── 하단 고정 버튼 (카메라 + 앨범 / 선택 모드) ──
        Positioned(
          left: 16, right: 16, bottom: 16,
          child: _selectMode
              ? AppButton(
                  fullWidth: true,
                  label: _orderedSelected.isEmpty
                      ? '사진을 선택하세요'
                      : '${_orderedSelected.length}장 선택됨 · 피드에 공유하기',
                  onPressed: _orderedSelected.isEmpty
                      ? null
                      : () async {
                          final result = await context.push<bool>(
                            AppRoutes.albumBundleShare,
                            extra: List<Post>.from(_orderedSelected),
                          );
                          if (result == true && mounted) {
                            _exitSelectMode();
                            // ignore: use_build_context_synchronously
                            AppSnackBar.success(context, '피드에 공유되었습니다 🎣');
                          }
                        },
                )
              : Row(
                  children: [
                    // 테두리 대신 면으로 구분한다 (spec §3.2). 높이 48 은
                    // 옆 AppButton 과 같다.
                    AppIconButton(
                      icon: LucideIcons.folderOpen,
                      size: AppIconButtonSize.lg,
                      filled: true,
                      semanticLabel: '갤러리에서 사진 선택',
                      onTap: () async {
                        // 여러 장 선택 가능. 1장이면 기존 단일 화면,
                        // 2장 이상이면 사진별로 길이를 받는 일괄 등록 화면으로.
                        List<File> picked = const [];
                        try {
                          final imgs = await ImagePicker().pickMultiImage(
                            imageQuality: 85,
                            maxWidth: 1280,
                            limit: _kMaxBatchPhotos,
                          );
                          picked = imgs.map((x) => File(x.path)).toList();
                        } catch (e) {
                          if (context.mounted) AppSnackBar.error(context, actionErrorText(e, failed: '갤러리를 열지 못했어요.'));
                          return;
                        }
                        if (picked.isEmpty || !context.mounted) return;
                        if (picked.length > _kMaxBatchPhotos) {
                          picked = picked.sublist(0, _kMaxBatchPhotos);
                          AppSnackBar.warning(
                              context, '한 번에 최대 $_kMaxBatchPhotos장까지 등록할 수 있습니다');
                        }
                        if (picked.length == 1) {
                          await context.push(AppRoutes.personalCatch, extra: picked.first);
                        } else {
                          await context.push(AppRoutes.personalCatchBatch, extra: picked);
                        }
                      },
                    ),
                    const SizedBox(width: AppSpacing.md),
                    // 그림자(elevation 6 + 초록 shadowColor)를 지웠다 —
                    // 버튼은 그림자를 쓰지 않는다 (spec §3.2). 라벨이
                    // "사진 촬영"을 이미 말하므로 카메라 아이콘도 뺀다.
                    Expanded(
                      child: AppButton(
                        label: '사진 촬영하기',
                        fullWidth: true,
                        onPressed: () async {
                          File? captured;
                          try {
                            // 안드로이드에서 카메라 중 앱이 종료돼도 사진을
                            // 되찾는다 (catch_camera_service.dart).
                            captured = await CatchCamera.takePhoto(
                              kind: CatchKind.personal,
                            );
                          } catch (e) {
                            if (context.mounted) AppSnackBar.error(context, actionErrorText(e, failed: '카메라를 열지 못했어요.'));
                            return;
                          }
                          if (captured == null || !context.mounted) return;
                          await context.push(AppRoutes.personalCatch, extra: captured);
                        },
                      ),
                    ),
                  ],
                ),
        ),
      ],
    );
  }
}

class _CatchDashboard extends StatelessWidget {
  const _CatchDashboard({
    required this.isDark,
    required this.accent,
    required this.sub,
    required this.cardBg,
    required this.divColor,
    required this.postsCount,
    required this.verifiedCount,
    required this.lunkerCount,
    required this.maxLength,
    required this.maxPost,
    required this.anglerScore,
  });

  final bool isDark;
  final Color accent, sub, cardBg, divColor;
  final int postsCount, verifiedCount, lunkerCount;
  final double? maxLength;
  final Post? maxPost;
  final int anglerScore;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // 메인 통계
        AppCard(
          padding: const EdgeInsets.all(16),
          radius: 16,
          borderColor: divColor,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(LucideIcons.fish, size: AppIconSize.sm, color: accent),
                  const SizedBox(width: 8),
                  Text('조과 대시보드',
                      style: AppTextStyles.bodySm.copyWith(fontWeight: FontWeight.w700, color: sub)),
                ],
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  _SummaryItem(value: '$postsCount', label: '기록', accent: accent),
                  _Divider(divColor: divColor),
                  _SummaryItem(value: '$verifiedCount', label: '인증 조과', accent: Colors.green),
                  _Divider(divColor: divColor),
                  _SummaryItem(value: '$lunkerCount', label: '런커', accent: AppColors.gold),
                  _Divider(divColor: divColor),
                  _SummaryItem(value: '${anglerScore}pt', label: '앵글러 점수', accent: accent),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _EmptyCatchAlbum extends StatelessWidget {
  const _EmptyCatchAlbum({required this.isDark, required this.sub});
  final bool isDark;
  final Color sub;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
      child: Column(
        children: [
          Icon(LucideIcons.camera,
              size: 52, color: isDark ? AppColors.surface3 : AppColors.lightDivider),
          const SizedBox(height: 16),
          Text('아직 조과 기록이 없어요',
              style: AppTextStyles.body.copyWith(fontWeight: FontWeight.w600, color: sub)),
          const SizedBox(height: 6),
          Text('아래 "사진 촬영하기"로 첫 조과를 남겨보세요',
              textAlign: TextAlign.center, style: AppTextStyles.bodySm.copyWith(color: sub)),
        ],
      ),
    );
  }
}

// ── 빈 상태 ───────────────────────────────────────────────
// CTA 버튼이 포함된 빈 상태 위젯 (my_league 전용)
// core EmptyState는 정적 안내용이므로 별도 유지
class _EmptyStateWithCta extends StatelessWidget {
  const _EmptyStateWithCta({
    required this.isDark,
    required this.sub,
    required this.message,
    required this.buttonLabel,
    required this.onTap,
  });
  final bool isDark;
  final Color sub;
  final String message, buttonLabel;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(LucideIcons.search, size: 56, color: isDark ? AppColors.surface3 : AppColors.lightDivider),
          const SizedBox(height: 16),
          Text(message, style: AppTextStyles.body.copyWith(color: sub)),
          const SizedBox(height: 20),
          AppButton(fullWidth: true, label: buttonLabel, onPressed: onTap),
        ],
      ),
    );
  }
}

// ── 개설한 리그 탭 ────────────────────────────────────────
class _MyLeaguesTab extends StatelessWidget {
  const _MyLeaguesTab({
    required this.leagues,
    required this.isDark,
    required this.accent,
    required this.sub,
    required this.cardBg,
    required this.divColor,
    required this.onRefresh,
  });
  final List<League> leagues;
  final bool isDark;
  final Color accent, sub, cardBg, divColor;
  final Future<void> Function() onRefresh;

  @override
  Widget build(BuildContext context) {
    if (leagues.isEmpty) {
      return RefreshIndicator(
        onRefresh: onRefresh,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          children: [
            SizedBox(
              height: MediaQuery.of(context).size.height * 0.6,
              child: _EmptyStateWithCta(
                isDark: isDark,
                sub: sub,
                message: '개설한 리그가 없습니다',
                buttonLabel: '리그 개설하기',
                onTap: () => context.go(AppRoutes.league),
              ),
            ),
          ],
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: onRefresh,
      child: ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.all(16),
      children: [
        // 요약 카드
        AppCard(
          padding: const EdgeInsets.all(16),
          radius: 16,
          borderColor: divColor,
          child: Row(
            children: [
              Expanded(
                child: _SummaryItem(
                  value: '${leagues.length}개',
                  label: '총 개설',
                  accent: accent,
                ),
              ),
              Container(width: 1, height: 36, color: divColor),
              Expanded(
                child: _SummaryItem(
                  value: '${leagues.where((l) => l.status == 'in_progress').length}개',
                  label: '진행중',
                  accent: AppColors.live,
                ),
              ),
              Container(width: 1, height: 36, color: divColor),
              Expanded(
                child: _SummaryItem(
                  value: '${leagues.fold<int>(0, (s, l) => s + l.participantsCount)}명',
                  label: '총 참가자',
                  accent: accent,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),
        Text('개설한 리그 ${leagues.length}개',
            style: AppTextStyles.bodySm.copyWith(fontWeight: FontWeight.w700, color: sub)),
        const SizedBox(height: 10),
        ...leagues.map((league) => _MyLeagueCard(
              league: league,
              isDark: isDark,
              accent: accent,
              sub: sub,
              cardBg: cardBg,
              divColor: divColor,
            )),
      ],
      ),
    );
  }
}

class _MyLeagueCard extends ConsumerWidget {
  const _MyLeagueCard({
    required this.league,
    required this.isDark,
    required this.accent,
    required this.sub,
    required this.cardBg,
    required this.divColor,
  });
  final League league;
  final bool isDark;
  final Color accent, sub, cardBg, divColor;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isLive = league.status == 'in_progress';
    final isUpcoming = league.status == 'recruiting';

    final startStr = DateFormat('yyyy.MM.dd').format(league.startTime);
    final endStr = DateFormat('yyyy.MM.dd').format(league.endTime);

    final statusLabel = isLive ? '진행중' : isUpcoming ? '진행 예정' : '종료';
    final statusColor = isLive ? AppColors.live : isUpcoming ? accent : sub;

    return AppTappable(
      onTap: () => context.push('${AppRoutes.leagueManage}/${league.id}'),
      child: AppCard(
        margin: const EdgeInsets.only(bottom: 12),
        padding: EdgeInsets.zero,
        radius: 16,
        borderColor: isLive ? AppColors.live.withValues(alpha: 0.4) : (isDark ? AppColors.surface2 : AppColors.lightDivider),
        borderWidth: isLive ? 1.5 : 1,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 14, 14, 10),
              child: Row(
                children: [
                  // 상태 뱃지
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: statusColor.withValues(alpha: 0.12),
                      borderRadius: AppRadius.brXs,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (isLive) ...[
                          Container(
                            width: 6, height: 6,
                            decoration: const BoxDecoration(
                              color: AppColors.live,
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 4),
                        ],
                        Text(statusLabel,
                            style: AppTextStyles.label.copyWith(color: statusColor)),
                      ],
                    ),
                  ),
                  const SizedBox(width: 6),
                  _VisibilityBadge(isPublic: league.isPublic, sub: sub),
                  if (league.isTeamMode) ...[
                    const SizedBox(width: 6),
                    const LeagueModeBadge(isTeamMode: true),
                  ],
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      league.title,
                      style: AppTextStyles.body.copyWith(fontWeight: FontWeight.w700),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  // 관리 버튼
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: accent.withValues(alpha: 0.1),
                      borderRadius: AppRadius.brSm,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(LucideIcons.settings, size: AppIconSize.xs, color: accent),
                        const SizedBox(width: 4),
                        Text('관리', style: AppTextStyles.bodySm.copyWith(fontWeight: FontWeight.w700, color: accent)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 0, 14, 0),
              child: Row(
                children: [
                  Icon(LucideIcons.mapPin, size: AppIconSize.xs, color: sub),
                  const SizedBox(width: 3),
                  Flexible(
                    child: Text(
                      league.location,
                      style: AppTextStyles.bodySm.copyWith(color: sub),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Icon(LucideIcons.calendar, size: AppIconSize.xs, color: sub),
                  const SizedBox(width: 3),
                  Flexible(
                    child: Text(
                      '$startStr ~ $endStr',
                      style: AppTextStyles.bodySm.copyWith(color: sub),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  if (league.startTime.hour != 0 || league.startTime.minute != 0 ||
                      league.endTime.hour != 0 || league.endTime.minute != 0) ...[
                    const SizedBox(width: 10),
                    Icon(LucideIcons.clock, size: AppIconSize.xs, color: sub),
                    const SizedBox(width: 3),
                    Text(
                      '${DateFormat('HH:mm').format(league.startTime)} ~ ${DateFormat('HH:mm').format(league.endTime)}',
                      style: AppTextStyles.bodySm.copyWith(color: sub),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 10),
            const Divider(height: 1),
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 10, 14, 14),
              child: Row(
                children: [
                  _inlineChip(
                    LucideIcons.users,
                    '${league.participantsCount}/${league.maxParticipants}명',
                    isLive && league.participantsCount >= league.maxParticipants
                        ? AppColors.live
                        : accent,
                  ),
                  if (isUpcoming) ...[
                    const SizedBox(width: 8),
                    _inlineChip(LucideIcons.timer, '모집중', accent),
                  ],
                  const Spacer(),
                  Icon(LucideIcons.chevronRight, size: AppIconSize.sm, color: sub),
                ],
              ),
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

// ─────────────────────────────────────────────────────────────────
//  받은 초대 배너 (pending만, 최신순)
// ─────────────────────────────────────────────────────────────────
class _ReceivedInvitesBanner extends ConsumerWidget {
  const _ReceivedInvitesBanner();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final invitesAsync = ref.watch(receivedLeagueInvitesProvider);
    final invites = invitesAsync.valueOrNull ?? const <LeagueInvite>[];
    if (invites.isEmpty) return const SizedBox.shrink();

    final isDark = context.isDark;
    final accent = context.accentColor;
    final cardBg = isDark ? AppColors.surface1 : Colors.white;
    final border = isDark ? AppColors.surface2 : AppColors.lightDivider;
    final sub = isDark ? AppColors.textSecondary : AppColors.lightTextSub;

    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: AppRadius.brMd,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(LucideIcons.mail, size: AppIconSize.sm, color: accent),
              const SizedBox(width: 6),
              Text(
                '받은 초대 ${invites.length}건',
                style: AppTextStyles.bodySm.copyWith(fontWeight: FontWeight.w700, color: accent),
              ),
            ],
          ),
          const SizedBox(height: 10),
          for (final inv in invites)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: AppTappable(
                onTap: () =>
                context.push('/league/detail/${inv.leagueId}'),
                radius: AppRadius.brSm,
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              inv.leagueTitle ?? '리그',
                              style: AppTextStyles.body.copyWith(fontWeight: FontWeight.w700),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '${inv.inviterUsername ?? "호스트"}님이 초대했어요',
                              style: AppTextStyles.bodySm.copyWith(color: sub),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 6),
                        decoration: BoxDecoration(
                          color: accent.withValues(alpha: 0.12),
                          borderRadius: AppRadius.brSm,
                        ),
                        child: Row(
                          children: [
                            Text(
                              '보기',
                              style: AppTextStyles.bodySm.copyWith(fontWeight: FontWeight.w700, color: accent),
                            ),
                            const SizedBox(width: 2),
                            Icon(LucideIcons.chevronRight,
                                size: AppIconSize.sm, color: accent),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          Container(
            margin: const EdgeInsets.only(top: 6),
            height: 1,
            color: border.withValues(alpha: 0.5),
          ),
          const SizedBox(height: 6),
          Text(
            '리그 상세에서 수락하거나 거절할 수 있어요',
            style: AppTextStyles.bodySm.copyWith(color: sub),
          ),
        ],
      ),
    );
  }
}

/// 아이콘 + 글자 인라인 칩. 폐기된 `InfoChip` 을 대체한다.
///
/// 배경도 테두리도 없다 — 색은 아이콘과 글자 한 겹으로만 전달한다.
Widget _inlineChip(IconData icon, String label, Color color) {
  return Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Icon(icon, size: AppIconSize.sm, color: color),
      const SizedBox(width: AppSpacing.xs),
      Text(
        label,
        style: AppTextStyles.bodySm
            .copyWith(fontWeight: FontWeight.w600, color: color),
      ),
    ],
  );
}


/// 못 불러왔을 때의 두 줄. 서버 예외 문장을 그대로 보여 주지 않는다.
Widget _loadError(BuildContext context, Object error, String subject) {
  final t = loadErrorText(error, subject: subject);
  return EmptyState(
    message: t.title,
    subMessage: t.hint,
    subColor:
        context.isDark ? AppColors.textSecondary : AppColors.lightTextSub,
  );
}
