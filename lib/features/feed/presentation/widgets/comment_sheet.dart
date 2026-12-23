import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../../../core/extensions/theme_extensions.dart';
import '../../../../core/router/app_router.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/utils/banned_error_handler.dart';
import '../../../../core/utils/load_error_text.dart';
import '../../../../core/utils/time_ago.dart';
import '../../../../core/widgets/app_action_sheet.dart';
import '../../../../core/widgets/app_snack_bar.dart';
import '../../../../core/widgets/menu_item.dart';
import '../../../../core/widgets/slide_to_confirm.dart';
import '../../../../core/widgets/user_avatar.dart';
import '../../../auth/data/auth_repository.dart';
import '../../../report/presentation/widgets/report_reason_sheet.dart';
import '../../data/feed_repository.dart';
import '../../data/post_model.dart';

/// 댓글 시트 — 피드와 글 상세가 **같이** 쓴다.
///
/// 전에는 이 위젯이 두 벌이었다. post_detail_screen 쪽이 feed_screen 쪽의
/// 복사본이었는데, 이후 피드 쪽에만 수정·삭제·답글·신고가 붙으면서
/// 갈라졌다. 그래서 피드에서 연 댓글과 프로필에서 연 댓글이 다르게
/// 동작했다 — 후자는 읽고 쓰는 것만 됐다.
///
/// 기능이 많은 쪽(피드)을 그대로 옮긴 것이라 피드의 동작은 바뀌지 않고,
/// 상세 화면이 같은 기능을 얻는다.

// ── 댓글 시트 ─────────────────────────────────────────
class CommentSheet extends ConsumerStatefulWidget {
  const CommentSheet({
    super.key,
    required this.post,
    required this.isDark,
    required this.accent,
    required this.comments,
    required this.onCommentAdded,
  });
  final Post post;
  final bool isDark;
  final Color accent;
  final List<CommentItem> comments;
  final ValueChanged<CommentItem> onCommentAdded;

  @override
  ConsumerState<CommentSheet> createState() => _CommentSheetState();
}

