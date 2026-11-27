import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons/lucide_icons.dart';
import '../../../../core/router/app_router.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/user_avatar.dart';
import '../../../../core/widgets/app_card.dart';
import '../../data/league_model.dart';
import '../../data/league_repository.dart';
import '../../data/league_team_model.dart';
import '../screens/league_participant_detail_screen.dart';
import '../../../../core/theme/app_icon_size.dart';

class LeagueRankingTab extends ConsumerWidget {
  const LeagueRankingTab({
    super.key,
    required this.league,
    required this.isDark,
    required this.accent,
    this.showRegisterHint = false,
    this.preStart = false,
  });

  final League league;
  final bool isDark;
  final Color accent;
  /// 참가자 화면에서만 "아래 버튼으로 첫 조과를 등록해보세요!" 힌트 표시
  final bool showRegisterHint;

  /// 아직 시작하지 않은(모집중) 리그인가. 조과가 존재할 수 없으므로
  /// 순위·기록을 숨기고 참가자 명단으로만 그린다.
  final bool preStart;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // 팀전 리그에서만 팀 배지를 붙인다. 일반 리그는 추가 조회가 없다.
    final teamByUserId = <String, LeagueTeam>{};
    if (league.isTeamMode) {
      final teams =
          ref.watch(leagueTeamsProvider(league.id)).valueOrNull ?? const [];
      for (final t in teams) {
        for (final uid in t.memberUserIds) {
          teamByUserId[uid] = t;
        }
      }
    }

    return ref.watch(leagueRankingProvider(league.id)).when(
      data: (entries) {
        if (entries.isEmpty) {
          return Center(
            child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
              Icon(LucideIcons.fish, size: 48,
                  color: isDark ? AppColors.textSecondary : AppColors.lightTextSub),
              const SizedBox(height: 12),
              Text(preStart ? '아직 참가자가 없습니다' : '아직 조과 기록이 없습니다',
                  style: TextStyle(fontSize: 14,
                      color: isDark ? AppColors.textSecondary : AppColors.lightTextSub)),
              if (showRegisterHint && league.status == 'in_progress') ...[
                const SizedBox(height: 8),
                Text('아래 버튼으로 첫 조과를 등록해보세요!',
                    style: TextStyle(fontSize: 13, color: accent,
                        fontWeight: FontWeight.w600)),
              ],
            ]),
          );
        }
        return RefreshIndicator(
          onRefresh: () async {
            ref.invalidate(leagueRankingProvider(league.id));
            // 이 탭이 `내 팀` 배너에서 팀 목록을 읽는다 (아래 teams).
            // 안 비우면 5분 캐시가 남아 새로고침이 거짓말을 한다.
            ref.invalidate(leagueTeamsProvider(league.id));
            ref.invalidate(leagueDetailProvider(league.id));
            ref.invalidate(isJoinedProvider(league.id));
            ref.invalidate(myParticipantStatusProvider(league.id));
          },
          child: ListView.builder(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 100),
            itemCount: entries.length,
            itemBuilder: (_, i) => LeagueRankCard(
              // 모집중에는 순위가 없다. 0 을 넘기면 카드가 메달·기록을 숨긴다.
              rank: preStart ? 0 : i + 1,
              entry: entries[i],
              leagueId: league.id,
              rule: league.rule,
              catchLimit: league.catchLimit,
              isDark: isDark,
              accent: accent,
              team: teamByUserId[entries[i].userId],
              showTeamBadge: league.isTeamMode,
              preStart: preStart,
            ),
          ),
        );
      },
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => Center(child: Text('순위를 불러오지 못했습니다: $e')),
    );
  }
}

class LeagueRankCard extends StatelessWidget {
  const LeagueRankCard({
    super.key,
    required this.rank,
    required this.entry,
    required this.leagueId,
    required this.rule,
    required this.catchLimit,
    required this.isDark,
    required this.accent,
    this.team,
    this.showTeamBadge = false,
    this.preStart = false,
  });

  final int rank;
  final LeagueRankEntry entry;
  final String leagueId;
  final String rule;
  final int catchLimit;
  final bool isDark;
  final Color accent;

  /// 팀전 리그에서 이 참가자의 팀. null 이면 미배정.
  final LeagueTeam? team;
  final bool showTeamBadge;

  /// 모집중 명단 모드. 순위 배지·기록·1위 강조를 모두 끄고,
  /// 탭하면 순위 상세가 아니라 프로필로 보낸다 (볼 조과가 없다).
  final bool preStart;

  Color get _rankColor {
    if (rank == 1) return AppColors.gold;
    if (rank == 2) return AppColors.silver;
    if (rank == 3) return AppColors.bronze;
    return isDark ? AppColors.textSecondary : AppColors.lightTextSub;
  }

