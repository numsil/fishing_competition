import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../../../core/router/app_router.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/utils/time_ago.dart';
import '../../../../core/widgets/app_action_sheet.dart';
import '../../../../core/widgets/app_snack_bar.dart';
import '../../../../core/widgets/menu_item.dart';
import '../../../../core/widgets/user_avatar.dart';
import '../../../auth/data/auth_repository.dart';
import '../../../report/presentation/widgets/report_reason_sheet.dart';
import '../../data/feed_repository.dart';
import '../../data/post_model.dart';
import '../../../profile/data/profile_repository.dart';
import '../../../../core/utils/banned_error_handler.dart';
import '../../../../core/utils/load_error_text.dart';
import '../../../../core/widgets/slide_to_confirm.dart';
import '../../../league/data/league_repository.dart';
import '../../../my_league/data/my_league_repository.dart';
import '../../../ranking/data/score_cache_invalidation.dart';
import '../utils/feed_search_utils.dart';
import 'post_image_carousel.dart';
import 'comment_sheet.dart';

/// 글 카드 — 피드 목록과 글 상세가 **같이** 쓴다.
///
/// post_detail_screen 은 원래 이 카드를 복사해서 만든 화면이었다. 그 뒤로
/// 피드만 손보면서 둘이 계속 벌어졌고, 댓글 시트를 합친 뒤에도 본문 쪽에서
/// 다른 점이 계속 나왔다. 복사본을 없애는 것이 유일한 해결이다.
///
/// 이제 피드를 고치면 상세도 같이 바뀐다.

class PostCard extends ConsumerStatefulWidget {
  const PostCard({
    super.key,
    required this.post,
    required this.isDark,
    required this.accent,
    this.onPostGone,
  });

  final Post post;
  final bool isDark;
  final Color accent;

  /// 글이 사라졌을 때(삭제·수정 완료) 호출된다.
  ///
  /// 상세 화면은 이 때 자기 자신을 닫아야 하고, 피드 목록은 아무것도 하지
  /// 않아야 한다. 카드가 직접 Navigator.pop 을 부르면 피드에서는 피드
  /// 화면이 닫혀 버린다.
  final VoidCallback? onPostGone;

  @override
  ConsumerState<PostCard> createState() => _PostCardState();
}

class _PostCardState extends ConsumerState<PostCard> {
  // 댓글 목록 (로컬 상태)
  late List<CommentItem> _comments;

  @override
  void initState() {
    super.initState();
    _comments = [];
  }

  /// 캡션에서 해시태그(#으로 시작하는 단어)를 제거한 텍스트 반환
  String _stripHashtags(String caption) {
    return caption
        .split(RegExp(r'\s+'))
        .where((w) => !w.startsWith('#'))
        .join(' ')
        .trim();
  }

