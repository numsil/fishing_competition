import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_icon_size.dart';
import '../../../../core/theme/app_radius.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../data/league_model.dart';

/// 목록에서 팀전 리그를 가려내는 배지.
///
/// 목록만 보고는 팀으로 겨루는 리그인지 알 수 없었다. 들어가서 팀 탭이
/// 있는지 봐야 했는데, 참가 여부를 정하는 데 가장 먼저 필요한 정보다.
///
/// **개인전에는 아무것도 붙이지 않는다.** 리그 대부분이 개인전이라 양쪽에
/// 다 붙이면 모든 줄에 배지가 하나 더 생겨 상태·공개 배지와 뒤엉키고,
/// 정작 눈에 띄어야 할 '이건 팀전이다' 가 묻힌다.
///
/// 색은 [AppColors.info] 다. 옆의 모집중(초록)·LIVE(빨강)·비공개(회색)와
/// 겹치지 않아야 한 줄 안에서 서로 구분된다.
class LeagueModeBadge extends StatelessWidget {
  const LeagueModeBadge({super.key, required this.isTeamMode});

  final bool isTeamMode;

  @override
  Widget build(BuildContext context) {
    if (!isTeamMode) return const SizedBox.shrink();

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
      decoration: BoxDecoration(
        color: AppColors.info.withValues(alpha: 0.14),
        borderRadius: AppRadius.brXs,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(LucideIcons.users,
              size: AppIconSize.xs, color: AppColors.info),
          const SizedBox(width: 3),
          Text('팀전',
              style: AppTextStyles.label.copyWith(color: AppColors.info)),
        ],
      ),
    );
  }
}

/// 리그 카드에 [LeagueBlindBadge] 를 붙이는가 — 모집중·진행중인 블라인드 리그만.
///
/// 끝났거나 취소된 리그는 결과가 이미 공개돼(또는 열리지 않아) 가릴 게 없다.
bool showsBlindBadge(League league) =>
    league.isBlind &&
    (league.status == 'recruiting' || league.status == 'in_progress');

/// 목록에서 블라인드 리그를 알리는 배지 (2026-12-22 시험 뒤 결정).
///
/// 대회 중에는 순위·남의 조과가 안 보이는 리그라는 걸 들어가기 전에 알아야
/// 참가를 정할 수 있다. 색은 [AppColors.blind](보라) — 옆의 모집중(초록)·
/// LIVE(빨강)·비공개(회색)·팀전(파랑)과 겹치지 않는다.
class LeagueBlindBadge extends StatelessWidget {
  const LeagueBlindBadge({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
      decoration: BoxDecoration(
        color: AppColors.blind.withValues(alpha: 0.14),
        borderRadius: AppRadius.brXs,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(LucideIcons.eyeOff,
              size: AppIconSize.xs, color: AppColors.blind),
          const SizedBox(width: 3),
          Text('블라인드',
              style: AppTextStyles.label.copyWith(color: AppColors.blind)),
        ],
      ),
    );
  }
}
