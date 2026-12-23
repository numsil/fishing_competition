import 'dart:ui';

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

/// 화면 위쪽에서 내려오는 알림 한 장.
///
/// iOS 알림을 기준으로 삼았다: 흐린 유리 바탕, 큰 둥근 모서리, 왼쪽에
/// 동그란 사진, 그 옆에 **굵은 한 줄 + 연한 한 줄**. 화살표나 종 같은
/// 장식은 넣지 않는다 — 탭하면 간다는 건 배너 자체로 알 수 있고, 좁은
/// 가로폭은 글에 쓰는 편이 낫다.
///
/// 종류 아이콘은 사진 **오른쪽 아래 작은 배지**로 붙인다. 한 줄에 나란히
/// 두면 사진과 경쟁해서 어수선하다.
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

  /// 사진 위에 붙일 작은 종류 배지.
  IconData get _icon => switch (payload.type) {
        'dm' => LucideIcons.messageCircle,
        'comment' => LucideIcons.messageSquare,
        'follow' => LucideIcons.userPlus,
        'league_invite' ||
        'league_start' ||
        'league_approved' ||
        'league_catch_edit' ||
        'league_result' =>
          LucideIcons.trophy,
        _ => LucideIcons.bell,
      };

  /// 보낸 사람을 모를 때 쓸 제목. 비워 두면 굵은 줄이 사라져 균형이 깨진다.
  String get _fallbackTitle => switch (payload.type) {
        'dm' => '새 쪽지',
        'comment' => '새 댓글',
        'follow' => '새 팔로워',
        'league_invite' => '리그 초대',
        'league_start' => '리그 시작',
        'league_approved' => '참가 승인',
        'league_catch_edit' => '기록 수정',
        'league_result' => '결과 공개',
        _ => '알림',
      };

  @override
  Widget build(BuildContext context) {
    final isDark = context.isDark;
    final hasActor = payload.actorName.isNotEmpty;
    final title = hasActor ? payload.actorName : _fallbackTitle;

    // 흐린 유리. 바탕이 비쳐야 '화면 위에 얹힌 것' 으로 읽힌다.
    final face = (isDark ? AppColors.surface2 : AppColors.lightSurface)
        .withValues(alpha: isDark ? 0.82 : 0.86);
    final edge = (isDark ? AppColors.textPrimary : AppColors.lightText)
        .withValues(alpha: isDark ? 0.10 : 0.06);
    final sub = isDark ? AppColors.textSecondary : AppColors.lightTextSub;

    return Dismissible(
      key: ValueKey(payload.id),
      direction: DismissDirection.up,
      onDismissed: (_) => onDismiss(),
      child: AppTappable(
        onTap: onTap,
        radius: AppRadius.brXl,
        child: DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: AppRadius.brXl,
            boxShadow: [
              // 넓고 연하게. iOS 알림은 테두리가 아니라 그림자로 떠 있다.
              BoxShadow(
                color: AppColors.bg.withValues(alpha: isDark ? 0.50 : 0.16),
                blurRadius: 28,
                offset: const Offset(0, 10),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: AppRadius.brXl,
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 24, sigmaY: 24),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: face,
                  borderRadius: AppRadius.brXl,
                  border: Border.all(color: edge, width: 0.5),
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.lg,
                    vertical: AppSpacing.lg,
                  ),
                  child: Row(
                    children: [
                      _Avatar(
                        payload: payload,
                        icon: _icon,
                        isDark: isDark,
                        accent: context.accentColor,
                      ),
                      const SizedBox(width: AppSpacing.lg),
                      Expanded(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              title,
                              style: AppTextStyles.bodySm.copyWith(
                                fontWeight: FontWeight.w700,
                                height: 1.25,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            const SizedBox(height: AppSpacing.xxs),
                            Text(
                              payload.body,
                              style: AppTextStyles.bodySm
                                  .copyWith(color: sub, height: 1.3),
                              // 두 줄까지. 한 줄로 자르면 긴 쪽지가 거의
                              // 아무 말도 못 전한다.
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// 사진 + 오른쪽 아래 종류 배지.
class _Avatar extends StatelessWidget {
  const _Avatar({
    required this.payload,
    required this.icon,
    required this.isDark,
    required this.accent,
  });

  final BannerPayload payload;
  final IconData icon;
  final bool isDark;
  final Color accent;

  static const double _size = 40;
  static const double _badge = 18;

  @override
  Widget build(BuildContext context) {
    final ring = isDark ? AppColors.surface2 : AppColors.lightSurface;

    return SizedBox(
      width: _size,
      height: _size,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned.fill(
            child: payload.actorName.isNotEmpty
                ? UserAvatar(
                    username: payload.actorName,
                    avatarUrl: payload.actorAvatarUrl,
                    radius: _size / 2,
                    isDark: isDark,
                  )
                : DecoratedBox(
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: accent.withValues(alpha: 0.14),
                    ),
                    child: Icon(icon,
                        size: AppIconSize.sm, color: accent),
                  ),
          ),
          // 보낸 사람 사진이 있을 때만 배지를 단다. 사진이 없으면 가운데
          // 아이콘이 이미 종류를 말하고 있어서 겹쳐 보인다.
          if (payload.actorName.isNotEmpty)
            Positioned(
              right: -2,
              bottom: -2,
              child: Container(
                width: _badge,
                height: _badge,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: accent,
                  border: Border.all(color: ring, width: 2),
                ),
                child: Icon(icon, size: 9, color: AppColors.onAccent),
              ),
            ),
        ],
      ),
    );
  }
}
