import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../extensions/theme_extensions.dart';
import '../theme/app_colors.dart';
import '../theme/app_icon_size.dart';
import '../theme/app_radius.dart';
import '../theme/app_spacing.dart';
import '../theme/app_text_styles.dart';
import '../widgets/app_tappable.dart';
import '../widgets/user_avatar.dart';

/// 배너 한 장이 보여줄 내용.
///
/// `notifications` 테이블의 한 행에서 뽑는다. 실시간 payload 에는 조인이
/// 따라오지 않으므로 [actorName] 과 [actorAvatarUrl] 은 비어 있을 수 있다.
class BannerPayload {
  const BannerPayload({
    required this.id,
    required this.type,
    required this.body,
    this.actorName = '',
    this.actorAvatarUrl,
    this.targetId,
    this.actorId,
  });

  final String id;
  final String type;
  final String body;
  final String actorName;
  final String? actorAvatarUrl;
  final String? targetId;
  final String? actorId;

  /// 보낸 사람을 채운 사본. 실시간 행에는 조인이 없어서 배너를 먼저 띄우고
  /// 이름·사진은 조회가 돌아오는 대로 채운다.
  BannerPayload copyWithActor({
    required String actorName,
    String? actorAvatarUrl,
  }) =>
      BannerPayload(
        id: id,
        type: type,
        body: body,
        actorName: actorName,
        actorAvatarUrl: actorAvatarUrl,
        targetId: targetId,
        actorId: actorId,
      );
}

/// 화면 위쪽에서 내려오는 알림 한 줄.
///
/// 뜨고 사라지는 타이밍은 호스트가 정한다. 이 위젯은 **한 장을 그리는
/// 일만** 한다 — 그래야 위젯 테스트로 내용과 치수를 고정할 수 있다.
class NotificationBanner extends StatelessWidget {
  const NotificationBanner({
    super.key,
    required this.payload,
    required this.onTap,
    required this.onDismiss,
  });

  final BannerPayload payload;
  final VoidCallback onTap;
  final VoidCallback onDismiss;

  /// 종류를 한눈에 알리는 아이콘. 모르는 종류는 종으로 떨어뜨린다.
  IconData get _icon => switch (payload.type) {
        'dm' => LucideIcons.messageCircle,
        'comment' => LucideIcons.messageSquare,
        'follow' => LucideIcons.userPlus,
        'league_invite' ||
        'league_start' ||
        'league_approved' ||
        'league_catch_edit' =>
          LucideIcons.trophy,
        _ => LucideIcons.bell,
      };

  @override
  Widget build(BuildContext context) {
    final isDark = context.isDark;
    final face = isDark ? AppColors.surface2 : AppColors.lightSurface;
    final sub = isDark ? AppColors.textSecondary : AppColors.lightTextSub;
    final hasActor = payload.actorName.isNotEmpty;

    return Dismissible(
      key: ValueKey(payload.id),
      direction: DismissDirection.up,
      onDismissed: (_) => onDismiss(),
      child: AppTappable(
        onTap: onTap,
        radius: AppRadius.brLg,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: face,
            borderRadius: AppRadius.brLg,
            boxShadow: [
              // 아래 화면에서 떠 있어야 '지금 온 것' 으로 읽힌다.
              BoxShadow(
                color: AppColors.bg.withValues(alpha: isDark ? 0.55 : 0.18),
                blurRadius: 20,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.xl,
              vertical: AppSpacing.lg,
            ),
            child: Row(
              children: [
                Icon(_icon, size: AppIconSize.sm, color: context.accentColor),
                const SizedBox(width: AppSpacing.lg),
                if (hasActor) ...[
                  UserAvatar(
                    username: payload.actorName,
                    avatarUrl: payload.actorAvatarUrl,
                    radius: 16,
                    isDark: isDark,
                  ),
                  const SizedBox(width: AppSpacing.lg),
                ],
                Expanded(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // 이름이 없으면 줄 자체를 그리지 않는다. 빈칸이 뜨면
                      // 보낸 사람이 지워진 것처럼 보인다.
                      if (hasActor)
                        Text(
                          payload.actorName,
                          style: AppTextStyles.bodySm
                              .copyWith(fontWeight: FontWeight.w700),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      Text(
                        payload.body,
                        style: AppTextStyles.bodySm.copyWith(color: sub),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: AppSpacing.md),
                Icon(LucideIcons.chevronRight, size: AppIconSize.sm, color: sub),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
