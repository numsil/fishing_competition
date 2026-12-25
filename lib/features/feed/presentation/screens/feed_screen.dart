import 'package:flutter/material.dart';
import '../../../../core/theme/app_text_styles.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons/lucide_icons.dart';
import '../../../../core/router/app_router.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_icon_size.dart';
import '../../../../core/utils/overlay_panel_height.dart';
import '../../../../core/theme/app_radius.dart';
import '../../../profile/data/profile_repository.dart';
import '../../../../core/widgets/user_avatar.dart';
import '../../../../core/widgets/app_tappable.dart';
import '../../../auth/data/auth_repository.dart';
import '../../data/feed_repository.dart';
import '../../data/post_model.dart';
import '../../../follow/data/follow_repository.dart';
import 'dart:async';
import 'dart:math';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/extensions/theme_extensions.dart';
import '../../../dm/data/dm_repository.dart';
import '../../../ads/data/ad_model.dart';
import '../../../ads/data/ad_repository.dart';
import '../../../ads/presentation/widgets/ad_card.dart';
import '../utils/feed_search_utils.dart';
import '../widgets/post_card.dart';
import '../widgets/feed_brand_logo.dart';
import '../../../../core/presentation/widgets/winter_snowfall.dart';
import '../../../../core/utils/winter_season.dart';
import '../providers/feed_tab_provider.dart';
import '../../../marketplace/presentation/screens/marketplace_screen.dart';
import '../../../marketplace/presentation/screens/marketplace_upload_screen.dart';
import '../../../notifications/data/notification_repository.dart';

class FeedScreen extends ConsumerStatefulWidget {
  const FeedScreen({super.key});

  @override
  ConsumerState<FeedScreen> createState() => _FeedScreenState();
}

class _FeedScreenState extends ConsumerState<FeedScreen> with SingleTickerProviderStateMixin {
  late final TabController _tabController;
  String _searchQuery = '';
  late final TextEditingController _searchCtrl;
  // 검색칸을 탭했는데 아직 아무것도 안 쳤으면 팔로잉을 깔아 준다.
  final _searchFocus = FocusNode();

  /// 팔로잉 목록을 검색칸 바로 아래에 띄우기 위한 연결과 제어기.
  ///
  /// 예전에는 피드 전체를 목록으로 갈아끼웠다(SliverFillRemaining). 칸을
  /// 탭하기만 해도 보던 글이 사라져, 취소하려면 다시 바깥을 눌러야 했다.
  /// 지금은 글 위로 떠오르므로 뒤가 그대로 보이고, 아무 데나 누르면 닫힌다.
  final _followLink = LayerLink();
  /// 검색칸의 실제 위치를 재려고 둔다 — 패널이 키보드 밑으로 들어가지
  /// 않게 '칸 아래부터 키보드 위까지' 를 계산한다.
  final _fieldKey = GlobalKey();
  final _followPanel = OverlayPortalController();

  /// 사람 찾기에 실제로 쓰는 검색어. 입력칸(`_searchQuery`)과 따로 두는
  /// 이유는 디바운스다 — 한 글자마다 서버에 묻지 않는다.
  String _userQuery = '';

  /// '맨 위로' 버튼을 띄울 때인가.
  bool _showToTop = false;
  Timer? _userSearchDebounce;
  late final ScrollController _scrollCtrl;

  /// 패널을 띄울 때인가 — 검색칸에 들어와 있으면 늘.
  ///
  /// 비어 있으면 팔로잉을, 치고 있으면 가입자 검색 결과를 보여 준다.
  bool get _showFollowingPicker => _searchFocus.hasFocus;