  void _openComments() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => CommentSheet(
        post: widget.post,
        isDark: widget.isDark,
        accent: widget.accent,
        comments: _comments,
        onCommentAdded: (c) => setState(() => _comments.add(c)),
      ),
    );
  }

  Future<void> _sharePostToFeed() async {
    try {
      await ref.read(feedRepositoryProvider).sharePostToFeed(widget.post);
      ref.invalidate(feedPostsProvider);
      ref.invalidate(myPostsProvider);
      ref.invalidate(myProfileProvider);
      if (mounted) {
        AppSnackBar.success(context, '내 피드에 공유되었습니다.');
      }
    } catch (e) {
      if (await handleIfBanned(e)) return;
      if (mounted) {
        AppSnackBar.error(context, actionErrorText(e, failed: '공유하지 못했어요.'));
      }
    }
  }

  void _editPost() {
    context.push(AppRoutes.upload, extra: widget.post).then((_) {
      if (mounted) widget.onPostGone?.call();
    });
  }

  Future<void> _deletePost() async {
    if (!mounted) return;
    await showDeleteConfirmSheet(
      context,
      title: '게시물 삭제',
      content: '이 게시물을 삭제하시겠습니까?\n삭제된 게시물은 복구할 수 없습니다.',
      onConfirmed: _doDeletePost,
    );
  }

  void _doDeletePost() async {
    try {
      await ref.read(feedRepositoryProvider).deletePost(widget.post.id);
      ref.invalidate(feedPostsProvider);
      ref.invalidate(myPostsProvider);
      if (widget.post.leagueId != null) {
        ref.invalidate(
            leagueUserPostsProvider(widget.post.leagueId!, widget.post.userId));
        ref.invalidate(leagueRankingProvider(widget.post.leagueId!));
        ref.invalidate(mySeasonStatsProvider);
      }
      invalidateScoreCaches(ref);
      if (mounted) widget.onPostGone?.call();
    } catch (e) {
      if (mounted) {
        AppSnackBar.error(context, actionErrorText(e, failed: '삭제하지 못했어요.'));
      }
    }
  }

  void _openMoreMenu() {
    final currentUserId = ref.read(currentUserProvider)?.id;
    final isOwner =
        currentUserId != null && currentUserId == widget.post.userId;
    final postId = widget.post.id;
    // 리그 조과·개인 기록은 공개 피드에 따로 올릴 수 있다. 일반 피드 글은
    // 이미 공개라 이 항목이 뜨지 않는다.
    final canShareToFeed =
        isOwner && (widget.post.leagueId != null || widget.post.isPersonalRecord);
    final canEdit =
        isOwner && widget.post.leagueId == null && !widget.post.isPersonalRecord;
    showAppActionSheet(
      context,
      items: [
        if (canShareToFeed)
          AppMenuItem(
            icon: LucideIcons.send,
            label: '내 피드에 공유하기',
            onTap: () {
              Navigator.pop(context);
              _sharePostToFeed();
            },
          ),
        if (canEdit)
          AppMenuItem(
            icon: LucideIcons.pencil,
            label: '수정하기',
            onTap: () {
              Navigator.pop(context);
              _editPost();
            },
          ),
        AppMenuItem(
          icon: LucideIcons.link2,
          label: '링크 복사',
          onTap: () {
            Navigator.pop(context);
            final link = 'https://nakstar.app/post/$postId';
            Clipboard.setData(ClipboardData(text: link));
            AppSnackBar.info(context, '링크가 복사되었습니다');
          },
        ),
        AppMenuItem(
          icon: LucideIcons.share,
          label: '공유하기',
          onTap: () => Navigator.pop(context),
        ),
        if (isOwner) ...[
          const AppMenuDivider(),
          AppMenuItem(
            icon: LucideIcons.trash2,
            label: '게시물 삭제',
            destructive: true,
            onTap: () {
              Navigator.pop(context);
              _deletePost();
            },
          ),
        ],
        if (!isOwner) ...[
          const AppMenuDivider(),
          AppMenuItem(
            icon: LucideIcons.flag,
            label: '신고하기',
            destructive: true,
            onTap: () {
              Navigator.pop(context);
              ReportReasonSheet.show(context, postId);
            },
          ),
        ],
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.post;
    final isDark = widget.isDark;
    final accent = widget.accent;
    final iconColor = isDark ? Colors.white : Colors.black;
    final subColor = isDark ? const Color(0xFF8E8E8E) : const Color(0xFF737373);
    final bgColor = isDark ? AppColors.bg : Colors.white;
    final commentCount = p.commentsCount;
    final hashTags = extractHashtags(p.caption);
    final metaLine = [
      if (p.userKey.isNotEmpty) '@${p.userKey}',
      if (p.location != null && p.location!.isNotEmpty) p.location!,
    ].join(' · ');

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // ── 헤더 ──
        Container(
          color: bgColor,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          child: Row(
            children: [
              GestureDetector(
                onTap: () => context.push('${AppRoutes.userProfile}/${p.userId}'),
                child: UserAvatar(
                  username: p.username,
                  avatarUrl: p.avatarUrl.isNotEmpty ? p.avatarUrl : null,
                  radius: 16,
                  isDark: isDark,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: GestureDetector(
                  onTap: () => context.push('${AppRoutes.userProfile}/${p.userId}'),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Text(
                            p.username,
                            style: AppTextStyles.bodySmTight.copyWith(fontWeight: FontWeight.w700),
                          ),
                        ],
                      ),
                      // 아이디와 장소는 둘 다 메타다. 각각 한 줄씩 쌓으면
                      // 아바타 옆이 세 줄이 된다. 한 줄로 합쳐 두 줄로 둔다.
                      if (metaLine.isNotEmpty)
                        Text(metaLine, style: TextStyle(fontSize: 11, color: subColor)),
                    ],
                  ),
                ),
              ),
              IconButton(
                onPressed: _openMoreMenu,
                icon: Icon(LucideIcons.moreHorizontal, color: iconColor, size: 20),
                visualDensity: VisualDensity.compact,
                padding: EdgeInsets.zero,
              ),
            ],
          ),
        ),

        // ── 측정값 칩 ──
        if (p.length != null || p.weight != null || p.catchCount > 1)
          Container(
            color: bgColor,
            padding: const EdgeInsets.fromLTRB(14, 6, 14, 2),
            child: Row(
              children: [
                if (p.length != null) ...[
                  Icon(LucideIcons.ruler, size: 12, color: accent),
                  const SizedBox(width: 4),
                  Text(
                    '${p.length!.toStringAsFixed(1)}cm',
                    style: AppTextStyles.bodySmTight.copyWith(fontWeight: FontWeight.w700, color: accent),
                  ),
                  const SizedBox(width: 12),
                ],
                if (p.weight != null) ...[
                  Icon(LucideIcons.scale, size: 12, color: subColor),
                  const SizedBox(width: 4),
                  Text(
                    '${(p.weight! / 1000).toStringAsFixed(p.weight! >= 1000 ? 2 : 1)}kg',
                    style: AppTextStyles.bodySmTight.copyWith(color: subColor),
                  ),
                  const SizedBox(width: 12),
                ],
                if (p.catchCount > 1) ...[
                  Icon(LucideIcons.fish, size: 12, color: subColor),
                  const SizedBox(width: 4),
                  Text(
                    '${p.catchCount}마리',
                    style: AppTextStyles.bodySmTight.copyWith(color: subColor),
                  ),
                ],
              ],
            ),
          ),

        // ── 미디어 (이미지 슬라이드 or 동영상) ──
        PostImageCarousel(
          post: p,
          isDark: isDark,
          accent: accent,
        ),

        // ── 액션 버튼 ──
        Container(
          color: bgColor,
          padding: const EdgeInsets.fromLTRB(14, 8, 14, 2),
          child: Row(
            children: [
              // 좋아요
              GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () =>
                    ref.read(feedPostsProvider.notifier).toggleLike(p.id),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 2),
                  child: Icon(
                    p.isLiked ? Icons.favorite : Icons.favorite_border,
                    color: p.isLiked ? AppColors.danger : iconColor,
                    size: 22,
                  ),
                ),
              ),
              if (p.likeCount > 0) ...[
                const SizedBox(width: 4),
                Text(
                  '${p.likeCount}',
                  style: AppTextStyles.bodySmTight.copyWith(
                      fontWeight: FontWeight.w600, color: iconColor),
                ),
              ],
              const SizedBox(width: 16),
              // 댓글
              GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: _openComments,
                child: Icon(LucideIcons.messageCircle, color: iconColor, size: 22),
              ),
              if (commentCount > 0) ...[
                const SizedBox(width: 4),
                Text(
                  '$commentCount',
                  style: AppTextStyles.bodySmTight.copyWith(
                      fontWeight: FontWeight.w600, color: iconColor),
                ),
              ],
              const SizedBox(width: 16),
              // 공유
              GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () {
                  final link = 'https://nakstar.app/post/${p.id}';
                  Clipboard.setData(ClipboardData(text: link));
                  AppSnackBar.info(context, '링크가 복사되었습니다');
                },
                child: Icon(LucideIcons.share2, color: iconColor, size: 22),
              ),
            ],
          ),
        ),

        // ── 캡션 (해시태그 제외한 일반 텍스트만) ──
        if (p.caption != null && p.caption!.isNotEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
            child: Text.rich(
              TextSpan(
                children: [
                  TextSpan(
                    text: p.username,
                    style: AppTextStyles.bodySmTight.copyWith(fontWeight: FontWeight.w700),
                  ),
                  const TextSpan(text: '  '),
                  TextSpan(
                    text: _stripHashtags(p.caption!),
                    style: AppTextStyles.bodySmTight,
                  ),
                ],
              ),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ),

        // ── 해시태그 행 ──
        if (hashTags.isNotEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 3, 16, 0),
            child: Text(
              hashTags.join('  '),
              style: AppTextStyles.bodySmTight.copyWith(
                color: isDark ? const Color(0xFF4A9ECC) : const Color(0xFF00376B),
              ),
            ),
          ),

        // ── 댓글 더보기 ──
        if (commentCount > 0)
          GestureDetector(
            onTap: _openComments,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 5, 16, 0),
              child: Text(
                '댓글 $commentCount개 모두 보기',
                style: AppTextStyles.bodySmTight.copyWith(color: subColor),
              ),
            ),
          ),

        // ── 최신 댓글 1개 미리보기 ──
        if (_comments.isNotEmpty)
          GestureDetector(
            onTap: _openComments,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 3, 16, 0),
              child: Text.rich(
                TextSpan(
                  children: [
                    TextSpan(
                      text: _comments.last.user,
                      style: AppTextStyles.bodySmTight.copyWith(fontWeight: FontWeight.w700),
                    ),
                    const TextSpan(text: '  '),
                    TextSpan(
                      text: _comments.last.text,
                      style: AppTextStyles.bodySmTight,
                    ),
                  ],
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ),

        // ── 시간 ──
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 5, 16, 12),
          child: Text(
            formatTimeAgo(p.createdAt),
            style: TextStyle(fontSize: 10, color: subColor),
          ),
        ),

        Divider(
          height: 0.5,
          thickness: 0.5,
          color: isDark ? const Color(0xFF262626) : const Color(0xFFDBDBDB),
        ),
      ],
    );
  }
}