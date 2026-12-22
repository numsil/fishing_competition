import 'package:app_badge_plus/app_badge_plus.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_slidable/flutter_slidable.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../../../core/deep_link/deep_link_service.dart';
import '../../../../core/extensions/theme_extensions.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/user_avatar.dart';
import '../../data/notification_repository.dart';
import '../../../../core/widgets/app_app_bar.dart';
import '../../../../core/theme/app_icon_size.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/widgets/app_tappable.dart';

/// 알림함 한 줄의 굵은 글. 종류마다 한 문장이다.
@visibleForTesting
String notificationLabel(String type, String actor) {
  switch (type) {
    case 'dm':
      return '$actor님의 메시지';
    // 문의는 운영자에게만 온다. 전에는 이 타입을 몰라서 '알림' 으로만
    // 떴고, 쓸모없는 알림처럼 보여 그냥 지워졌다.
    case 'inquiry':
      return '$actor님의 문의';
    case 'comment':
      return '$actor님이 댓글을 남겼습니다';
    case 'follow':
      return '$actor님이 팔로우했습니다';
    case 'league_catch_edit':
      return '$actor님이 조과 기록을 수정했습니다';
    case 'league_invite':
      return '$actor님이 리그에 초대했습니다';
    case 'league_start':
      return '$actor님이 리그를 시작했습니다';
    case 'league_approved':
      return '$actor님이 참가를 승인했습니다';
    // 블라인드 리그가 끝나 가려 둔 순위가 열렸다. 보낸 사람은 개설자지만
    // 개설자가 한 일이 아니라 대회가 끝난 일이라 이름을 앞세우지 않는다.
    case 'league_result':
      return '리그 결과가 공개됐어요';
    default:
      return '알림';
  }
}

class NotificationScreen extends ConsumerStatefulWidget {
  const NotificationScreen({super.key});

  @override
  ConsumerState<NotificationScreen> createState() => _NotificationScreenState();
}

class _NotificationScreenState extends ConsumerState<NotificationScreen> {
  @override
  void initState() {
    super.initState();
    // 진입 시 전체 읽음 처리 + 앱 아이콘 배지 초기화
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      await ref.read(notificationRepositoryProvider).markAllRead();
      try {
        await AppBadgePlus.updateBadge(0);
      } catch (_) {/* 배지 미지원 기기 무시 */}
    });
  }

  @override
  Widget build(BuildContext context) {
    final bg = context.isDark ? AppColors.bg : Colors.white;
    final sub = context.isDark ? AppColors.textSecondary : AppColors.lightTextSub;

    return Scaffold(
      backgroundColor: bg,
      appBar: const AppAppBar(title: '알림'),
      body: ref.watch(notificationListProvider).when(
            skipLoadingOnReload: true,
            data: (items) {
              if (items.isEmpty) {
                return Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(LucideIcons.bell,
                          size: 56,
                          color: context.isDark
                              ? AppColors.surface3
                              : AppColors.lightDivider),
                      const SizedBox(height: 16),
                      Text('아직 알림이 없습니다',
                          style: AppTextStyles.h3.copyWith(color: context.isDark ? Colors.white : Colors.black)),
                    ],
                  ),
                );
              }
              return RefreshIndicator(
                onRefresh: () async => ref.invalidate(notificationListProvider),
                child: ListView.builder(
                  itemCount: items.length,
                  itemBuilder: (context, i) {
                    final n = items[i];
                    return Slidable(
                      key: ValueKey(n.id),
                      endActionPane: ActionPane(
                        motion: const DrawerMotion(),
                        extentRatio: 0.22,
                        children: [
                          CustomSlidableAction(
                            onPressed: (_) => ref
                                .read(notificationRepositoryProvider)
                                .deleteNotification(n.id),
                            backgroundColor: AppColors.dangerSolid,
                            foregroundColor: AppColors.onDanger,
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(LucideIcons.trash2, size: AppIconSize.lg),
                                SizedBox(height: 4),
                                Text('삭제',
                                    style: AppTextStyles.bodySm.copyWith(fontWeight: FontWeight.w600)),
                              ],
                            ),
                          ),
                        ],
                      ),
                      child: AppTappable(
                        onTap: () {
                        final route = routeFromNotification(n.type, n.targetId,
                            actorId: n.actorId);
                        if (route != null) context.push(route);
                      },
                        child: Padding(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 16, vertical: 12),
                        child: Row(
                          children: [
                            UserAvatar(
                              username: n.actorUsername,
                              avatarUrl: n.actorAvatarUrl,
                              radius: 24,
                              isDark: context.isDark,
                            ),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(notificationLabel(n.type, n.actorUsername),
                                      style: AppTextStyles.body.copyWith(fontWeight: FontWeight.w700)),
                                  const SizedBox(height: 3),
                                  Text(n.body,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: AppTextStyles.bodySm.copyWith(color: sub)),
                                ],
                              ),
                            ),
                            const SizedBox(width: 8),
                            Text(_formatTime(n.createdAt),
                                style: AppTextStyles.bodySm.copyWith(color: sub)),
                          ],
                        ),
                      ),
                      ),
                    );
                  },
                ),
              );
            },
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (e, _) =>
                Center(child: Text('알림을 불러오지 못했습니다', style: TextStyle(color: sub))),
          ),
    );
  }

  String _formatTime(DateTime dt) {
    final diff = DateTime.now().difference(dt);
    if (diff.inMinutes < 1) return '방금';
    if (diff.inHours < 1) return '${diff.inMinutes}분 전';
    if (diff.inDays < 1) return '${diff.inHours}시간 전';
    if (diff.inDays < 7) return '${diff.inDays}일 전';
    return '${dt.month}/${dt.day}';
  }
}
