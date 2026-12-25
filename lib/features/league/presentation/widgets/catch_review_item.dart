import 'package:cached_network_image/cached_network_image.dart';
import '../../../../core/theme/app_radius.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons/lucide_icons.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/address_utils.dart';
import '../../../feed/data/post_model.dart';
import '../../../../core/theme/app_icon_size.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/widgets/app_tappable.dart';

class CatchReviewItem extends StatelessWidget {
  const CatchReviewItem({
    super.key,
    required this.post,
    required this.isDark,
    required this.onTap,
    required this.onHold,
    required this.onUnhold,
  });

  final Post post;
  final bool isDark;
  final VoidCallback onTap;
  final VoidCallback onHold;
  final VoidCallback onUnhold;

  bool get _isHeld => post.reviewStatus == 'held';

  @override
  Widget build(BuildContext context) {
    final sub = isDark ? AppColors.textSecondary : AppColors.lightTextSub;
    final surface = isDark ? AppColors.surface1 : AppColors.lightSurface;

    return Opacity(
      opacity: _isHeld ? 0.6 : 1.0,
      child: AppTappable(
        onTap: onTap,
        child: Container(
          margin: const EdgeInsets.only(bottom: 8),
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: surface,
            borderRadius: AppRadius.brMd,
          ),
          child: Row(
            children: [
              // 썸네일
              ClipRRect(
                borderRadius: AppRadius.brSm,
                child: SizedBox(
                  width: 60,
                  height: 60,
                  child: CachedNetworkImage(
                    imageUrl: post.imageUrl,
                    fit: BoxFit.cover,
                    errorWidget: (_, __, ___) => Container(
                      color: isDark ? AppColors.surface2 : AppColors.lightDivider,
                      child: const Icon(LucideIcons.imageOff,
                          color: Colors.grey, size: AppIconSize.md),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              // 조과 정보
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      post.username,
                      style: AppTextStyles.bodySm.copyWith(fontWeight: FontWeight.w700),
                    ),
                    // 오프라인에서 찍어 늦게 올라온 조과도 언제 찍었는지 보이게 한다.
                    if (post.capturedAt != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 2),
                        child: Text.rich(
                          TextSpan(children: [
                            TextSpan(
                                text: '촬영 ${DateFormat('MM.dd HH:mm').format(post.capturedAt!.toLocal())}'),
                            if (post.captureVerified != true)
                              TextSpan(
                                text: ' · 확인 안 됨',
                                style: AppTextStyles.bodySm
                                    .copyWith(color: AppColors.warning),
                              ),
                          ]),
                          style: AppTextStyles.bodySm.copyWith(color: sub),
                        ),
                      ),
                    // 찍은 곳 — 촬영 시각 바로 밑에 (2026-12-25).
                    if (catchPlaceText(post.location, post.lat, post.lng)
                        case final place?)
                      Padding(
                        padding: const EdgeInsets.only(top: 2),
                        child: Row(children: [
                          Icon(LucideIcons.mapPin,
                              size: AppIconSize.xs, color: sub),
                          const SizedBox(width: 4),
                          Expanded(
                            child: Text(place,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style:
                                    AppTextStyles.bodySm.copyWith(color: sub)),
                          ),
                        ]),
                      ),
                    const SizedBox(height: 2),
                    Row(
                      children: [
                        Text(
                          _measureText(),
                          style: AppTextStyles.bodySm.copyWith(color: sub),
                        ),
                        if (post.reviewStatus == 'approved') ...[
                          const SizedBox(width: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                              color: AppColors.success.withValues(alpha: 0.12),
                              borderRadius: AppRadius.brXs,
                            ),
                            child: Row(mainAxisSize: MainAxisSize.min, children: [
                              Icon(LucideIcons.badgeCheck, size: AppIconSize.xs, color: AppColors.success),
                              const SizedBox(width: 2),
                              Text('인증',
                                  style: AppTextStyles.label.copyWith(color: AppColors.success)),
                            ]),
                          ),
                        ],
                      ],
                    ),
                    if (_isHeld)
                      Padding(
                        padding: const EdgeInsets.only(top: 2),
                        child: Text(
                          '보류 중',
                          style: AppTextStyles.bodySm.copyWith(color: AppColors.danger, fontWeight: FontWeight.w600),
                        ),
                      ),
                    // 호스트가 수치를 고친 건은 목록에서 바로 구분되게 표시한다.
                    // (심사 목록은 처리 여부와 무관하게 전체 조과를 보여준다)
                    if (post.measureEditedAt != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 2),
                        child: Row(mainAxisSize: MainAxisSize.min, children: [
                          Icon(LucideIcons.pencil,
                              size: AppIconSize.xs,
                              color: isDark
                                  ? AppColors.textSecondary
                                  : AppColors.lightTextSub),
                          const SizedBox(width: 3),
                          Text(
                            '수치 수정됨',
                            style: AppTextStyles.bodySm.copyWith(fontWeight: FontWeight.w600, color: isDark
                                  ? AppColors.textSecondary
                                  : AppColors.lightTextSub),
                          ),
                        ]),
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              // 보류 / 해지 버튼
              AppTappable(
                onTap: _isHeld ? onUnhold : onHold,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                  decoration: BoxDecoration(
                    color: _isHeld
                        ? AppColors.danger.withValues(alpha: 0.15)
                        : (isDark ? AppColors.surface2 : AppColors.lightBg),
                    borderRadius: AppRadius.brSm,
                  ),
                  child: Text(
                    _isHeld ? '해지' : '보류',
                    style: AppTextStyles.bodySm.copyWith(fontWeight: FontWeight.w700, color: _isHeld ? AppColors.danger : sub),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _measureText() {
    final parts = <String>[];
    if (post.length != null) parts.add('${post.length!.toStringAsFixed(0)}cm');
    if (post.weight != null) parts.add('${post.weight!.toStringAsFixed(0)}g');
    // 길이도 무게도 없는 조과. 어종은 더 이상 보여주지 않으므로 빈 줄 대신 명시한다.
    if (parts.isEmpty) parts.add('측정값 없음');
    return parts.join(' · ');
  }
}
