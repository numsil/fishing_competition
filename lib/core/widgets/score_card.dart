import 'package:flutter/material.dart';
import '../theme/app_colors.dart';
import '../theme/app_icon_size.dart';
import '../theme/app_radius.dart';
import '../theme/app_spacing.dart';
import '../theme/app_text_styles.dart';
import '../widgets/app_card.dart';

({String name, Color color, int next, int prev}) scoreTier(int score) {
  if (score < 300)   return (name: '루키',         color: AppColors.tierRookie,      next: 300,   prev: 0);
  if (score < 800)   return (name: '앵글러',       color: AppColors.tierAngler,      next: 800,   prev: 300);
  if (score < 2000)  return (name: '프로',         color: AppColors.tierPro,         next: 2000,  prev: 800);
  if (score < 5000)  return (name: '다이아몬드',   color: AppColors.tierDiamond,     next: 5000,  prev: 2000);
  if (score < 10000) return (name: '마스터',       color: AppColors.tierMaster,      next: 10000, prev: 5000);
  if (score < 20000) return (name: '그랜드마스터', color: AppColors.tierGrandmaster, next: 20000, prev: 10000);
  return                    (name: '레전드',       color: AppColors.tierLegend,      next: 20000, prev: 20000);
}

class ScoreCard extends StatelessWidget {
  const ScoreCard({
    super.key,
    required this.label,
    required this.icon,
    required this.score,
    required this.isDark,
    required this.accent,
  });

  final String label;
  final IconData icon;
  final int score;
  final bool isDark;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    final tier = scoreTier(score);
    final isLegend = score >= 5000;
    final progressInTier = isLegend
        ? 1.0
        : (score - tier.prev) / (tier.next - tier.prev);

    final sub = isDark ? AppColors.textSecondary : AppColors.lightTextSub;

    return AppCard(
      padding: AppSpacing.card,
      child: Column(children: [
        Row(children: [
          Icon(icon, size: AppIconSize.sm, color: tier.color),
          const SizedBox(width: 6),
          // Expanded + ellipsis: 좁은 폭(320)에서 라벨이 뱃지·점수를 밀어내
          // 넘치지 않게 한다.
          Expanded(
            child: Text(label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTextStyles.bodySm.copyWith(
                    color: sub, fontWeight: FontWeight.w600)),
          ),
          _TierBadge(name: tier.name, color: tier.color),
          const SizedBox(width: 8),
          _TierScore(score: score, color: tier.color),
        ]),
        const SizedBox(height: 8),
        ClipRRect(
          borderRadius: AppRadius.brSm,
          child: LinearProgressIndicator(
            value: progressInTier.clamp(0.0, 1.0),
            backgroundColor: isDark ? AppColors.surface3 : AppColors.lightDivider,
            valueColor: AlwaysStoppedAnimation(tier.color),
            minHeight: 6,
          ),
        ),
        if (!isLegend) ...[
          const SizedBox(height: 4),
          Align(
            alignment: Alignment.centerRight,
            child: Text(
              '다음 티어까지 ${tier.next - score}pt',
              style: AppTextStyles.label.copyWith(
                  color: sub, letterSpacing: 0),
            ),
          ),
        ],
      ]),
    );
  }
}

class _TierBadge extends StatelessWidget {
  const _TierBadge({required this.name, required this.color});
  final String name;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.15),
        borderRadius: AppRadius.brSm,
      ),
      child: Text(name,
          style: AppTextStyles.label.copyWith(color: color, letterSpacing: 0)),
    );
  }
}

class _TierScore extends StatelessWidget {
  const _TierScore({required this.score, required this.color});
  final int score;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Text('${score}pt',
        style: AppTextStyles.h3.copyWith(
            fontWeight: FontWeight.w700, color: color));
  }
}
