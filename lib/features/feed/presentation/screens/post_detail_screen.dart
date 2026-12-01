import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/extensions/theme_extensions.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/app_app_bar.dart';
import '../../data/post_model.dart';
import '../widgets/post_card.dart';

/// 글 하나를 전체 화면으로 보여준다.
///
/// 프로필의 사진 격자나 알림에서 들어온다. **본문은 피드와 똑같은
/// [PostCard] 를 그대로 쓴다** — 이 화면은 앱바와 스크롤만 얹는다.
///
/// 전에는 이 화면이 피드 카드를 복사해 만든 366줄짜리 사본이었다. 그래서
/// 피드만 고치면 둘이 계속 벌어졌다. 댓글 시트가 다르고, 좋아요 수가
/// 안 뜨고, 수정·삭제가 한쪽에만 있는 식이었다. 사본을 지우고 같은
/// 위젯을 쓰게 해서, 앞으로 피드를 고치면 이 화면도 같이 바뀐다.
class PostDetailScreen extends ConsumerStatefulWidget {
  const PostDetailScreen({super.key, required this.post});
  final Post post;

  @override
  ConsumerState<PostDetailScreen> createState() => _PostDetailScreenState();
}

class _PostDetailScreenState extends ConsumerState<PostDetailScreen> {
  @override
  Widget build(BuildContext context) {
    final isDark = context.isDark;

    return Scaffold(
      backgroundColor: isDark ? AppColors.bg : AppColors.lightSurface,
      appBar: const AppAppBar(title: '게시물'),
      body: SingleChildScrollView(
        child: PostCard(
          post: widget.post,
          isDark: isDark,
          accent: context.accentColor,
          // 글이 지워지거나 수정이 끝나면 이 화면은 보여줄 것이 없다.
          // 피드 목록에서는 이 콜백을 주지 않으므로 아무 일도 안 한다.
          onPostGone: () {
            if (mounted) Navigator.of(context).pop();
          },
        ),
      ),
    );
  }
}
