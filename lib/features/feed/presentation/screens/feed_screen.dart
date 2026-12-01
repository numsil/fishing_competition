import 'package:flutter/material.dart';
import '../../../../core/theme/app_text_styles.dart';
import 'package:flutter/services.dart';
import '../../../../core/widgets/app_svg.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons/lucide_icons.dart';
import '../widgets/post_image_carousel.dart';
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
import '../../../../core/widgets/app_snack_bar.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/slide_to_confirm.dart';
import '../../../../core/utils/banned_error_handler.dart';
import '../../../../core/utils/time_ago.dart';
import '../../../../core/widgets/menu_item.dart';
import '../../../../core/widgets/app_action_sheet.dart';
import '../../../../core/extensions/theme_extensions.dart';
import '../../../dm/data/dm_repository.dart';
import '../../../ads/data/ad_model.dart';
import '../../../ads/data/ad_repository.dart';
import '../../../ads/presentation/widgets/ad_card.dart';
import '../utils/feed_search_utils.dart';
import '../providers/feed_tab_provider.dart';
import '../../../report/presentation/widgets/report_reason_sheet.dart';
import '../../../marketplace/presentation/screens/marketplace_screen.dart';
import '../../../marketplace/presentation/screens/marketplace_upload_screen.dart';
import '../../../notifications/data/notification_repository.dart';
import '../../../../core/utils/load_error_text.dart';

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
    final hint = isDark ? const Color(0xFF888888) : const Color(0xFFAAAAAA);
    final field = Container(
      key: _fieldKey,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1C1C1E) : const Color(0xFFF0F0F0),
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
    final track = isDark ? const Color(0xFF1C1C1E) : const Color(0xFFF0F0F0);
    final activeBg = isDark ? const Color(0xFF3A3A3C) : Colors.white;
    final activeFg = isDark ? Colors.white : Colors.black;
    final inactiveFg = isDark ? const Color(0xFF888888) : const Color(0xFF999999);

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
                            child: _InstaPost(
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
      color: isDark ? const Color(0xFF1A1A1A) : const Color(0xFFF5F5F5),
      child: Text(
        '결과 $count개',
        style: TextStyle(
          fontSize: 12,
          color: isDark ? const Color(0xFF8E8E8E) : const Color(0xFF737373),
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
                        color: Colors.red,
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
                        color: Colors.red,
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
          AppSvg(
            'assets/images/nakstar.svg',
            height: 26,
            color: Colors.white,
          ),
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

// ── 인스타그램 스타일 포스트 ──────────────────────────────
class _InstaPost extends ConsumerStatefulWidget {
  const _InstaPost({required this.post, required this.isDark, required this.accent});
  final Post post;
  final bool isDark;
  final Color accent;

  @override
  ConsumerState<_InstaPost> createState() => _InstaPostState();
}

class _InstaPostState extends ConsumerState<_InstaPost> {
  // 댓글 목록 (로컬 상태)
  late List<_Comment> _comments;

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
      builder: (_) => _CommentSheet(
        post: widget.post,
        isDark: widget.isDark,
        accent: widget.accent,
        comments: _comments,
        onCommentAdded: (c) => setState(() => _comments.add(c)),
      ),
    );
  }

  void _openMoreMenu() {
    final currentUserId = ref.read(currentUserProvider)?.id;
    final isOwner =
        currentUserId != null && currentUserId == widget.post.userId;
    final postId = widget.post.id;
    showAppActionSheet(
      context,
      items: [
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

// ── 댓글 시트 ─────────────────────────────────────────
class _CommentSheet extends ConsumerStatefulWidget {
  const _CommentSheet({
    required this.post,
    required this.isDark,
    required this.accent,
    required this.comments,
    required this.onCommentAdded,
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
  final _focusNode = FocusNode();
  late List<_Comment> _localComments;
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
  void _startEditComment(_Comment comment) {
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
  void _showCommentActions(_Comment comment) {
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

  _Comment _commentFromDb(Map<String, dynamic> data, String currentUserId) {
    final usersData = data['users'] as Map?;
    final username = usersData?['username'] as String? ?? '알 수 없음';
    final avatarUrl = usersData?['avatar_url'] as String? ?? '';
    final userKey = usersData?['user_key'] as String? ?? '';
    final userId = data['user_id'] as String? ?? '';
    final createdAt = DateTime.tryParse(data['created_at'] as String? ?? '')?.toLocal() ?? DateTime.now();
    final timeAgo = formatTimeAgo(createdAt);
    return _Comment(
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

  Future<void> _confirmDeleteComment(_Comment comment) async {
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
          _localComments[idx] = _Comment(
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

    final comment = _Comment(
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
    final bg = isDark ? const Color(0xFF1C1C1E) : Colors.white;
    final subColor = isDark ? const Color(0xFF8E8E8E) : const Color(0xFF737373);
    final divColor = isDark ? const Color(0xFF2A2A2A) : const Color(0xFFEEEEEE);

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
                  color: isDark ? const Color(0xFF444444) : const Color(0xFFCCCCCC),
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
                            itemBuilder: (_, i) => _CommentTile(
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
                  color: isDark ? const Color(0xFF2A2A2A) : const Color(0xFFF5F5F5),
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
                  color: isDark ? const Color(0xFF2A2A2A) : const Color(0xFFF5F5F5),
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
              SafeArea(
                top: false,
                child: Padding(
                  padding: EdgeInsets.only(
                    left: 12,
                    right: 12,
                    top: 10,
                    bottom: MediaQuery.of(context).viewInsets.bottom > 0 ? 10 : 12,
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 32, height: 32,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: isDark ? const Color(0xFF2A2A2A) : const Color(0xFFEEEEEE),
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

class _CommentTile extends StatefulWidget {
  const _CommentTile({
    required this.comment,
    required this.isDark,
    required this.accent,
    required this.subColor,
    required this.onReply,
    required this.onLongPress,
  });
  final _Comment comment;
  final bool isDark;
  final Color accent;
  final Color subColor;
  final ValueChanged<String> onReply;
  final VoidCallback onLongPress;

  @override
  State<_CommentTile> createState() => _CommentTileState();
}

class _CommentTileState extends State<_CommentTile> {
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
class _Comment {
  const _Comment({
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
