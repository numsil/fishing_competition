import 'package:cached_network_image/cached_network_image.dart';
import '../../../../core/theme/app_radius.dart';
import '../../../../core/widgets/stat_block.dart';
import '../../../../core/theme/app_spacing.dart';
import 'package:flutter/material.dart';
import '../../../../core/utils/load_error_text.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons/lucide_icons.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/empty_state.dart';
import '../../../../core/utils/address_utils.dart';
import '../../../../core/widgets/user_avatar.dart';
import '../../data/catch_sort.dart';
import '../../data/league_repository.dart';
import '../../../auth/data/auth_repository.dart';
import '../../../feed/data/feed_repository.dart';
import '../../../feed/data/post_model.dart';
import '../../../feed/presentation/widgets/fullscreen_image_viewer.dart';
import '../../../../core/widgets/app_snack_bar.dart';
import '../../../../core/utils/banned_error_handler.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/slide_to_confirm.dart';
import '../../../../core/widgets/app_action_sheet.dart';
import '../../../../core/widgets/menu_item.dart';
import '../../../../core/extensions/theme_extensions.dart';
import '../../../../core/utils/image_downloader.dart';
import '../../../../core/watermark/watermark_spec.dart';
import '../../../my_league/data/my_league_repository.dart';
import '../../../ranking/data/score_cache_invalidation.dart';
import '../../../../core/widgets/app_app_bar.dart';
import '../../../../core/theme/app_icon_size.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/widgets/app_tappable.dart';

// ── 라우터에서 extras로 전달할 args ─────────────────────────
class LeagueParticipantArgs {
  const LeagueParticipantArgs({
    required this.entry,
    required this.rule,
    required this.catchLimit,
    required this.rank,
    this.resultsHidden = false,
  });
  final LeagueRankEntry entry;
  final String rule;
  final int catchLimit;
  final int rank;

  /// 블라인드 리그가 진행중인가(`League.resultsHidden`).
  final bool resultsHidden;
}

/// 조과 메뉴에 '피드에 공유' 를 두는가.
///
/// 블라인드 리그가 진행중이면 내 조과라도 두지 않는다 — 피드는 모두가 보므로
/// 가린 조과가 풀린다. 서버도 막는다(posts_block_hidden_blind_share).
bool canShareCatchToFeed({required bool isMyPost, required bool resultsHidden}) =>
    isMyPost && !resultsHidden;

// ── 참가자 상세 화면 ─────────────────────────────────────────
class LeagueParticipantDetailScreen extends ConsumerWidget {
  const LeagueParticipantDetailScreen({
    super.key,
    required this.leagueId,
    required this.userId,
    required this.entry,
    required this.rule,
    required this.catchLimit,
    required this.rank,
    this.resultsHidden = false,
  });

  final String leagueId;
  final String userId;
  final LeagueRankEntry entry;
  final String rule;
  final int catchLimit;

  /// 블라인드 리그가 진행중인가. 그 동안은 '피드에 공유' 를 두지 않는다.
  final bool resultsHidden;
  final int rank;

  Color _rankColor(bool isDark) {
    if (rank == 1) return AppColors.gold;
    if (rank == 2) return AppColors.silver;
    if (rank == 3) return AppColors.bronze;
    return isDark ? AppColors.textSecondary : AppColors.lightTextSub;
  }

  String get _mainValue {
    if (rule == '마릿수') return '${entry.totalCount}마리';
    if (rule == '무게') {
      return entry.totalLength > 0
          ? '${entry.totalLength.toStringAsFixed(0)}g'
          : '-';
    }
    // 길이 계열: catch_limit=1이면 최대어, 초과면 합산
    if (catchLimit == 1) {
      return entry.bestLength != null
          ? '${entry.bestLength!.toStringAsFixed(1)}cm'
          : '-';
    }
    return entry.totalLength > 0
        ? '${entry.totalLength.toStringAsFixed(1)}cm'
        : '-';
  }

  String get _mainLabel {
    if (rule == '마릿수') return '총 마릿수';
    if (rule == '무게') return catchLimit == 1 ? '최대 무게' : '무게 합산';
    if (catchLimit == 1) return '최대어';
    if (catchLimit == 0) return '전체 합산';
    return '합산($catchLimit마리)';
  }

