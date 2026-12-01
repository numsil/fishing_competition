import 'package:flutter/material.dart';
import '../../../../core/theme/app_radius.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons/lucide_icons.dart';
import '../../../../core/router/app_router.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/slide_to_confirm.dart';
import '../../../../core/widgets/user_avatar.dart';
import '../../../auth/data/auth_repository.dart';
import '../../../league/data/league_repository.dart';
import '../../../profile/data/profile_repository.dart';
import '../../../my_league/data/my_league_repository.dart';
import '../../../ranking/data/score_cache_invalidation.dart';
import '../../data/feed_repository.dart';
import '../../data/post_model.dart';
import '../widgets/post_image_carousel.dart';
import '../../../../core/widgets/app_snack_bar.dart';
import '../../../../core/utils/banned_error_handler.dart';
import '../../../../core/utils/time_ago.dart';
import '../../../../core/widgets/menu_item.dart';
import '../../../../core/widgets/app_action_sheet.dart';
import '../../../../core/extensions/theme_extensions.dart';
import '../utils/feed_search_utils.dart';
import '../../../report/presentation/widgets/report_reason_sheet.dart';
import '../../../../core/widgets/app_app_bar.dart';
import '../../../../core/widgets/app_icon_button.dart';
import '../../../../core/theme/app_icon_size.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/widgets/app_tappable.dart';
import '../../../../core/utils/load_error_text.dart';

class PostDetailScreen extends ConsumerStatefulWidget {
  const PostDetailScreen({super.key, required this.post});
  final Post post;

  @override
  ConsumerState<PostDetailScreen> createState() => _PostDetailScreenState();
}

class _PostDetailScreenState extends ConsumerState<PostDetailScreen> {
  final List<_Comment> _comments = [];
  late bool _isLiked = widget.post.isLiked;
  late int _likeCount = widget.post.likeCount;

  /// 좋아요 토글 — 낙관적 업데이트 + 실패 시 롤백.
  Future<void> _toggleLike() async {
    final prevLiked = _isLiked;
    final prevCount = _likeCount;
    setState(() {
      _isLiked = !prevLiked;
      _likeCount = _isLiked ? prevCount + 1 : (prevCount > 0 ? prevCount - 1 : 0);
    });
    try {
      await ref.read(feedRepositoryProvider).toggleLike(widget.post.id, _isLiked);
      ref.invalidate(feedPostsProvider);
    } catch (e) {
      if (mounted) {
        setState(() {
          _isLiked = prevLiked;
          _likeCount = prevCount;
        });
      }
      await handleIfBanned(e);
    }
  }