  String get _mainValue {
    if (rule == '마릿수') return '${entry.totalCount}마리';
    if (rule == '무게') {
      return entry.totalLength > 0
          ? '${entry.totalLength.toStringAsFixed(0)}g'
          : '-';
    }
    if (catchLimit == 1) {
      return entry.bestLength != null
          ? '${entry.bestLength!.toStringAsFixed(1)}cm'
          : '-';
    }
    return entry.totalLength > 0
        ? '${entry.totalLength.toStringAsFixed(1)}cm'
        : '-';
  }

  String get _mainLabel {
    if (rule == '마릿수') return '마릿수';
    if (rule == '무게') return catchLimit == 1 ? '최대무게' : '무게합산';
    if (catchLimit == 1) return '최대어';
    if (catchLimit == 0) return '전체합산';
    return '합산(${catchLimit}마리)';
  }

  @override
  Widget build(BuildContext context) {
    final sub = isDark ? AppColors.textSecondary : AppColors.lightTextSub;

    return GestureDetector(
      onTap: () => preStart
          ? context.push('${AppRoutes.userProfile}/${entry.userId}')
          : context.push(
              '/league/participant/$leagueId/${entry.userId}',
              extra: LeagueParticipantArgs(
                  entry: entry, rule: rule, catchLimit: catchLimit, rank: rank),
            ),
      child: AppCard(
        variant: (rank == 1 && !preStart)
            ? AppCardVariant.tinted
            : AppCardVariant.surface,
        tintColor: AppColors.gold,
        tintAlpha: 0.06,
        borderColor: (rank == 1 && !preStart)
            ? AppColors.gold.withValues(alpha: 0.3)
            : (isDark ? AppColors.surface3 : AppColors.lightDivider),
        radius: 14,
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.all(14),
        child: Row(children: [
          GestureDetector(
            onTap: () => context.push('${AppRoutes.userProfile}/${entry.userId}'),
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                UserAvatar(
                  username: entry.username,
                  avatarUrl: entry.avatarUrl,
                  radius: 21,
                  isDark: isDark,
                ),
                if (!preStart && rank >= 1 && rank <= 3)
                  Positioned(
                    bottom: -3, right: -3,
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
                          style: const TextStyle(
                            fontSize: 9,
                            fontWeight: FontWeight.w900,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Text(entry.username,
                    style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
                if (entry.isLunker) ...[
                  const SizedBox(width: 6),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                    decoration: BoxDecoration(
                        color: AppColors.gold, borderRadius: BorderRadius.circular(4)),
                    child: const Text('런커', style: TextStyle(
                        fontSize: 9, fontWeight: FontWeight.w800, color: Colors.black)),
                  ),
                ],
              ]),
              const SizedBox(height: 4),
              Wrap(spacing: 8, runSpacing: 4, children: [
                // 색만으로 구분되지 않도록 팀명을 항상 함께 표시한다.
                if (showTeamBadge)
                  Row(mainAxisSize: MainAxisSize.min, children: [
                    Container(
                      width: 7,
                      height: 7,
                      decoration: BoxDecoration(
                        color: team != null
                            ? AppColors.teamColor(team!.color)
                            : sub,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 4),
                    Text(team?.name ?? '팀 미배정',
                        style: TextStyle(fontSize: 11, color: sub)),
                  ]),
                if (!preStart)
                  LeagueSubStat(
                      icon: LucideIcons.fish,
                      value: '${entry.totalCount}마리',
                      sub: sub),
                if (catchLimit > 1 && entry.bestLength != null)
                  LeagueSubStat(
                    icon: rule == '무게' ? LucideIcons.scale : LucideIcons.ruler,
                    value: rule == '무게'
                        ? '최대 ${entry.bestLength!.toStringAsFixed(0)}g'
                        : '최대 ${entry.bestLength!.toStringAsFixed(1)}cm',
                    sub: sub,
                  ),
              ]),
            ]),
          ),
          if (!preStart) ...[
            const SizedBox(width: 8),
            Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
              Text(
                _mainValue,
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w900,
                  color: rank == 1 ? AppColors.gold : accent,
                ),
              ),
              Text(_mainLabel, style: TextStyle(fontSize: 10, color: sub)),
            ]),
          ] else
            Icon(LucideIcons.chevronRight, size: AppIconSize.sm, color: sub),
        ]),
      ),
    );
  }
}

class LeagueSubStat extends StatelessWidget {
  const LeagueSubStat({super.key, required this.icon, required this.value, required this.sub});
  final IconData icon;
  final String value;
  final Color sub;

  @override
  Widget build(BuildContext context) {
    return Row(mainAxisSize: MainAxisSize.min, children: [
      Icon(icon, size: 11, color: sub),
      const SizedBox(width: 3),
      Text(value, style: TextStyle(fontSize: 11, color: sub)),
    ]);
  }
}
