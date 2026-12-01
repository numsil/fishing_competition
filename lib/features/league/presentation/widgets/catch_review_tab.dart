import 'package:flutter/material.dart';
import '../../../../core/utils/load_error_text.dart';
import '../../../../core/widgets/empty_state.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/app_snack_bar.dart';
import '../../../../core/utils/banned_error_handler.dart';
import '../../../../core/extensions/theme_extensions.dart';
import '../../../ranking/data/score_cache_invalidation.dart';
import '../../data/league_repository.dart';
import '../screens/catch_review_detail_screen.dart';
import 'catch_review_item.dart';

class CatchReviewTab extends ConsumerWidget {
  const CatchReviewTab({super.key, required this.leagueId});
  final String leagueId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isDark = context.isDark;
    final postsAsync = ref.watch(leagueCatchesForReviewProvider(leagueId));

    return postsAsync.when(
      data: (posts) {
        if (posts.isEmpty) {
          return RefreshIndicator(
            onRefresh: () async =>
                ref.invalidate(leagueCatchesForReviewProvider(leagueId)),
            child: ListView(
              children: [
                SizedBox(
                  height: 300,
                  child: Center(
                    child: Text(
                      '등록된 조과가 없습니다',
                      style: TextStyle(
                        color: isDark
                            ? AppColors.textSecondary
                            : AppColors.lightTextSub,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          );
        }
        return RefreshIndicator(
          onRefresh: () async =>
              ref.invalidate(leagueCatchesForReviewProvider(leagueId)),
          child: ListView.builder(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 40),
            itemCount: posts.length,
            itemBuilder: (context, index) {
              final post = posts[index];
              return CatchReviewItem(
                post: post,
                isDark: isDark,
                onTap: () async {
                  await Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => CatchReviewDetailScreen(
                        post: post,
                        leagueId: leagueId,
                      ),
                    ),
                  );
                  // 상세 화면에서 보류/해지 후 목록 갱신
                  ref.invalidate(leagueCatchesForReviewProvider(leagueId));
                  ref.invalidate(leagueRankingProvider(leagueId));
                  invalidateScoreCaches(ref);
                },
                onHold: () async {
                  try {
                    await ref.read(leagueRepositoryProvider).holdPost(post.id);
                    ref.invalidate(leagueCatchesForReviewProvider(leagueId));
                    ref.invalidate(leagueRankingProvider(leagueId));
                    invalidateScoreCaches(ref);
                  } catch (e) {
                    if (await handleIfBanned(e)) return;
                    if (context.mounted) {
                      AppSnackBar.error(context, actionErrorText(e, failed: '보류 처리하지 못했어요.'));
                    }
                  }
                },
                onUnhold: () async {
                  try {
                    await ref.read(leagueRepositoryProvider).unholdPost(post.id);
                    ref.invalidate(leagueCatchesForReviewProvider(leagueId));
                    ref.invalidate(leagueRankingProvider(leagueId));
                    invalidateScoreCaches(ref);
                  } catch (e) {
                    if (await handleIfBanned(e)) return;
                    if (context.mounted) {
                      AppSnackBar.error(context, actionErrorText(e, failed: '보류를 해지하지 못했어요.'));
                    }
                  }
                },
              );
            },
          ),
        );
      },
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => _loadError(context, e, '조과'),
    );
  }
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