  String _stripHashtags(String caption) {
    return caption.split(RegExp(r'\s+')).where((w) => !w.startsWith('#')).join(' ').trim();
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
        ref.invalidate(leagueUserPostsProvider(widget.post.leagueId!, widget.post.userId));
        ref.invalidate(leagueRankingProvider(widget.post.leagueId!));
        ref.invalidate(mySeasonStatsProvider);
      }
      invalidateScoreCaches(ref);
      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (mounted) {
                AppSnackBar.error(context, actionErrorText(e, failed: '삭제하지 못했어요.'));
      }
    }
  }

  void _editPost() {
    context.push(AppRoutes.upload, extra: widget.post).then((_) {
      if (mounted) Navigator.of(context).pop();
    });
  }

  void _openComments() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _CommentSheet(
        post: widget.post,
        isDark: context.isDark,
        accent: context.accentColor,
        comments: _comments,
        onCommentAdded: (c) => setState(() => _comments.add(c)),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.post;
    final iconColor = context.isDark ? Colors.white : Colors.black;
    final subColor = context.isDark ? AppColors.textSecondary : AppColors.lightTextSub;
    final bgColor = context.isDark ? AppColors.bg : Colors.white;
    final hashTags = extractHashtags(p.caption);

    return Scaffold(
      backgroundColor: bgColor,
      appBar: AppAppBar(
        title: '게시물',
        actions: [
          AppIconButton(
            icon: LucideIcons.moreHorizontal,
            semanticLabel: '더보기',
            onTap: () {
              final currentUserId = ref.read(currentUserProvider)?.id;
              final isOwner =
                  currentUserId != null && currentUserId == p.userId;
              final canShareToFeed =
                  isOwner && (p.leagueId != null || p.isPersonalRecord);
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
                  if (isOwner && p.leagueId == null && !p.isPersonalRecord)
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
                      Clipboard.setData(ClipboardData(
                          text: 'https://nakstar.app/post/${p.id}'));
                      AppSnackBar.info(context, '링크가 복사되었습니다');
                    },
                  ),
                  AppMenuItem(
                    icon: LucideIcons.share,
                    label: '공유하기',
                    onTap: () => Navigator.pop(context),
                  ),
                  const AppMenuDivider(),
                  if (isOwner)
                    AppMenuItem(
                      icon: LucideIcons.trash2,
                      label: '게시물 삭제',
                      destructive: true,
                      onTap: () {
                        Navigator.pop(context);
                        _deletePost();
                      },
                    )
                  else
                    AppMenuItem(
                      icon: LucideIcons.flag,
                      label: '신고하기',
                      destructive: true,
                      onTap: () {
                        Navigator.pop(context);
                        ReportReasonSheet.show(context, p.id);
                      },
                    ),
                ],
              );
            },
          ),
        ],
      ),
      body: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // 헤더
            Container(
              color: bgColor,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              child: Row(children: [
                AppTappable(
                  onTap: () => context.push('${AppRoutes.userProfile}/${p.userId}'),
                  child: UserAvatar(
                    username: p.username,
                    avatarUrl: p.avatarUrl.isNotEmpty ? p.avatarUrl : null,
                    radius: 18,
                    isDark: context.isDark,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: AppTappable(
                    onTap: () => context.push('${AppRoutes.userProfile}/${p.userId}'),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Row(children: [
                        Text(p.username,
                            style: AppTextStyles.body.copyWith(fontWeight: FontWeight.w700)),
                      ]),
                      if (p.userKey.isNotEmpty)
                        Text('@${p.userKey}', style: AppTextStyles.bodySm.copyWith(color: subColor)),
                      if (p.location != null)
                        Text(p.location!, style: AppTextStyles.bodySm.copyWith(color: subColor)),
                    ]),
                  ),
                ),
              ]),
            ),

            // 미디어 (이미지 슬라이드 or 동영상)
            PostImageCarousel(
              post: p,
              isDark: context.isDark,
              accent: context.accentColor,
            ),

            // 액션 버튼 — 간격 0 은 의도다 (피드와 같은 이유).
            // AppTappable 의 44px 최소 터치 영역이 아이콘 좌우에 10px 씩
            // 여백을 만든다. SizedBox(16) 을 더하면 아이콘 중심 간격이
            // 40dp → 68dp 로 벌어져 액션들이 흩어져 보인다.
            Container(
              color: bgColor,
              padding: const EdgeInsets.fromLTRB(4, 8, 4, 2),
              child: Row(children: [
                AppTappable(
                  onTap: _toggleLike,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 2),
                    child: Icon(
                      // 아이콘 예외: lucide 에는 채워진 하트가 없다.
                      // 좋아요 on/off 를 채움으로 구분해야 해서 Material 을 쓴다.
                      _isLiked ? Icons.favorite : Icons.favorite_border,
                      color: _isLiked ? AppColors.danger : iconColor,
                      size: 22,
                    ),
                  ),
                ),
                if (_likeCount > 0) ...[
                  const SizedBox(width: 0),
                  Text('$_likeCount',
                      style: AppTextStyles.bodySm.copyWith(fontWeight: FontWeight.w600, color: iconColor)),
                ],
                const SizedBox(width: 0),
                AppTappable(
                  onTap: _openComments,
                  child: Icon(LucideIcons.messageCircle, color: iconColor, size: AppIconSize.lg),
                ),
                if (p.commentsCount > 0) ...[
                  const SizedBox(width: 0),
                  Text('${p.commentsCount}',
                      style: AppTextStyles.bodySm.copyWith(fontWeight: FontWeight.w600, color: iconColor)),
                ],
                const SizedBox(width: 0),
                AppTappable(
                  onTap: () {
                    final link = 'https://nakstar.app/post/${p.id}';
                    Clipboard.setData(ClipboardData(text: link));
                    AppSnackBar.info(context, '링크가 복사되었습니다');
                  },
                  child: Icon(LucideIcons.send, color: iconColor, size: AppIconSize.lg),
                ),
              ]),
            ),

            // 조과 정보 (길이)
            if (p.length != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 6, 16, 0),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(
                    color: context.accentColor.withValues(alpha: 0.08),
                    borderRadius: AppRadius.brSm,
                  ),
                  child: Row(children: [
                    Icon(LucideIcons.fish, size: AppIconSize.sm, color: context.accentColor),
                    const SizedBox(width: 8),
                    Text('${p.length}cm',
                        style: AppTextStyles.bodySm.copyWith(color: context.accentColor, fontWeight: FontWeight.w700)),
                  ]),
                ),
              ),

            // 캡션
            if (p.caption != null && p.caption!.isNotEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                child: Text.rich(
                  TextSpan(children: [
                    TextSpan(text: p.username,
                        style: AppTextStyles.bodySm.copyWith(fontWeight: FontWeight.w700)),
                    const TextSpan(text: '  '),
                    TextSpan(text: _stripHashtags(p.caption!),
                        style: AppTextStyles.bodySm),
                  ]),
                ),
              ),

            // 해시태그
            if (hashTags.isNotEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
                child: Text(
                  hashTags.join('  '),
                  style: AppTextStyles.bodySm.copyWith(color: context.isDark ? AppColors.info : AppColors.info),
                ),
              ),

            // 댓글 보기
            AppTappable(
              onTap: _openComments,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                child: Text(
                  _comments.isEmpty
                      ? '댓글 달기...'
                      : '댓글 ${_comments.length}개 모두 보기',
                  style: AppTextStyles.bodySm.copyWith(color: subColor),
                ),
              ),
            ),

            // 최신 댓글 미리보기
            if (_comments.isNotEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
                child: Text.rich(
                  TextSpan(children: [
                    TextSpan(text: _comments.last.user,
                        style: AppTextStyles.bodySm.copyWith(fontWeight: FontWeight.w700)),
                    const TextSpan(text: '  '),
                    TextSpan(text: _comments.last.text, style: AppTextStyles.bodySm),
                  ]),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),

            // 시간
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 6, 16, 24),
              child: Text(
                _timeAgo(p.createdAt),
                style: AppTextStyles.bodySm.copyWith(color: subColor),
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _timeAgo(DateTime dt) => formatTimeAgo(dt);
}