  // 우측 참고 카드: 합산 대회에서 최대어 단독 수치, 마릿수 대회에서도 표시
  bool get _showBestCard =>
      entry.bestLength != null && (catchLimit > 1 || rule == '마릿수');

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final postsAsync = ref.watch(leagueUserPostsProvider(leagueId, userId));
    final currentUserId = ref.watch(currentUserProvider)?.id;
    final isMyPost = currentUserId != null && currentUserId == userId;

    // 고른 순서로 줄 세운 목록. 서버에 다시 묻지 않고 받아 온 것 안에서만
    // 바꾼다 — 버튼을 눌러도 쿼리가 나가지 않는다. 건수·빈 목록 여부는
    // 순서와 무관하므로 아래에서는 원래 목록을 그대로 쓴다.
    final order = ref.watch(catchSortOrderProvider);
    final sizeKey = sizeKeyRule(rule);
    final sorted = sortCatches(
      postsAsync.valueOrNull ?? const [],
      order,
      sizeKey,
    );

    return Scaffold(
      appBar: AppAppBar(title: '${entry.username}의 조과'),
      body: postsAsync.when(
        data: (posts) => CustomScrollView(
          slivers: [
            // ── 유저 헤더 ──────────────────────────────────
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 20, 16, 8),
                child: Column(
                  children: [
                    Stack(
                      clipBehavior: Clip.none,
                      children: [
                        UserAvatar(
                          username: entry.username,
                          avatarUrl: entry.avatarUrl,
                          radius: 36,
                          isDark: context.isDark,
                        ),
                        Positioned(
                          bottom: -4,
                          right: -4,
                          child: Container(
                            width: 26,
                            height: 26,
                            decoration: BoxDecoration(
                              color: _rankColor(context.isDark),
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: context.isDark ? AppColors.bg : Colors.white,
                                width: 2,
                              ),
                            ),
                            child: Center(
                              child: Text(
                                '$rank',
                                style: AppTextStyles.bodySm.copyWith(fontWeight: FontWeight.w700, color: Colors.white),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          entry.username,
                          style: AppTextStyles.h3.copyWith(fontWeight: FontWeight.w700),
                        ),
                        if (entry.isLunker) ...[
                          const SizedBox(width: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                              color: AppColors.gold,
                              borderRadius: AppRadius.brXs,
                            ),
                            child: Text(
                              '런커',
                              style: AppTextStyles.label.copyWith(color: Colors.black),
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 16),
                    // ── 스탯 ─────────────────────────────
                    // 초록 틴트 + 초록 테두리 블록 3개를 균등분할했었다 —
                    // spec 이 금지한 AI 대시보드 패턴이다. 주인공 숫자
                    // 하나를 크게, 나머지는 작게 비대칭으로 둔다
                    // (stat_block.dart 주석, DESIGN_SYSTEM 7.7).
                    StatBlock(
                      value: _mainValue,
                      label: _mainLabel,
                      emphasis: StatEmphasis.primary,
                    ),
                    const SizedBox(height: AppSpacing.xl),
                    Row(
                      children: [
                        StatBlock(
                          value: '${entry.totalCount}마리',
                          label: '마릿수',
                        ),
                        if (_showBestCard) ...[
                          const SizedBox(width: AppSpacing.huge),
                          StatBlock(
                            value: rule == '무게'
                                ? '${entry.bestLength!.toStringAsFixed(0)}g'
                                : '${entry.bestLength!.toStringAsFixed(1)}cm',
                            label: rule == '무게' ? '최대 무게' : '최대어',
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 20),
                  ],
                ),
              ),
            ),

            // ── 섹션 타이틀 ───────────────────────────────
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                child: Row(children: [
                  Icon(LucideIcons.camera, size: AppIconSize.sm, color: context.accentColor),
                  const SizedBox(width: 6),
                  Text(
                    '등록 조과 (${posts.length}건)',
                    style: AppTextStyles.body.copyWith(fontWeight: FontWeight.w700),
                  ),
                  const Spacer(),
                  // 조과가 하나면 줄 세울 게 없다.
                  if (posts.length > 1)
                    _SortToggle(
                      order: order,
                      sizeKey: sizeKey,
                      onTap: () => ref
                          .read(catchSortOrderProvider.notifier)
                          .state = order == CatchSortOrder.caught
                          ? CatchSortOrder.size
                          : CatchSortOrder.caught,
                    ),
                ]),
              ),
            ),

            // ── 조과 목록 ─────────────────────────────────
            if (posts.isEmpty)
              SliverFillRemaining(
                child: EmptyState(
                  message: '등록된 조과가 없습니다',
                  subColor: context.isDark
                      ? AppColors.textSecondary
                      : AppColors.lightTextSub,
                ),
              )
            else
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 40),
                sliver: SliverList(
                  delegate: SliverChildBuilderDelegate(
                    (context, index) {
                      final post = sorted[index];

                      void showActions() {
                        final isDark = context.isDark;
                        final accent = context.accentColor;

                        showAppActionSheet(
                          context,
                          items: [
                            AppMenuItem(
                              icon: LucideIcons.pencil,
                              label: '수정하기',
                              onTap: () {
                                Navigator.pop(context);
                                showModalBottomSheet(
                                  context: context,
                                  isScrollControlled: true,
                                  backgroundColor: isDark ? AppColors.surface1 : AppColors.lightSurface,
                                  shape: const RoundedRectangleBorder(
                                    borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.lg)),
                                  ),
                                  builder: (_) => _CatchMemoEditSheet(
                                    post: post,
                                    isDark: isDark,
                                    accent: accent,
                                    onSaved: () {
                                      ref.invalidate(leagueUserPostsProvider(leagueId, userId));
                                      ref.invalidate(leagueRankingProvider(leagueId));
                                      ref.invalidate(feedPostsProvider);
                                    },
                                  ),
                                );
                              },
                            ),
                            if (canShareCatchToFeed(
                                isMyPost: isMyPost,
                                resultsHidden: resultsHidden))
                            AppMenuItem(
                              icon: LucideIcons.share2,
                              label: '피드에 공유',
                              onTap: () async {
                                Navigator.pop(context);
                                try {
                                  await ref.read(feedRepositoryProvider).sharePostToFeed(post);
                                  ref.invalidate(feedPostsProvider);
                                  if (context.mounted) AppSnackBar.success(context, '내 피드에 공유되었습니다.');
                                } catch (e) {
                                  if (context.mounted) AppSnackBar.error(context, actionErrorText(e, failed: '공유하지 못했어요.'));
                                }
                              },
                            ),
                            AppMenuItem(
                              icon: LucideIcons.download,
                              label: '사진 저장',
                              onTap: () async {
                                Navigator.pop(context);
                                try {
                                  final league = await ref.read(
                                      leagueDetailProvider(leagueId).future);
                                  await downloadImageToGallery(
                                    post.imageUrl,
                                    watermark: watermarkSpecFor(
                                      length: post.length,
                                      weight: post.weight,
                                      weightRule: rule == '무게',
                                      verified: leagueCatchVerifiedMark(
                                        reviewStatus: post.reviewStatus,
                                        leagueStatus: league.status,
                                      ),
                                      capturedAt: post.capturedAt,
                                      createdAt: post.createdAt,
                                      leagueTitle: league.title,
                                      // 이 메뉴는 내 조과에만 뜬다 — 이 참가자가 나다.
                                      userKey: entry.userKey,
                                    ),
                                  );
                                  if (context.mounted) AppSnackBar.success(context, '갤러리에 저장되었습니다');
                                } catch (e) {
                                  if (context.mounted) AppSnackBar.error(context, actionErrorText(e, failed: '저장하지 못했어요.'));
                                }
                              },
                            ),
                            const AppMenuDivider(),
                            AppMenuItem(
                              icon: LucideIcons.trash2,
                              label: '삭제',
                              destructive: true,
                              onTap: () async {
                                Navigator.pop(context);
                                await showDeleteConfirmSheet(
                                  context,
                                  title: '조과 삭제',
                                  content: '이 조과를 삭제하시겠습니까?\n삭제된 조과는 복구할 수 없습니다.',
                                  onConfirmed: () async {
                                    try {
                                      await ref.read(feedRepositoryProvider).deletePost(post.id);
                                      ref.invalidate(leagueUserPostsProvider(leagueId, userId));
                                      ref.invalidate(leagueRankingProvider(leagueId));
                                      ref.invalidate(feedPostsProvider);
                                      ref.invalidate(mySeasonStatsProvider);
                                      invalidateScoreCaches(ref);
                                    } catch (e) {
                                      if (context.mounted) AppSnackBar.error(context, actionErrorText(e, failed: '삭제하지 못했어요.'));
                                    }
                                  },
                                );
                              },
                            ),
                          ],
                        );
                      }

                      return _CatchCard(
                        post: post,
                        isDark: context.isDark,
                        accent: context.accentColor,
                        isMyPost: isMyPost,
                        onMoreTap: isMyPost ? showActions : null,
                      );
                    },
                    childCount: posts.length,
                  ),
                ),
              ),
          ],
        ),
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => _loadError(context, e, '조과'),
      ),
    );
  }
}

