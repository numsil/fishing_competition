import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../../../core/extensions/theme_extensions.dart';
import '../../../../core/router/app_router.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_radius.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/utils/load_error_text.dart';
import '../../../../core/widgets/app_app_bar.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_tappable.dart';
import '../../../../core/widgets/empty_state.dart';
import '../../../../core/widgets/user_avatar.dart';
import '../../data/inquiry_repository.dart';

/// 운영자용 문의함. 사용자가 「관리자에게 문의」로 보낸 대화들.
///
/// 평소 쪽지함(`/dm`)과 분리해 둔다. 문의는 시드 관리자 계정으로 모이고
/// 운영자는 그 대화의 참가자가 아니라서, 쪽지함에는 애초에 보이지 않는다.
class InquiryListScreen extends ConsumerWidget {
  const InquiryListScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bg = context.isDark ? AppColors.bg : AppColors.lightBg;
    final sub = context.isDark ? AppColors.textSecondary : AppColors.lightTextSub;

    return Scaffold(
      backgroundColor: bg,
      appBar: const AppAppBar(title: '문의함'),
      body: ref.watch(inquiryThreadsProvider).when(
            skipLoadingOnReload: true,
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (e, _) => _error(context, ref, e, sub),
            data: (threads) {
              if (threads.isEmpty) {
                return EmptyState(
                  icon: LucideIcons.inbox,
                  message: '들어온 문의가 없습니다',
                  subMessage: '사용자가 「관리자에게 문의」로 보내면 여기 쌓입니다.',
                  subColor: sub,
                );
              }
              return RefreshIndicator(
                onRefresh: () async => ref.invalidate(inquiryThreadsProvider),
                child: ListView.separated(
                  itemCount: threads.length,
                  // 색·두께는 테마가 정한다.
                  separatorBuilder: (_, __) => const Divider(),
                  itemBuilder: (context, i) => _tile(context, threads[i], sub),
                ),
              );
            },
          ),
    );
  }

  Widget _tile(BuildContext context, InquiryThread t, Color sub) {
    return AppTappable(
      onTap: () => context.push(AppRoutes.inquiryChat, extra: t),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Row(
          children: [
            UserAvatar(
              username: t.username,
              avatarUrl: t.avatarUrl,
              radius: 24,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    t.username,
                    style: AppTextStyles.body.copyWith(
                      fontWeight:
                          t.hasUnread ? FontWeight.w700 : FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    t.lastMessage ?? '',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyles.bodySm.copyWith(color: sub),
                  ),
                ],
              ),
            ),
            if (t.hasUnread) ...[
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                decoration: const BoxDecoration(
                  color: AppColors.danger,
                  borderRadius: AppRadius.brPill,
                ),
                child: Text(
                  '${t.unreadCount}',
                  style: AppTextStyles.bodySm.copyWith(
                    color: AppColors.onDanger,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _error(BuildContext context, WidgetRef ref, Object e, Color sub) {
    final t = loadErrorText(e, subject: '문의함');
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(t.title, textAlign: TextAlign.center, style: AppTextStyles.h3),
            const SizedBox(height: 8),
            Text(t.hint,
                textAlign: TextAlign.center,
                style: AppTextStyles.body.copyWith(color: sub)),
            const SizedBox(height: 28),
            AppButton(
              label: '다시 시도',
              fullWidth: true,
              onPressed: () => ref.invalidate(inquiryThreadsProvider),
            ),
          ],
        ),
      ),
    );
  }
}