  // 영상 게시물용 GlobalKey 저장소 (post.id → key). 스크롤 종료 시
  // 가까운 영상 카드를 viewport 상단에 정렬하기 위해 사용.
  final Map<String, GlobalKey> _videoPostKeys = {};
  bool _isSnapping = false;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _tabController.addListener(_onTabChanged);
    _searchCtrl = TextEditingController();
    _searchFocus.addListener(() {
      _syncFollowPanel();
      setState(() {});
    });
    _scrollCtrl = ScrollController()..addListener(_onScroll);
  }

  // 탭 전환 시 키보드 닫기 + 검색어 초기화 (탭마다 검색이 따로 남지 않게)
  void _onTabChanged() {
    if (_tabController.indexIsChanging) {
      FocusManager.instance.primaryFocus?.unfocus();
      if (_searchQuery.isNotEmpty) _onSearchClear();
    }
    // 현재 탭을 공유 상태에 반영 (하단 홈 버튼 토글과 동기화)
    if (ref.read(feedSubTabProvider) != _tabController.index) {
      ref.read(feedSubTabProvider.notifier).state = _tabController.index;
    }
  }

  @override
  void dispose() {
    _tabController.dispose();
    _searchCtrl.dispose();
    _searchFocus.dispose();
    _userSearchDebounce?.cancel();
    _scrollCtrl
      ..removeListener(_onScroll)
      ..dispose();
    super.dispose();
  }

  void _onScroll() {
    if (!_scrollCtrl.hasClients) return;
    final pos = _scrollCtrl.position;

    // 한 화면쯤 내려가면 '맨 위로' 를 띄운다. 검색칸이 최상단 항목이라
    // 조금만 내려도 사라지는데, 다시 보려면 그만큼 손으로 쓸어 올려야
    // 했다. 임계값을 넘을 때만 setState 한다 — 매 프레임 다시 그리면
    // 스크롤이 버벅인다.
    final show = pos.pixels > 600;
    if (show != _showToTop) setState(() => _showToTop = show);

    if (_searchQuery.isNotEmpty) return;
    if (pos.pixels >= pos.maxScrollExtent - 300) {
      ref.read(feedPostsProvider.notifier).loadMore();
    }
  }

  /// 검색칸이 보이는 맨 위까지 되돌아간다.
  void _scrollToTop() {
    if (!_scrollCtrl.hasClients) return;
    _scrollCtrl.animateTo(
      0,
      duration: const Duration(milliseconds: 320),
      curve: Curves.easeOutCubic,
    );
  }

  /// 게시물 사이에 광고를 minGap~maxGap 인터벌로 결정적 삽입.
  /// - post.id 해시 기반으로 다음 광고 위치 산정 → 같은 입력엔 같은 결과
  /// - 광고가 부족하면 라운드로빈 (활성 광고 1개라도 있으면 채움)
  List<Object> _interleaveAds(
    List<Post> posts,
    List<AdFeed> ads, {
    required int minGap,
    required int maxGap,
  }) {
    if (ads.isEmpty || posts.isEmpty) return List<Object>.from(posts);
    final lo = minGap > 0 ? minGap : 5;
    final hi = maxGap >= lo ? maxGap : lo;
    final range = hi - lo + 1;
    final result = <Object>[];
    int adIdx = 0;
    int sinceLastAd = 0;
    int nextAdAt = lo + (posts.first.id.hashCode.abs() % range);
    for (int i = 0; i < posts.length; i++) {
      result.add(posts[i]);
      sinceLastAd++;
      if (sinceLastAd >= nextAdAt) {
        result.add(ads[adIdx % ads.length]);
        adIdx++;
        sinceLastAd = 0;
        nextAdAt = lo + (posts[i].id.hashCode.abs() % range);
      }
    }
    return result;
  }

  bool _onScrollNotification(ScrollNotification notif) {
    // 자식(중첩) 스크롤의 알림은 무시하고 최상위 세로 스크롤만 처리
    if (notif.depth != 0) return false;
    if (notif.metrics.axis != Axis.vertical) return false;
    if (notif is ScrollEndNotification) {
      if (_isSnapping) {
        _isSnapping = false;
        return false;
      }
      _maybeSnapToVideo();
    }
    return false;
  }

  /// 영상 게시물 중 viewport 상단 근처에 있는 것을 찾아 정렬.
  void _maybeSnapToVideo() {
    if (_searchQuery.isNotEmpty) return;
    if (!_scrollCtrl.hasClients) return;
    if (!mounted) return;

    final scrollableCtx = _scrollCtrl.position.context.notificationContext;
    if (scrollableCtx == null) return;
    final scrollableBox = scrollableCtx.findRenderObject() as RenderBox?;
    if (scrollableBox == null || !scrollableBox.attached) return;

    // 절대 좌표 기준으로 viewport 상단 위치 계산 (ancestor 인자 없이 사용해 안정성 확보)
    final viewportTop = scrollableBox.localToGlobal(Offset.zero).dy;
    final viewportH = _scrollCtrl.position.viewportDimension;

    BuildContext? bestCtx;
    double bestDist = double.infinity;

    for (final key in _videoPostKeys.values) {
      final ctx = key.currentContext;
      if (ctx == null) continue;
      final box = ctx.findRenderObject() as RenderBox?;
      if (box == null || !box.attached) continue;

      final postTop = box.localToGlobal(Offset.zero).dy;
      final dy = postTop - viewportTop;
      // 카드 상단이 화면 위로 자기 높이 이상 벗어났거나, 화면 절반 아래로
      // 내려가 있으면 후보 제외.
      if (dy < -box.size.height) continue;
      if (dy > viewportH * 0.5) continue;

      final dist = dy.abs();
      if (dist < bestDist) {
        bestDist = dist;
        bestCtx = ctx;
      }
    }

    if (bestCtx == null) return;
    if (bestDist < 8) return; // 이미 정렬돼 있으면 스킵

    _isSnapping = true;
    Scrollable.ensureVisible(
      bestCtx,
      alignment: 0.0,
      duration: const Duration(milliseconds: 280),
      curve: Curves.easeOutCubic,
    ).whenComplete(() {
      if (mounted) _isSnapping = false;
    });
  }

  /// 떠 있어야 할 때만 떠 있게 맞춘다. 조건은 [_showFollowingPicker] 하나다.
  void _syncFollowPanel() {
    if (_showFollowingPicker) {
      _followPanel.show();
    } else {
      _followPanel.hide();
    }
  }

  void _onSearchChanged(String value) {
    setState(() {
      _searchQuery = value;
    });
    _syncFollowPanel();
    // 한 글자마다 서버에 묻지 않는다. 타이핑이 멎으면 그때 찾는다.
    _userSearchDebounce?.cancel();
    final q = value.trim();
    if (q.isEmpty) {
      setState(() => _userQuery = '');
      return;
    }
    _userSearchDebounce = Timer(const Duration(milliseconds: 300), () {
      if (mounted) setState(() => _userQuery = q);
    });
  }

  void _onSearchClear() {
    _searchCtrl.clear();
    setState(() {
      _searchQuery = '';
    });
    _syncFollowPanel();
  }

  // 피드/중고거래 상단 검색 입력 바 (그 자리에서 바로 입력)
  // [trailing]을 주면 검색창을 줄이고 오른쪽에 버튼을 배치(중고거래 보기 토글 등).
  // [followingOverlay]를 주면 칸 바로 아래에 팔로잉 목록을 띄운다 (피드 탭만).
  Widget _buildSearchBar(BuildContext context,
      {Widget? trailing, bool followingOverlay = false}) {
    final isDark = context.isDark;
    final hint = isDark ? AppColors.textHint : AppColors.lightTextHint;
    final field = Container(
      key: _fieldKey,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        color: isDark ? AppColors.surface1 : AppColors.lightSurface2,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        children: [
          Icon(LucideIcons.search, size: 18, color: hint),
          const SizedBox(width: 8),
          Expanded(
            child: TextField(
              controller: _searchCtrl,
              focusNode: _searchFocus,
              onChanged: _onSearchChanged,
              style: TextStyle(
                  fontSize: 14, color: isDark ? Colors.white : Colors.black),
              decoration: InputDecoration(
                isCollapsed: true,
                filled: false,
                hintText: '검색',
                hintStyle: TextStyle(fontSize: 14, color: hint),
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                contentPadding: const EdgeInsets.symmetric(vertical: 10),
              ),
              textInputAction: TextInputAction.search,
              // 검색을 누르면 패널을 닫는다. 뒤에서 이미 걸러진 피드가
              // 드러난다 — 오버레이는 사람 찾기, 피드는 글 찾기다.
              onSubmitted: (_) => _searchFocus.unfocus(),
            ),
          ),
          if (_searchQuery.isNotEmpty)
            GestureDetector(
              onTap: _onSearchClear,
              child: Icon(LucideIcons.x, size: 16, color: hint),
            ),
        ],
      ),
    );
    final anchored = followingOverlay
        ? CompositedTransformTarget(
            link: _followLink,
            child: OverlayPortal(
              controller: _followPanel,
              overlayChildBuilder: _buildFollowingOverlay,
              child: field,
            ),
          )
        : field;

    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 8),
      child: trailing == null
          ? anchored
          : Row(
              children: [
                Expanded(child: anchored),
                const SizedBox(width: 8),
                trailing,
              ],
            ),
    );
  }

  /// 고른 사람의 프로필로 간다.
  ///
  /// 예전에는 검색어를 그 사람 고유 이름으로 바꿔 피드를 걸렀다. 그런데
  /// 그 사람 글은 프로필에 다 모여 있으므로 한 번 더 거를 이유가 없다.
  void _openProfile(String userId) {
    _searchFocus.unfocus();
    context.push('${AppRoutes.userProfile}/$userId');
  }

  /// 검색칸 아래로 떠오르는 팔로잉 패널.
  ///
  /// 폭은 칸과 같게 직접 맞춘다 (검색바 좌우 패딩 12 × 2). 오버레이는
  /// 화면 전체를 덮으므로 앵커의 폭을 물려받지 않는다.
  Widget _buildFollowingOverlay(BuildContext context) {
    final isDark = context.isDark;
    final screen = MediaQuery.of(context).size;
    final width = screen.width - 24;
    final maxH = panelMaxHeight(context, _fieldKey);

    return Stack(
      children: [
        Positioned.fill(
          // 버튼이 아니라 '여기 말고 다른 곳을 건드렸다' 는 신호를 받는
          // 자리라 AppTappable 의 최소 히트영역·눌림 축소가 맞지 않는다.
          // 누르는 순간이 아니라 뗄 때 닫는다 — 손이 닿자마자 닫으면
          // 목록을 끌어내리려는 손짓에서 패널이 먼저 사라진다.
          //
          // opaque 인 이유: translucent 면 패널 바깥을 끄는 손짓이 뒤의
          // 피드로 새어 피드가 스크롤되고, 그 스크롤이 키보드를 닫아
          // (keyboardDismissBehavior.onDrag) 포커스가 풀리며 패널까지
          // 사라진다. '끌면 그냥 꺼진다' 의 정체다.
          // 제스처 예외: 패널 바깥을 눌러 닫는 배리어.
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTapUp: (_) => _searchFocus.unfocus(),
          ),
        ),
        CompositedTransformFollower(
          link: _followLink,
          targetAnchor: Alignment.bottomLeft,
          followerAnchor: Alignment.topLeft,
          offset: const Offset(0, 8),
          child: SizedBox(
            width: width,
            child: Material(
              elevation: 8,
              borderRadius: AppRadius.brMd,
              color: isDark ? AppColors.surface1 : AppColors.lightSurface,
              clipBehavior: Clip.antiAlias,
              child: ConstrainedBox(
                // 키보드가 올라와 있어도 뒤의 피드가 보일 만큼만 차지한다.
                constraints: BoxConstraints(maxHeight: maxH),
                // 패널의 스크롤 알림이 피드까지 올라가지 않게 막는다.
                //
                // OverlayPortal 의 자식은 렌더 트리에서는 따로 그려지지만
                // **엘리먼트 트리에서는 그대로 자식**이다. 그래서 패널
                // 목록을 끌면 그 ScrollUpdateNotification 이 아래 피드의
                // CustomScrollView 까지 올라가고, 피드는
                // keyboardDismissBehavior.onDrag 라 '사용자가 피드를 끌었다'
                // 로 보고 키보드를 닫는다. 포커스가 풀리면 패널도 닫힌다 —
                // '끌면 바로 꺼진다' 의 정체다.
                child: NotificationListener<ScrollNotification>(
                  onNotification: (_) => true,
                    child: _searchQuery.trim().isEmpty
                      // 아무것도 안 쳤으면 팔로잉을 깔아 준다.
                      ? _FollowingSearchPicker(onPick: _openProfile)
                      // 치고 있으면 낙스타 가입자를 찾는다.
                      : _UserSearchPicker(
                          query: _userQuery,
                          typing: _userQuery != _searchQuery.trim(),
                          onPick: _openProfile,
                        ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  // 중고거래 카드(그리드)/리스트 보기 토글 — 검색창 옆에 배치
  Widget _marketplaceViewToggle() {
    final isDark = context.isDark;
    final isList = ref.watch(marketplaceListViewProvider);
    final track = isDark ? AppColors.surface1 : AppColors.lightSurface2;
    final activeBg = isDark ? AppColors.surface2 : AppColors.lightSurface;
    final activeFg = isDark ? Colors.white : Colors.black;
    final inactiveFg = isDark ? AppColors.textSecondary : AppColors.lightTextSub;

    Widget btn(IconData icon, bool listMode) {
      final selected = isList == listMode;
      return GestureDetector(
        onTap: () =>
            ref.read(marketplaceListViewProvider.notifier).state = listMode,
        child: Container(
          width: 38,
          height: 34,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: selected ? activeBg : Colors.transparent,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Icon(icon, size: 18, color: selected ? activeFg : inactiveFg),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: track,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          btn(LucideIcons.layoutGrid, false), // 카드(그리드)
          btn(LucideIcons.list, true), // 리스트
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = context.isDark;
    final accent = context.accentColor;
    // 하단 홈 버튼이 하위 탭을 토글하면 TabController도 따라 전환
    ref.listen<int>(feedSubTabProvider, (prev, next) {
      if (mounted && _tabController.index != next) {
        _tabController.animateTo(next);
      }
    });
    return Scaffold(
      appBar: _FeedAppBar(
        isDark: isDark,
        accent: accent,
        tabController: _tabController,
      ),
      body: TabBarView(
        controller: _tabController,
        physics: const NeverScrollableScrollPhysics(),
        children: [
          // 탭 1: 조과 피드 — 검색바는 최상단 스크롤 항목(아래로 스크롤하면 사라짐)
          Stack(children: [
          RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(feedPostsProvider);
          ref.invalidate(myFollowingsForFeedProvider);
        },
        child: NotificationListener<ScrollNotification>(
        onNotification: _onScrollNotification,
        child: CustomScrollView(
          controller: _scrollCtrl,
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          slivers: [
            // 검색바: 피드 최상단에만 (스크롤하면 함께 사라짐)
            SliverToBoxAdapter(
                child: _buildSearchBar(context, followingOverlay: true)),
            ...ref.watch(feedPostsProvider).when(
              data: (posts) {
                final filtered = filterPosts(posts, _searchQuery);
                final showLoadMore = _searchQuery.isEmpty &&
                    ref.read(feedPostsProvider.notifier).hasMore &&
                    posts.isNotEmpty;

                // 검색 중이 아닐 때만 광고 인터리브
                final rawAds = _searchQuery.isNotEmpty
                    ? const <AdFeed>[]
                    : (ref.watch(activeFeedAdsProvider).valueOrNull ?? const []);
                // 유저×날짜 시드로 셔플 → 사용자별로 광고 노출 분포 균등화.
                // 같은 사용자가 같은 날 안에선 순서 일정 (스크롤 안정성).
                final myId =
                    ref.watch(currentUserProvider.select((u) => u?.id)) ?? 'anon';
                final today = DateTime.now().toUtc();
                final dayKey = '${today.year}-${today.month}-${today.day}';
                final seed = ('$myId|$dayKey').hashCode;
                final ads = List<AdFeed>.from(rawAds)..shuffle(Random(seed));
                final gap = ref.watch(adGapConfigProvider).valueOrNull ??
                    const AdGapConfig(minGap: 5, maxGap: 7);
                final items = _interleaveAds(
                  filtered,
                  ads,
                  minGap: gap.minGap,
                  maxGap: gap.maxGap,
                );

                return [
                  if (_searchQuery.isNotEmpty)
                    SliverToBoxAdapter(
                      child: _SearchResultBanner(
                        count: filtered.length,
                        isDark: context.isDark,
                      ),
                    ),
                  if (filtered.isEmpty)
                    SliverFillRemaining(
                      child: Center(
                        child: Text(
                          _searchQuery.isEmpty
                              ? '아직 올라온 피드가 없습니다.\n첫 사진을 올려보세요!'
                              : '검색 결과가 없습니다.',
                        ),
                      ),
                    )
                  else
                    SliverList(
                      delegate: SliverChildBuilderDelegate(
                        (context, i) {
                          final item = items[i];
                          if (item is AdFeed) {
                            final slotKey = '${item.id}_$i';
                            return KeyedSubtree(
                              key: ValueKey('ad_$slotKey'),
                              child: AdCard(ad: item, slotKey: slotKey),
                            );
                          }
                          final post = item as Post;
                          final isVideo = post.videoUrl != null;
                          final key = isVideo
                              ? (_videoPostKeys[post.id] ??= GlobalKey())
                              : null;
                          return KeyedSubtree(
                            key: key,
                            child: PostCard(
                              post: post,
                              isDark: context.isDark,
                              accent: context.accentColor,
                            ),
                          );
                        },
                        childCount: items.length,
                      ),
                    ),
                  if (showLoadMore)
                    const SliverToBoxAdapter(
                      child: Padding(
                        padding: EdgeInsets.symmetric(vertical: 16),
                        child: Center(child: CircularProgressIndicator()),
                      ),
                    ),
                ];
              },
              loading: () => [
                const SliverFillRemaining(
                  child: Center(child: CircularProgressIndicator()),
                ),
              ],
              error: (e, st) => [
                SliverFillRemaining(
                  child: Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Text('피드를 불러오지 못했습니다.'),
                        const SizedBox(height: 16),
                        AppButton(
                          label: '다시 시도',
                          fullWidth: false,
                          onPressed: () => ref.invalidate(feedPostsProvider),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
        ),
      ),
      // 검색칸이 보이는 맨 위로. 피드가 길어지면 손으로 한참 쓸어
      // 올려야 검색칸이 나온다.
      if (_showToTop)
        Positioned(
          right: 16,
          bottom: 16,
          child: _ToTopButton(onTap: _scrollToTop, isDark: isDark),
        ),
      ]),
          // 탭 2: 중고거래 — 검색바(축소) + 카드/리스트 보기 토글 상단 고정
          Column(
            children: [
              _buildSearchBar(context, trailing: _marketplaceViewToggle()),
              Expanded(child: MarketplaceScreen(searchQuery: _searchQuery)),
            ],
          ),
        ],
      ),
    );
  }
}

// ── 검색 결과 배너 ─────────────────────────────────────
class _SearchResultBanner extends StatelessWidget {
  const _SearchResultBanner({required this.count, required this.isDark});
  final int count;
  final bool isDark;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      color: isDark ? AppColors.surface1 : AppColors.lightSurface2,
      child: Text(
        '결과 $count개',
        style: TextStyle(
          fontSize: 12,
          color: isDark ? AppColors.textSecondary : AppColors.lightTextSub,
        ),
      ),
    );
  }
}

// ── AppBar ───────────────────────────────────────────────
class _FeedAppBar extends StatelessWidget implements PreferredSizeWidget {
  const _FeedAppBar({
    required this.isDark,
    required this.accent,
    required this.tabController,
  });

  final bool isDark;
  final Color accent;
  final TabController tabController;

  @override
  Size get preferredSize => const Size.fromHeight(44 + 40);

  @override
  Widget build(BuildContext context) {

    // 탭별로 공유/전용 액션 빌더
    Widget unitsBtn() => IconButton(
          onPressed: () => context.push(AppRoutes.units),
          icon: Icon(LucideIcons.ruler,
              color: isDark ? Colors.white : Colors.black, size: 22),
          visualDensity: VisualDensity.compact,
        );

    Widget notiBtn() => Consumer(
          builder: (context, ref, _) {
            final hasUnread =
                ref.watch(hasUnreadNotificationsProvider).valueOrNull ?? false;
            return Stack(
              clipBehavior: Clip.none,
              children: [
                IconButton(
                  onPressed: () => context.push(AppRoutes.notifications),
                  icon: Icon(LucideIcons.bell,
                      color: isDark ? Colors.white : Colors.black, size: 22),
                  visualDensity: VisualDensity.compact,
                ),
                if (hasUnread)
                  Positioned(
                    right: 8,
                    top: 8,
                    child: Container(
                      width: 8,
                      height: 8,
                      decoration: const BoxDecoration(
                        color: AppColors.danger,
                        shape: BoxShape.circle,
                      ),
                    ),
                  ),
              ],
            );
          },
        );

    Widget dmBtn() => Consumer(
          builder: (context, ref, _) {
            final hasUnread =
                ref.watch(hasUnreadDmsProvider).valueOrNull ?? false;
            return Stack(
              clipBehavior: Clip.none,
              children: [
                IconButton(
                  onPressed: () => context.push(AppRoutes.dm),
                  icon: Icon(LucideIcons.send,
                      color: isDark ? Colors.white : Colors.black, size: 22),
                  visualDensity: VisualDensity.compact,
                ),
                if (hasUnread)
                  Positioned(
                    right: 8,
                    top: 8,
                    child: Container(
                      width: 8,
                      height: 8,
                      decoration: const BoxDecoration(
                        color: AppColors.danger,
                        shape: BoxShape.circle,
                      ),
                    ),
                  ),
              ],
            );
          },
        );

    Widget plusBtn(VoidCallback onTap) => GestureDetector(
          onTap: onTap,
          child: Container(
            width: 30,
            height: 30,
            margin: const EdgeInsets.only(left: 4, right: 12),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: accent,
              borderRadius: BorderRadius.circular(9),
            ),
            child: Icon(
              LucideIcons.plus,
              color: isDark ? Colors.black : Colors.white,
              size: 18,
            ),
          ),
        );

    return AppBar(
      toolbarHeight: 44,
      backgroundColor: isDark ? AppColors.bg : Colors.white,
      elevation: 0,
      scrolledUnderElevation: 0,
      // 12~2월에는 맨 위에 눈이 천천히 내린다(겨울 장식).
      flexibleSpace: WinterSeason.isOn() ? const WinterSnowfall() : null,
      bottom: TabBar(
        controller: tabController,
        tabs: const [
          Tab(text: '피드'),
          Tab(text: '중고거래'),
        ],
      ),
      titleSpacing: 12,
      title: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const FeedBrandLogo(),
          notiBtn(),
        ],
      ),
      actions: [
        ListenableBuilder(
          listenable: tabController,
          builder: (context, _) {
            final isMarket = tabController.index == 1;
            return Row(
              mainAxisSize: MainAxisSize.min,
              children: isMarket
                  // 중고거래: DM · 등록(+)  (검색은 탭 상단 바)
                  ? [
                      dmBtn(),
                      plusBtn(() => Navigator.push(
                            context,
                            MaterialPageRoute(
                                builder: (_) => const MarketplaceUploadScreen()),
                          )),
                    ]
                  // 조과: 자 · DM · 글쓰기(+)  (검색은 피드 상단 바, 알림은 로고 옆)
                  : [
                      unitsBtn(),
                      dmBtn(),
                      plusBtn(() => context.push(AppRoutes.upload)),
                    ],
            );
          },
        ),
      ],
    );
  }
}



/// 검색칸이 있는 맨 위로 되돌아가는 동그란 버튼.
///
/// 검색칸은 피드의 **최상단 항목**이라 조금만 내려도 사라진다. 다시
/// 검색하려면 그만큼 손으로 쓸어 올려야 했다.
///
/// 하단 네비(+ LIVE 바) 위에 뜨므로 작게, 오른쪽 아래에 둔다 — 글을
/// 읽는 자리를 가리지 않게.
class _ToTopButton extends StatelessWidget {
  const _ToTopButton({required this.onTap, required this.isDark});

  final VoidCallback onTap;
  final bool isDark;

  @override
  Widget build(BuildContext context) {
    return AppTappable(
      onTap: onTap,
      minHitSize: 0,
      child: Container(
        width: 44,
        height: 44,
        decoration: BoxDecoration(
          color: isDark ? AppColors.surface2 : AppColors.lightSurface,
          shape: BoxShape.circle,
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: isDark ? 0.5 : 0.18),
              blurRadius: 12,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Icon(
          LucideIcons.arrowUp,
          size: AppIconSize.md,
          color: isDark ? AppColors.textPrimary : AppColors.lightText,
        ),
      ),
    );
  }
}

/// 친 글자로 낙스타 가입자를 찾아 보여 주는 패널.
///
/// 예전 피드 검색은 **이미 받아 온 게시물 안에서만** 찾았다. 그래서 아직
/// 글이 없거나 내가 불러온 범위 밖인 사람은 아무리 쳐도 안 나왔다.
/// 여기서는 서버에 물어 가입자 전체에서 찾는다.
///
/// 고르면 그 사람 **프로필**로 간다. 그 사람 글은 프로필에 다 모여 있으니
/// 피드를 한 번 더 거를 이유가 없다.
class _UserSearchPicker extends ConsumerWidget {
  const _UserSearchPicker({
    required this.query,
    required this.typing,
    required this.onPick,
  });

  /// 서버에 실제로 물을 검색어 (디바운스를 거친 값).
  final String query;

  /// 아직 타이핑 중인가 — 결과가 한 박자 늦게 온다는 표시.
  final bool typing;

  final ValueChanged<String> onPick;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isDark = context.isDark;
    final sub = isDark ? AppColors.textSecondary : AppColors.lightTextSub;

    Widget note(String msg) => Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
          child: Text(msg,
              textAlign: TextAlign.center,
              style: AppTextStyles.bodySm.copyWith(color: sub)),
        );

    const spinner = Padding(
      padding: EdgeInsets.symmetric(vertical: 24),
      child: Center(
        child: SizedBox(
          width: 20,
          height: 20,
          child: CircularProgressIndicator(strokeWidth: 2),
        ),
      ),
    );

    if (query.isEmpty) return spinner;

    return ref.watch(userSearchProvider(query)).when(
      loading: () => spinner,
      error: (_, __) => note('검색하지 못했어요.\n잠시 뒤 다시 시도해주세요.'),
      data: (list) {
        if (typing) return spinner;
        if (list.isEmpty) {
          return note('그런 이름을 가진 사람이 없어요.\n검색을 누르면 글에서 찾습니다.');
        }
        return ListView.builder(
          shrinkWrap: true,
          physics: const ClampingScrollPhysics(),
          padding: const EdgeInsets.symmetric(vertical: 6),
          itemCount: list.length,
          itemBuilder: (context, i) {
            final u = list[i];
            return AppTappable(
              onTap: () => onPick(u.id),
              child: Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                child: Row(
                  children: [
                    UserAvatar(
                      username: u.username,
                      avatarUrl: (u.avatarUrl?.isNotEmpty ?? false)
                          ? u.avatarUrl
                          : null,
                      radius: 18,
                      isDark: isDark,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(u.username,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppTextStyles.bodySmTight
                                  .copyWith(fontWeight: FontWeight.w700)),
                          if (u.userKey.isNotEmpty)
                            Text('@${u.userKey}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style:
                                    AppTextStyles.label.copyWith(color: sub)),
                        ],
                      ),
                    ),
                    Icon(LucideIcons.chevronRight,
                        size: AppIconSize.sm, color: sub),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }
}

/// 검색칸을 탭했는데 아직 아무것도 안 쳤을 때 까는 팔로잉 목록.
///
/// 보고 싶은 사람 이름을 떠올려 치게 하는 것보다 고르게 하는 편이 빠르다.
/// 고르면 검색어가 그 사람의 고유 이름으로 채워져 그 사람 글만 남는다 —
/// 닉네임으로 채우면 동명이인 글까지 섞인다.
class _FollowingSearchPicker extends ConsumerStatefulWidget {
  const _FollowingSearchPicker({required this.onPick});

  /// 고른 사람의 **유저 id**. 고유 이름이 아니다 — 프로필 경로가 uuid 를
  /// 받는다.
  final ValueChanged<String> onPick;

  @override
  ConsumerState<_FollowingSearchPicker> createState() =>
      _FollowingSearchPickerState();
}

class _FollowingSearchPickerState
    extends ConsumerState<_FollowingSearchPicker> {
  /// 목록이 패널보다 길면 끌어올려 봐야 한다. 스크롤바를 항상 띄워
  /// '여기서 끝이 아니다' 를 보이게 하려면 컨트롤러가 필요하다.
  final _scrollCtrl = ScrollController();

  @override
  void dispose() {
    _scrollCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = context.isDark;
    final sub = isDark ? AppColors.textSecondary : AppColors.lightTextSub;
    final async = ref.watch(myFollowingsForFeedProvider);

    // 패널은 내용만큼만 높아야 한다. Center 를 쓰면 한 줄짜리 안내에도
    // 패널이 최대 높이까지 늘어나 뒤의 피드를 덮는다.
    Widget note(String msg) => Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
          child: Text(msg,
              textAlign: TextAlign.center,
              style: AppTextStyles.bodySm.copyWith(color: sub)),
        );

    return async.when(
      loading: () => const Padding(
        padding: EdgeInsets.symmetric(vertical: 24),
        child: Center(
          child: SizedBox(
            width: 20,
            height: 20,
            child: CircularProgressIndicator(strokeWidth: 2),
          ),
        ),
      ),
      // 못 불러왔다고 검색을 막지는 않는다. 다만 빈 패널을 띄워 두면
      // '눌러도 아무 일이 없다' 로 보이므로 이유를 적는다.
      error: (_, __) => note('팔로잉을 불러오지 못했어요.\n이름으로 검색해보세요.'),
      data: (list) {
        if (list.isEmpty) {
          return note('팔로우한 사람이 없습니다.\n이름을 검색해보세요.');
        }
        return Scrollbar(
          controller: _scrollCtrl,
          thumbVisibility: true,
          child: ListView.builder(
          controller: _scrollCtrl,
          shrinkWrap: true,
          // 패널 안에서 끝까지 끌어내릴 수 있어야 한다. 기본 physics 는
          // 부모가 안 밀리면 그대로 멈춰 '더 없는 줄' 알게 된다.
          physics: const ClampingScrollPhysics(),
          padding: const EdgeInsets.symmetric(vertical: 6),
          itemCount: list.length + 1,
          itemBuilder: (context, i) {
            if (i == 0) {
              return Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                child: Text('팔로잉',
                    style: AppTextStyles.bodySm
                        .copyWith(fontWeight: FontWeight.w700, color: sub)),
              );
            }
            final u = list[i - 1];
            return AppTappable(
              // 프로필 경로는 유저 id 를 받는다. 예전처럼 고유 이름을
              // 넘기면 서버가 uuid 로 읽다가 22P02 로 떨어진다.
              onTap: () => widget.onPick(u.userId),
              child: Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                child: Row(
                  children: [
                    UserAvatar(
                      username: u.username,
                      avatarUrl:
                          (u.avatarUrl?.isNotEmpty ?? false) ? u.avatarUrl : null,
                      radius: 18,
                      isDark: isDark,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(u.username,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppTextStyles.bodySmTight
                                  .copyWith(fontWeight: FontWeight.w700)),
                          if (u.userKey.isNotEmpty)
                            Text('@${u.userKey}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AppTextStyles.label.copyWith(color: sub)),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
          ),
        );
      },
    );
  }
}