// ── 댓글 시트 ────────────────────────────────────────────
class _CommentSheet extends ConsumerStatefulWidget {
  const _CommentSheet({
    required this.post, required this.isDark, required this.accent,
    required this.comments, required this.onCommentAdded,
  });
  final Post post;
  final bool isDark;
  final Color accent;
  final List<_Comment> comments;
  final ValueChanged<_Comment> onCommentAdded;

  @override
  ConsumerState<_CommentSheet> createState() => _CommentSheetState();
}

class _CommentSheetState extends ConsumerState<_CommentSheet> {
  final _ctrl = TextEditingController();
  final _scrollCtrl = ScrollController();
  late List<_Comment> _localComments;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _localComments = [];
    Future.microtask(() => _loadComments());
  }

  @override
  void dispose() {
    _ctrl.dispose();
    _scrollCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadComments() async {
    try {
      final data = await ref.read(feedRepositoryProvider).getComments(widget.post.id);
      if (!mounted) return;
      final currentUser = ref.read(currentUserProvider);
      setState(() {
        _localComments = data.map((d) => _commentFromDb(d, currentUser?.id ?? '')).toList();
        _isLoading = false;
      });
    } catch (_) {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  _Comment _commentFromDb(Map<String, dynamic> data, String currentUserId) {
    final usersData = data['users'] as Map?;
    final username = usersData?['username'] as String? ?? '알 수 없음';
    final avatarUrl = usersData?['avatar_url'] as String? ?? '';
    final userId = data['user_id'] as String? ?? '';
    final createdAt = DateTime.tryParse(data['created_at'] as String? ?? '')?.toLocal() ?? DateTime.now();
    final timeAgo = formatTimeAgo(createdAt);
    return _Comment(user: username, text: data['content'] as String? ?? '', timeAgo: timeAgo, userId: userId, avatarUrl: avatarUrl);
  }

  Future<void> _submit() async {
    final text = _ctrl.text.trim();
    if (text.isEmpty) return;
    final user = ref.read(currentUserProvider);
    final username = user?.userMetadata?['username'] as String? ?? '나';
    final comment = _Comment(user: username, text: text, timeAgo: '방금');
    setState(() => _localComments.add(comment));
    widget.onCommentAdded(comment);
    _ctrl.clear();
    if (user != null) {
      try {
        await ref.read(feedRepositoryProvider).addComment(widget.post.id, user.id, text);
        ref.invalidate(feedPostsProvider);
        await _loadComments();
      } catch (e) {
        if (await handleIfBanned(e)) return;
      }
    }
  }

  /// 댓글 본문의 @멘션을 accent 색으로 구분해 렌더 (나머지는 기본색)
  List<InlineSpan> _buildContentSpans(String text, Color mentionColor) {
    final spans = <InlineSpan>[];
    final re = RegExp(r'@[^\s]+');
    var last = 0;
    for (final m in re.allMatches(text)) {
      if (m.start > last) spans.add(TextSpan(text: text.substring(last, m.start)));
      spans.add(TextSpan(
        text: m.group(0),
        style: TextStyle(color: mentionColor, fontWeight: FontWeight.w600),
      ));
      last = m.end;
    }
    if (last < text.length) spans.add(TextSpan(text: text.substring(last)));
    if (spans.isEmpty) spans.add(TextSpan(text: text));
    return spans;
  }

  @override
  Widget build(BuildContext context) {
    final isDark = widget.isDark;
    final accent = widget.accent;
    final bg = isDark ? AppColors.surface1 : AppColors.lightSurface;
    final subColor = isDark ? AppColors.textSecondary : AppColors.lightTextSub;
    final divColor = isDark ? AppColors.surface3 : AppColors.lightDivider;

    return DraggableScrollableSheet(
      initialChildSize: 0.75,
      minChildSize: 0.4,
      maxChildSize: 0.95,
      builder: (_, scrollController) {
        return Container(
          decoration: BoxDecoration(
            color: bg,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(AppRadius.lg)),
          ),
          child: Column(children: [
            const SizedBox(height: 10),
            Container(width: 36, height: 4,
                decoration: BoxDecoration(
                    color: isDark ? AppColors.surface3 : AppColors.lightDivider,
                    borderRadius: AppRadius.brXs)),
            Padding(
              padding: EdgeInsets.symmetric(vertical: 14),
              child: Text('댓글', style: AppTextStyles.body.copyWith(fontWeight: FontWeight.w700)),
            ),
            const Divider(height: 1),
            Expanded(
              child: _isLoading
                  ? Center(child: CircularProgressIndicator(color: accent, strokeWidth: 2))
                  : _localComments.isEmpty
                      ? Center(child: Text('첫 번째 댓글을 달아보세요',
                          style: AppTextStyles.body.copyWith(color: subColor)))
                      : ListView.builder(
                          controller: _scrollCtrl,
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          itemCount: _localComments.length,
                          itemBuilder: (_, i) {
                            final c = _localComments[i];
                            void goToProfile() {
                              if (c.userId.isNotEmpty) {
                                context.push('${AppRoutes.userProfile}/${c.userId}');
                              }
                            }
                            return Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                AppTappable(
                                  onTap: goToProfile,
                                  child: UserAvatar(
                                    username: c.user,
                                    avatarUrl: c.avatarUrl.isNotEmpty ? c.avatarUrl : null,
                                    radius: 16,
                                    isDark: isDark,
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(child: Text.rich(TextSpan(children: [
                                  WidgetSpan(
                                    alignment: PlaceholderAlignment.baseline,
                                    baseline: TextBaseline.alphabetic,
                                    child: AppTappable(
                                      onTap: goToProfile,
                                      child: Text(c.user,
                                          style: AppTextStyles.bodySm.copyWith(fontWeight: FontWeight.w700)),
                                    ),
                                  ),
                                  const TextSpan(text: '  '),
                                  TextSpan(
                                    style: AppTextStyles.bodySm,
                                    children: _buildContentSpans(c.text, context.accentColor),
                                  ),
                                ]))),
                              ]),
                            );
                          },
                        ),
            ),
            const Divider(height: 1),
            SafeArea(
              top: false,
              child: Padding(
                padding: EdgeInsets.only(
                  left: 12, right: 12, top: 10,
                  bottom: MediaQuery.of(context).viewInsets.bottom > 0 ? 10 : 12,
                ),
                child: Row(children: [
                  Expanded(
                    child: TextField(
                      controller: _ctrl,
                      style: AppTextStyles.body,
                      decoration: InputDecoration(
                        hintText: '댓글 달기...',
                        hintStyle: AppTextStyles.body.copyWith(color: subColor),
                        border: OutlineInputBorder(
                            borderRadius: AppRadius.brLg,
                            borderSide: BorderSide(color: divColor)),
                        enabledBorder: OutlineInputBorder(
                            borderRadius: AppRadius.brLg,
                            borderSide: BorderSide(color: divColor)),
                        focusedBorder: OutlineInputBorder(
                            borderRadius: AppRadius.brLg,
                            borderSide: BorderSide(color: accent)),
                        contentPadding:
                            const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                        isDense: true,
                      ),
                      // 피드 시트와 같은 규칙: 엔터는 줄바꿈, 전송은 옆 버튼.
                      minLines: 1,
                      maxLines: 5,
                      keyboardType: TextInputType.multiline,
                      textInputAction: TextInputAction.newline,
                    ),
                  ),
                  const SizedBox(width: 8),
                  ValueListenableBuilder(
                    valueListenable: _ctrl,
                    builder: (_, val, __) => AppTappable(
                      onTap: val.text.trim().isNotEmpty ? _submit : null,
                      child: Text('게시',
                          style: AppTextStyles.body.copyWith(fontWeight: FontWeight.w700, color: val.text.trim().isNotEmpty ? context.accentColor : subColor)),
                    ),
                  ),
                ]),
              ),
            ),
          ]),
        );
      },
    );
  }
}

class _Comment {
  const _Comment({
    required this.user,
    required this.text,
    required this.timeAgo,
    this.userId = '',
    this.avatarUrl = '',
  });
  final String user, text, timeAgo;
  final String userId;
  final String avatarUrl;
}
