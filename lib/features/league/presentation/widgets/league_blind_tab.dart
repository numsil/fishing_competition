import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../../../core/extensions/theme_extensions.dart';
import '../../../../core/router/app_router.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_icon_size.dart';
import '../../../../core/theme/app_radius.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/utils/load_error_text.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/empty_state.dart';
import '../../../../core/widgets/status_dot.dart';
import '../../../auth/data/auth_repository.dart';
import '../../../feed/data/post_model.dart';
import '../../data/catch_sort.dart';
import '../../data/league_end_time.dart';
import '../../data/league_model.dart';
import '../../data/league_repository.dart';
import '../../data/league_team_model.dart';
import 'league_my_team_banner.dart';

/// 블라인드 리그가 진행중인 동안 리그 화면에서 순위 탭 대신 보이는 탭
/// (2026-12-22). 개설자·관리자에게도 이 탭이다 — 개설자는 '대회 관리' 에서
/// 순위를 본다.
///
/// 순위와 남의 조과는 서버가 비워 보낸다. 여기서는 그 사실과 언제 공개되는지를
/// 알리고, 내가 올린 조과만 보여준다(내 것은 서버도 보여준다). 팀을 직접 고르는
/// 팀전이면 순위 탭에 있던 '내 팀' 띠를 여기로 옮긴다 — 순위 탭이 없으니 팀을
/// 고를 곳이 사라지기 때문이다.
class LeagueBlindTab extends ConsumerWidget {
  const LeagueBlindTab({super.key, required this.league});

  final League league;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final now = DateTime.now();
    final myId = ref.watch(currentUserProvider)?.id;
    final myStatus =
        ref.watch(myParticipantStatusProvider(league.id)).valueOrNull;
    final isApproved = myStatus == 'approved';
    final isPending = myStatus == 'pending';

    final showBanner = shouldShowMyTeamBanner(
      isSelfPick: league.isSelfPick,
      isApprovedParticipant: isApproved,
      isPendingParticipant: isPending,
      isEnded: league.teamLocked(now),
    );
    Widget? banner;
    if (showBanner) {
      // 팀 목록은 띠를 그릴 때만 받는다 — 개인전·개설자 배정 팀전에는
      // 쓸 데가 없는 조회다.
      final teams = ref.watch(leagueTeamsProvider(league.id)).valueOrNull;
      if (teams != null) {
        LeagueTeam? myTeam;
        for (final t in teams) {
          if (myId != null && t.memberUserIds.contains(myId)) {
            myTeam = t;
            break;
          }
        }
        banner = LeagueMyTeamBanner(
          leagueId: league.id,
          myTeam: myTeam,
          hasAnyTeam: teams.isNotEmpty,
          canPick: isApproved,
        );
      }
    }

    final showMine = myId != null && (isApproved || isPending);

    return RefreshIndicator(
      onRefresh: () async {
        if (myId != null) {
          ref.invalidate(leagueUserPostsProvider(league.id, myId));
        }
        ref.invalidate(leagueTeamsProvider(league.id));
      },
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 100),
        children: [
          if (banner != null) banner,
          _BlindNotice(body: blindNoticeBody(league.autoEndAt, now)),
          if (showMine) ...[
            AppSpacing.gapH24,
            Text('내 조과',
                style:
                    AppTextStyles.body.copyWith(fontWeight: FontWeight.w700)),
            AppSpacing.gapH12,
            _MyCatches(leagueId: league.id, userId: myId, rule: league.rule),
          ],
        ],
      ),
    );
  }
}

/// 자물쇠와 '블라인드 리그예요' 안내.
class _BlindNotice extends StatelessWidget {
  const _BlindNotice({required this.body});

  final String body;