// ── 정렬 토글 ─────────────────────────────────────────────
//
// 이 화면에서만 쓰므로 공용 위젯으로 올리지 않는다. 다른 목록에도
// 필요해지면 그때 `core/widgets` 로 옮긴다.
class _SortToggle extends StatelessWidget {
  const _SortToggle({
    required this.order,
    required this.sizeKey,
    required this.onTap,
  });

  final CatchSortOrder order;
  final CatchSizeKey sizeKey;
  final VoidCallback onTap;

  /// 지금 무엇으로 줄 세웠는지. 누르면 어떻게 되는지가 아니라 **지금
  /// 보이는 순서**를 적는다 — 버튼 글자가 화면과 어긋나면 안 된다.
  String get _label {
    if (order == CatchSortOrder.caught) return '잡은 순서';
    return sizeKey == CatchSizeKey.weight ? '무거운 순서' : '큰 순서';
  }

  @override
  Widget build(BuildContext context) {
    final isDark = context.isDark;
    final on = order == CatchSortOrder.size;
    final fg = on
        ? context.accentColor
        : (isDark ? AppColors.textSecondary : AppColors.lightTextSub);

    return AppTappable(
      onTap: onTap,
      minHitSize: 0,
      radius: AppRadius.brPill,
      child: Semantics(
        button: true,
        label: '정렬: $_label. 눌러서 바꾸기',
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: isDark ? AppColors.surface2 : AppColors.lightSurface,
            borderRadius: AppRadius.brPill,
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.md, vertical: AppSpacing.xs),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(LucideIcons.arrowUpDown, size: AppIconSize.xs, color: fg),
                const SizedBox(width: AppSpacing.xs),
                Text(
                  _label,
                  style: AppTextStyles.bodySm.copyWith(
                    color: fg,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ── 조과 카드 ─────────────────────────────────────────────
class _CatchCard extends StatelessWidget {
  const _CatchCard({
    required this.post,
    required this.isDark,
    required this.accent,
    this.isMyPost = false,
    this.onMoreTap,
  });
  final Post post;
  final bool isDark;
  final Color accent;
  final bool isMyPost;
  final VoidCallback? onMoreTap;

  @override
  Widget build(BuildContext context) {
    final divColor = isDark ? AppColors.surface3 : AppColors.lightDivider;
    final sub = isDark ? AppColors.textSecondary : AppColors.lightTextSub;

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: AppCard(
        padding: EdgeInsets.zero,
        radius: 14,
        borderColor: divColor,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // ── 사진 ───────────────────────────────────
            Stack(
              children: [
                AppTappable(
                  onTap: post.imageUrl.isEmpty
                  ? null
                  : () => FullscreenImageViewer.open(
                            context,
                            urls: [post.imageUrl],
                            initialIndex: 0,
                          ),
                  child: ClipRRect(
                    borderRadius: const BorderRadius.vertical(top: Radius.circular(AppRadius.md)),
                    child: AspectRatio(
                      aspectRatio: (post.aspectRatio ?? (4 / 3)).clamp(0.8, 1.91),
                      child: CachedNetworkImage(
                        imageUrl: post.imageUrl,
                        fit: BoxFit.cover,
                        errorWidget: (_, __, ___) => Container(
                          color: isDark ? AppColors.surface2 : AppColors.lightDivider,
                          child: const Center(
                            child: Icon(LucideIcons.imageOff, color: Colors.grey),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                if (isMyPost && post.reviewStatus == 'held')
                  Positioned(
                    top: 10, left: 10,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        color: AppColors.dangerSolid.withValues(alpha: 0.88),
                        borderRadius: AppRadius.brXs,
                      ),
                      child: Text('보류',
                          style: AppTextStyles.bodySm.copyWith(color: Colors.white, fontWeight: FontWeight.w700)),
                    ),
                  )
                else if (isMyPost && post.reviewStatus == 'rejected')
                  Positioned(
                    top: 10, left: 10,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        color: AppColors.dangerSolid.withValues(alpha: 0.88),
                        borderRadius: AppRadius.brXs,
                      ),
                      child: Text('거부',
                          style: AppTextStyles.bodySm.copyWith(color: Colors.white, fontWeight: FontWeight.w700)),
                    ),
                  ),
                // ── ... 메뉴 버튼 ──
                if (isMyPost)
                  Positioned(
                    top: 8, right: 8,
                    child: AppTappable(
                      onTap: onMoreTap,
                      child: Container(
                        width: 32, height: 32,
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.55),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(LucideIcons.moreHorizontal, color: Colors.white, size: AppIconSize.md),
                      ),
                    ),
                  ),
              ],
            ),
            // ── 조과 정보 ──────────────────────────────
            Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(children: [
                        if (post.isLunker) ...[
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                            decoration: BoxDecoration(color: AppColors.gold, borderRadius: AppRadius.brXs),
                            child: Text('런커',
                                style: AppTextStyles.label.copyWith(color: Colors.black)),
                          ),
                        ],
                        if (post.reviewStatus == 'approved') ...[
                          const SizedBox(width: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                            decoration: BoxDecoration(
                              color: AppColors.success.withValues(alpha: 0.12),
                              borderRadius: AppRadius.brXs,
                            ),
                            child: Row(mainAxisSize: MainAxisSize.min, children: [
                              Icon(LucideIcons.badgeCheck, size: AppIconSize.xs, color: AppColors.success),
                              const SizedBox(width: 3),
                              Text('인증',
                                  style: AppTextStyles.label.copyWith(color: AppColors.success)),
                            ]),
                          ),
                        ] else if (post.reviewStatus == 'rejected') ...[
                          const SizedBox(width: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                            decoration: BoxDecoration(
                              color: AppColors.danger.withValues(alpha: 0.12),
                              borderRadius: AppRadius.brXs,
                            ),
                            child: Row(mainAxisSize: MainAxisSize.min, children: [
                              Icon(LucideIcons.shieldOff, size: AppIconSize.xs, color: AppColors.danger),
                              const SizedBox(width: 3),
                              Text('거부',
                                  style: AppTextStyles.label.copyWith(color: AppColors.danger)),
                            ]),
                          ),
                        ],
                      ]),
                      Text(DateFormat('MM.dd HH:mm').format(post.createdAt.toLocal()),
                          style: AppTextStyles.bodySm.copyWith(color: sub)),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Wrap(spacing: 14, runSpacing: 4, children: [
                    if (post.length != null)
                      _MeasureStat(icon: LucideIcons.ruler, value: '${post.length!.toStringAsFixed(1)}cm', sub: sub),
                    if (post.weight != null)
                      _MeasureStat(icon: LucideIcons.scale, value: '${post.weight!.toStringAsFixed(0)}g', sub: sub),
                    if (post.lureType != null && post.lureType!.isNotEmpty)
                      _MeasureStat(icon: LucideIcons.zap, value: post.lureType!, sub: sub),
                    // 주소 글자가 없으면(주소 서버 실패) 좌표 숫자로 보여 준다.
                    if (catchPlaceText(post.location, post.lat, post.lng)
                        case final place?)
                      _MeasureStat(
                          icon: LucideIcons.mapPin, value: place, sub: sub),
                    // 호스트가 수치를 고친 건은 참가자에게도 그 사실을 알린다.
                    // (원래 값까지 보여주면 분쟁 소지가 있어 '수정됨' 표시만 한다)
                    if (post.measureEditedAt != null)
                      _MeasureStat(
                          icon: LucideIcons.pencil, value: '주최자 수정', sub: sub),
                  ]),
                  if (post.caption != null && post.caption!.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Text(post.caption!, style: AppTextStyles.bodySm.copyWith(color: sub, height: 1.4)),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ── 측정 수치 위젯 ────────────────────────────────────────
class _MeasureStat extends StatelessWidget {
  const _MeasureStat(
      {required this.icon, required this.value, required this.sub});
  final IconData icon;
  final String value;
  final Color sub;

  @override
  Widget build(BuildContext context) {
    return Row(mainAxisSize: MainAxisSize.min, children: [
      Icon(icon, size: AppIconSize.xs, color: sub),
      const SizedBox(width: 4),
      Text(value, style: AppTextStyles.bodySm.copyWith(color: sub)),
    ]);
  }
}

// ── 메모 수정 바텀시트 ────────────────────────────────────
class _CatchMemoEditSheet extends ConsumerStatefulWidget {
  const _CatchMemoEditSheet({
    required this.post,
    required this.isDark,
    required this.accent,
    required this.onSaved,
  });
  final Post post;
  final bool isDark;
  final Color accent;
  final VoidCallback onSaved;

  @override
  ConsumerState<_CatchMemoEditSheet> createState() => _CatchMemoEditSheetState();
}

class _CatchMemoEditSheetState extends ConsumerState<_CatchMemoEditSheet> {
  late final TextEditingController _captionCtrl;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _captionCtrl = TextEditingController(text: widget.post.caption ?? '');
  }

  @override
  void dispose() {
    _captionCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    try {
      await ref.read(feedRepositoryProvider).updatePostMeta(
        postId: widget.post.id,
        caption: _captionCtrl.text,
      );
      widget.onSaved();
      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (await handleIfBanned(e)) return;
      if (mounted) AppSnackBar.error(context, actionErrorText(e, failed: '수정하지 못했어요.'));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = widget.isDark;
    final accent = widget.accent;
    final sub = isDark ? AppColors.textSecondary : AppColors.lightTextSub;
    final divColor = isDark ? AppColors.surface3 : AppColors.lightDivider;

    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: Container(
        color: isDark ? AppColors.surface1 : AppColors.lightSurface,
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(children: [
              Text('수정하기', style: AppTextStyles.h3.copyWith(fontWeight: FontWeight.w700, color: isDark ? Colors.white : Colors.black)),
              const Spacer(),
              _saving
                  ? SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: accent))
                  : TextButton(
                      onPressed: _save,
                      child: Text('저장', style: TextStyle(color: accent, fontWeight: FontWeight.w700)),
                    ),
            ]),
            const Divider(height: 24),
            Text('메모', style: AppTextStyles.bodySm.copyWith(fontWeight: FontWeight.w600, color: sub)),
            const SizedBox(height: 8),
            TextField(
              controller: _captionCtrl,
              maxLines: 4,
              autofocus: true,
              style: AppTextStyles.body.copyWith(color: isDark ? Colors.white : Colors.black),
              decoration: InputDecoration(
                hintText: '조과 상황, 사용한 루어 등을 자유롭게 입력하세요',
                hintStyle: AppTextStyles.bodySm.copyWith(color: sub),
                border: OutlineInputBorder(borderRadius: AppRadius.brSm, borderSide: BorderSide(color: divColor)),
                enabledBorder: OutlineInputBorder(borderRadius: AppRadius.brSm, borderSide: BorderSide(color: divColor)),
                focusedBorder: OutlineInputBorder(borderRadius: AppRadius.brSm, borderSide: BorderSide(color: accent)),
                contentPadding: const EdgeInsets.all(12),
              ),
            ),
          ],
        ),
      ),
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