class _CommentSheetState extends ConsumerState<CommentSheet> {
  final _ctrl = TextEditingController();
  final _scrollCtrl = ScrollController();
  final _focusNode = FocusNode();
  late List<CommentItem> _localComments;
  String? _replyTo;
  String? _editingId; // 수정 중인 댓글 id (null이면 일반 작성 모드)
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
    _focusNode.dispose();
    super.dispose();
  }

  /// "수정" 탭 → 해당 댓글 본문을 입력창에 불러오고 수정 모드 진입.
  void _startEditComment(CommentItem comment) {
    if (comment.id.isEmpty) return;
    setState(() {
      _editingId = comment.id;
      _replyTo = null;
      _ctrl.text = comment.text;
      _ctrl.selection = TextSelection.fromPosition(
        TextPosition(offset: _ctrl.text.length),
      );
    });
    _focusNode.requestFocus();
  }

  void _cancelEdit() {
    setState(() => _editingId = null);
    _ctrl.clear();
    _focusNode.unfocus();
  }

  /// 댓글 꾹 누르면 뜨는 액션 시트. 본인 댓글: 수정/삭제, 남의 댓글: 신고.
  void _showCommentActions(CommentItem comment) {
    if (comment.id.isEmpty) return;
    showAppActionSheet(
      context,
      items: [
        if (comment.isMe) ...[
          AppMenuItem(
            icon: LucideIcons.pencil,
            label: '수정',
            onTap: () {
              Navigator.pop(context);
              _startEditComment(comment);
            },
          ),
          AppMenuItem(
            icon: LucideIcons.trash2,
            label: '삭제',
            destructive: true,
            onTap: () {
              Navigator.pop(context);
              _confirmDeleteComment(comment);
            },
          ),
        ] else
          AppMenuItem(
            icon: LucideIcons.flag,
            label: '신고',
            destructive: true,
            onTap: () {
              Navigator.pop(context);
              ReportReasonSheet.showForComment(context, comment.id, postId: widget.post.id);
            },
          ),
      ],
    );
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

  CommentItem _commentFromDb(Map<String, dynamic> data, String currentUserId) {
    final usersData = data['users'] as Map?;
    final username = usersData?['username'] as String? ?? '알 수 없음';
    final avatarUrl = usersData?['avatar_url'] as String? ?? '';
    final userKey = usersData?['user_key'] as String? ?? '';
    final userId = data['user_id'] as String? ?? '';
    final createdAt = DateTime.tryParse(data['created_at'] as String? ?? '')?.toLocal() ?? DateTime.now();
    final timeAgo = formatTimeAgo(createdAt);
    return CommentItem(
      id: data['id'] as String? ?? '',
      user: username,
      text: data['content'] as String? ?? '',
      timeAgo: timeAgo,
      isMe: userId == currentUserId,
      userId: userId,
      userKey: userKey,
      avatarUrl: avatarUrl,
    );
  }

  Future<void> _confirmDeleteComment(CommentItem comment) async {
    if (comment.id.isEmpty) return;
    showDeleteConfirmSheet(
      context,
      title: '댓글 삭제',
      content: '이 댓글을 삭제하시겠습니까?',
      onConfirmed: () async {
        try {
          await ref.read(feedRepositoryProvider).deleteComment(comment.id);
          if (!mounted) return;
          setState(() => _localComments.removeWhere((c) => c.id == comment.id));
          ref.invalidate(feedPostsProvider);
        } catch (e) {
          if (mounted) AppSnackBar.error(context, actionErrorText(e, failed: '삭제하지 못했어요.'));
        }
      },
    );
  }

  Future<void> _submit() async {
    final text = _ctrl.text.trim();
    if (text.isEmpty) return;

    // 수정 모드: 해당 댓글만 로컬에서 즉시 교체(낙관적) → 서버 반영 → 실패 시 롤백.
    // (전체 재조회 _loadComments를 없애 ap-south-1 왕복 1회로 단축, 즉시 반영)
    if (_editingId != null) {
      final id = _editingId!;
      final idx = _localComments.indexWhere((c) => c.id == id);
      final prev = idx != -1 ? _localComments[idx] : null;

      setState(() {
        if (idx != -1 && prev != null) {
          _localComments[idx] = CommentItem(
            id: prev.id,
            user: prev.user,
            text: text,
            timeAgo: prev.timeAgo,
            isMe: prev.isMe,
            userId: prev.userId,
            userKey: prev.userKey,
            avatarUrl: prev.avatarUrl,
          );
        }
        _editingId = null;
      });
      _ctrl.clear();
      _focusNode.unfocus();

      try {
        await ref.read(feedRepositoryProvider).updateComment(id, text);
      } catch (e) {
        // 실패 시 원래 댓글로 롤백
        if (mounted && idx != -1 && prev != null) {
          setState(() => _localComments[idx] = prev);
        }
        if (await handleIfBanned(e)) return;
        if (mounted) AppSnackBar.error(context, actionErrorText(e, failed: '댓글을 수정하지 못했어요.'));
      }
      return;
    }

    final user = ref.read(currentUserProvider);
    final username = user?.userMetadata?['username'] as String? ?? '나';

    // 답글이면 @멘션을 붙인 본문을 화면·DB에 동일하게 사용한다.
    // (이전엔 화면엔 @멘션을 표시하면서 DB엔 원문만 저장 → 재진입 시 일반 댓글로 보였음)
    final content = _replyTo != null ? '@$_replyTo $text' : text;

    final comment = CommentItem(
      user: username,
      text: content,
      timeAgo: '방금',
      isMe: true,
    );
    setState(() {
      _localComments.add(comment);
      _replyTo = null;
    });
    widget.onCommentAdded(comment);
    _ctrl.clear();

    if (user != null) {
      try {
        await ref.read(feedRepositoryProvider).addComment(
          widget.post.id,
          user.id,
          content,
        );
        ref.invalidate(feedPostsProvider);
        await _loadComments();
      } catch (e) {
        if (await handleIfBanned(e)) return;
        // 로컬 UI는 유지, 서버 저장 실패 무시
      }
    }

    Future.delayed(const Duration(milliseconds: 100), () {
      if (_scrollCtrl.hasClients) {
        _scrollCtrl.animateTo(
          _scrollCtrl.position.maxScrollExtent,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      }
    });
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
            borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
          ),
          child: Column(
            children: [
              // 핸들
              const SizedBox(height: 10),
              Container(
                width: 36, height: 4,
                decoration: BoxDecoration(
                  color: isDark ? AppColors.surface3 : AppColors.lightDivider,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              // 제목
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 14),
                child: Text(
                  '댓글',
                  style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
                ),
              ),
              Divider(height: 1, color: divColor),

              // 댓글 목록
              Expanded(
                child: _isLoading
                    ? Center(child: CircularProgressIndicator(color: accent, strokeWidth: 2))
                    : _localComments.isEmpty
                        ? Center(
                            child: Text(
                              '첫 번째 댓글을 달아보세요',
                              style: TextStyle(color: subColor, fontSize: 14),
                            ),
                          )
                        : ListView.builder(
                            controller: _scrollCtrl,
                            padding: const EdgeInsets.symmetric(vertical: 8),
                            itemCount: _localComments.length,
                            itemBuilder: (_, i) => CommentTile(
                              comment: _localComments[i],
                              isDark: isDark,
                              accent: accent,
                              subColor: subColor,
                              onReply: (user) {
                                if (_editingId != null) _cancelEdit();
                                setState(() => _replyTo = user);
                              },
                              onLongPress: () => _showCommentActions(_localComments[i]),
                            ),
                          ),
              ),

              // 답글 대상 표시
              if (_replyTo != null)
                Container(
                  color: isDark ? AppColors.surface2 : AppColors.lightSurface2,
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  child: Row(
                    children: [
                      Text(
                        '@$_replyTo 에게 답글 작성 중',
                        style: TextStyle(fontSize: 12, color: subColor),
                      ),
                      const Spacer(),
                      GestureDetector(
                        onTap: () => setState(() => _replyTo = null),
                        child: Icon(LucideIcons.x, size: 16, color: subColor),
                      ),
                    ],
                  ),
                ),

              // 수정 중 표시
              if (_editingId != null)
                Container(
                  color: isDark ? AppColors.surface2 : AppColors.lightSurface2,
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  child: Row(
                    children: [
                      Icon(LucideIcons.pencil, size: 14, color: subColor),
                      const SizedBox(width: 6),
                      Text(
                        '댓글 수정 중',
                        style: TextStyle(fontSize: 12, color: subColor),
                      ),
                      const Spacer(),
                      GestureDetector(
                        onTap: _cancelEdit,
                        child: Icon(LucideIcons.x, size: 16, color: subColor),
                      ),
                    ],
                  ),
                ),

              Divider(height: 1, color: divColor),

              // 댓글 입력창
              //
              // 키보드 높이(viewInsets.bottom)를 아래 여백에 더한다.
              // DraggableScrollableSheet 는 높이가 화면 비율로 고정이라
              // 키보드가 올라와도 시트가 줄지 않는다. 그래서 더해 주지
              // 않으면 **입력줄이 키보드에 그대로 덮여** 무엇을 치는지
              // 보이지 않는다. 더하면 입력줄이 키보드 위로 올라오고
              // 목록이 그만큼 짧아진다.
              SafeArea(
                top: false,
                child: Padding(
                  padding: EdgeInsets.only(
                    left: 12,
                    right: 12,
                    top: 10,
                    bottom: MediaQuery.of(context).viewInsets.bottom +
                        (MediaQuery.of(context).viewInsets.bottom > 0 ? 10 : 12),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 32, height: 32,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: isDark ? AppColors.surface2 : AppColors.lightSurface2,
                        ),
                        child: Center(
                          child: Text(
                            '나',
                            style: AppTextStyles.bodySmTight.copyWith(
                              fontWeight: FontWeight.w700,
                              color: isDark ? Colors.white : Colors.black,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: TextField(
                          controller: _ctrl,
                          focusNode: _focusNode,
                          style: const TextStyle(fontSize: 14),
                          decoration: InputDecoration(
                            hintText: _editingId != null ? '댓글 수정...' : '댓글 달기...',
                            hintStyle: TextStyle(color: subColor, fontSize: 14),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(22),
                              borderSide: BorderSide(color: divColor),
                            ),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(22),
                              borderSide: BorderSide(color: divColor),
                            ),
                            focusedBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(22),
                              borderSide: BorderSide(color: accent),
                            ),
                            contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                            isDense: true,
                          ),
                          // 여러 줄 입력. 엔터는 줄바꿈이고, 보내는 건 옆
                          // '게시' 버튼이 맡는다. textInputAction 을 send 로
                          // 두면 엔터가 전송이 되어 줄바꿈 자체를 못 넣는다.
                          minLines: 1,
                          maxLines: 5,
                          keyboardType: TextInputType.multiline,
                          textInputAction: TextInputAction.newline,
                        ),
                      ),
                      const SizedBox(width: 8),
                      ValueListenableBuilder(
                        valueListenable: _ctrl,
                        builder: (_, val, __) => GestureDetector(
                          onTap: val.text.trim().isNotEmpty ? _submit : null,
                          child: Text(
                            _editingId != null ? '수정' : '게시',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                              color: val.text.trim().isNotEmpty
                                  ? accent
                                  : subColor,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class CommentTile extends StatefulWidget {
  const CommentTile({
    super.key,
    required this.comment,
    required this.isDark,
    required this.accent,
    required this.subColor,
    required this.onReply,
    required this.onLongPress,
  });
  final CommentItem comment;
  final bool isDark;
  final Color accent;
  final Color subColor;
  final ValueChanged<String> onReply;
  final VoidCallback onLongPress;

  @override
  State<CommentTile> createState() => _CommentTileState();
}

class _CommentTileState extends State<CommentTile> {
  /// 댓글 본문의 @멘션을 accent 색으로 구분해 렌더 (나머지는 기본색)
  List<InlineSpan> _buildContentSpans(String text, Color mentionColor) {
    final spans = <InlineSpan>[];
    final re = RegExp(r'@[^\s]+');
    var last = 0;
    for (final m in re.allMatches(text)) {
      if (m.start > last) {
        spans.add(TextSpan(text: text.substring(last, m.start)));
      }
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
    final c = widget.comment;
    final isDark = widget.isDark;

    void goToProfile() {
      if (c.userId.isNotEmpty) {
        context.push('${AppRoutes.userProfile}/${c.userId}');
      }
    }

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onLongPress: widget.onLongPress,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // 아바타
          GestureDetector(
            onTap: goToProfile,
            child: UserAvatar(
              username: c.user,
              avatarUrl: c.avatarUrl.isNotEmpty ? c.avatarUrl : null,
              radius: 16,
              isDark: isDark,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text.rich(
                  TextSpan(
                    children: [
                      WidgetSpan(
                        alignment: PlaceholderAlignment.baseline,
                        baseline: TextBaseline.alphabetic,
                        child: GestureDetector(
                          onTap: goToProfile,
                          child: Text(
                            c.user,
                            style: AppTextStyles.bodySmTight.copyWith(fontWeight: FontWeight.w700),
                          ),
                        ),
                      ),
                      const TextSpan(text: '  '),
                      TextSpan(
                        style: AppTextStyles.bodySmTight,
                        children: _buildContentSpans(c.text, context.accentColor),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 4),
                Row(
                  children: [
                    Text(c.timeAgo, style: TextStyle(fontSize: 11, color: widget.subColor)),
                    const SizedBox(width: 14),
                    GestureDetector(
                      onTap: () => widget.onReply(c.userKey.isNotEmpty ? c.userKey : c.user),
                      child: Text(
                        '답글 달기',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: widget.subColor,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
      ),
    );
  }
}

// ── 데이터 모델 ─────────────────────────────────────────
class CommentItem {
  const CommentItem({
    this.id = '',
    required this.user,
    required this.text,
    required this.timeAgo,
    this.isMe = false,
    this.userId = '',
    this.userKey = '',
    this.avatarUrl = '',
  });
  final String id;
  final String user, text, timeAgo;
  final bool isMe;
  final String userId;
  final String userKey;
  final String avatarUrl;
}