  @override
  Widget build(BuildContext context) {
    final accent = context.accentColor;
    final sub = context.isDark ? AppColors.textSecondary : AppColors.lightTextSub;
    return AppCard(
      variant: AppCardVariant.accentEdge,
      edgeColor: accent,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(LucideIcons.lock, size: AppIconSize.md, color: accent),
          AppSpacing.gapW12,
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('블라인드 리그예요',
                    style: AppTextStyles.body
                        .copyWith(fontWeight: FontWeight.w700)),
                AppSpacing.gapH4,
                Text(body,
                    style: AppTextStyles.bodySm
                        .copyWith(color: sub, height: 1.5)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// 내가 이 리그에 올린 조과. 서버가 준 순서(최신 먼저) 그대로.
class _MyCatches extends ConsumerWidget {
  const _MyCatches({
    required this.leagueId,
    required this.userId,
    required this.rule,
  });

  final String leagueId;
  final String userId;
  final String rule;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sub = context.isDark ? AppColors.textSecondary : AppColors.lightTextSub;
    return ref.watch(leagueUserPostsProvider(leagueId, userId)).when(
          data: (posts) {
            if (posts.isEmpty) {
              return Padding(
                padding: const EdgeInsets.symmetric(vertical: AppSpacing.huge),
                child: EmptyState(message: '아직 올린 조과가 없어요', subColor: sub),
              );
            }
            return Column(
              children: [
                for (final p in posts) _MyCatchRow(post: p, rule: rule),
              ],
            );
          },
          loading: () => const Padding(
            padding: EdgeInsets.symmetric(vertical: AppSpacing.huge),
            child: Center(child: CircularProgressIndicator()),
          ),
          error: (e, _) {
            final t = loadErrorText(e, subject: '조과');
            return Padding(
              padding: const EdgeInsets.symmetric(vertical: AppSpacing.xxxl),
              child: EmptyState(
                  message: t.title, subMessage: t.hint, subColor: sub),
            );
          },
        );
  }
}

/// 조과 한 줄: 작은 사진 · 크기 · 어종과 시각 · 심사 상태(보류·거부만).
class _MyCatchRow extends StatelessWidget {
  const _MyCatchRow({required this.post, required this.rule});

  final Post post;
  final String rule;

  @override
  Widget build(BuildContext context) {
    final isDark = context.isDark;
    final sub = isDark ? AppColors.textSecondary : AppColors.lightTextSub;
    final placeholder = Container(
      color: isDark ? AppColors.surface2 : AppColors.lightDivider,
      child: Icon(LucideIcons.image, size: AppIconSize.sm, color: sub),
    );
    final at = (post.capturedAt ?? post.createdAt).toLocal();
    final review = switch (post.reviewStatus) {
      'held' => const StatusDot(label: '보류', status: StatusKind.warning),
      'rejected' => const StatusDot(label: '거부', status: StatusKind.danger),
      _ => null,
    };

    return AppCard(
      margin: const EdgeInsets.only(bottom: AppSpacing.md),
      padding: AppSpacing.allMd,
      onTap: () => context.push(AppRoutes.postDetail, extra: post),
      child: Row(
        children: [
          ClipRRect(
            borderRadius: AppRadius.brSm,
            child: SizedBox(
              width: 56,
              height: 56,
              child: post.imageUrl.isEmpty
                  ? placeholder
                  : CachedNetworkImage(
                      imageUrl: post.imageUrl,
                      fit: BoxFit.cover,
                      errorWidget: (_, __, ___) => placeholder,
                    ),
            ),
          ),
          AppSpacing.gapW12,
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(_measureText(post, rule),
                    style: AppTextStyles.body
                        .copyWith(fontWeight: FontWeight.w700)),
                AppSpacing.gapH4,
                Text('${post.fishType} · ${DateFormat('M/d HH:mm').format(at)}',
                    style: AppTextStyles.bodySm.copyWith(color: sub)),
              ],
            ),
          ),
          if (review != null) ...[AppSpacing.gapW8, review],
        ],
      ),
    );
  }
}

/// 조과 크기 한 마디. 무게 리그는 무게(g), 그 밖은 길이(cm) — 순위를 매기는
/// 단위로 적는다. 그 단위가 안 적힌 조과는 '-' 다 (다른 단위로 대신하면 무엇으로
/// 겨루는지 헷갈린다). 소수점은 있을 때만 붙인다: 45 → '45cm', 45.5 → '45.5cm'.
String _measureText(Post post, String rule) {
  final weightRule = sizeKeyRule(rule) == CatchSizeKey.weight;
  final v = weightRule ? post.weight : post.length;
  if (v == null) return '-';
  final n = v == v.roundToDouble() ? v.toInt().toString() : v.toString();
  return weightRule ? '${n}g' : '${n}cm';
}
