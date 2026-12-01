import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../../../core/extensions/theme_extensions.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_icon_size.dart';
import '../../../../core/theme/app_radius.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/utils/load_error_text.dart';
import '../../../../core/utils/overlay_panel_height.dart';
import '../../../../core/widgets/app_app_bar.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/app_snack_bar.dart';
import '../../../../core/widgets/app_tappable.dart';
import '../../../../core/widgets/app_text_field.dart';
import '../../../../core/widgets/empty_state.dart';
import '../../../../core/widgets/user_avatar.dart';
import '../../../follow/data/follow_repository.dart';
import '../../data/league_invite_repository.dart';

/// 유저 초대 화면.
///
/// 검색은 버튼이 아니라 칸에 달려 있다. 칸을 탭하면 팔로잉이 바로 깔리고,
/// 글자를 치면 잠깐 뒤 알아서 검색한다. 예전에는 '빈 칸으로 검색 버튼을
/// 눌러야' 팔로잉이 나왔는데, 아무도 하지 않는 동작이라 목록이 없는 것과
/// 같았다.
///
/// 목록은 칸 아래로 떠오르는 오버레이다. 본문에 끼워 넣으면 아래의
/// '보낸 초대'가 한참 밀려 내려간다.
class LeagueInviteScreen extends ConsumerStatefulWidget {
  const LeagueInviteScreen({
    super.key,
    required this.leagueId,
    required this.leagueTitle,
    required this.inviterUsername,
  });

  final String leagueId;
  final String leagueTitle;
  final String inviterUsername;

  @override
  ConsumerState<LeagueInviteScreen> createState() => _LeagueInviteScreenState();
}

class _LeagueInviteScreenState extends ConsumerState<LeagueInviteScreen> {
  final _searchCtrl = TextEditingController();
  final _searchFocus = FocusNode();
  final _link = LayerLink();
  /// 검색칸의 실제 위치를 재려고 둔다 — 패널이 키보드 밑으로 들어가지
  /// 않게 '칸 아래부터 키보드 위까지' 를 계산한다.
  final _fieldKey = GlobalKey();
  final _panel = OverlayPortalController();

  /// 타이핑이 멎기를 기다리는 타이머. 한 글자마다 서버에 묻지 않는다.
  Timer? _debounce;

  String _query = '';
  bool _searching = false;
  bool _inviting = false;
  List<LeagueInviteUserHit> _hits = const [];
  String? _searchError;

  /// 방금 초대한 사람들의 **낙관적 표시**. 서버 목록이 올 때까지만 쓴다.
  ///
  /// 목록을 닫지 않으므로 같은 사람을 두 번 누르기 쉬워서 누른 줄을
  /// 바로 '초대됨' 으로 바꾼다. 다만 이것만 보면 안 된다 — 보낸 초대를
  /// 취소해도 이 집합에는 남아, 검색 목록이 계속 '초대됨' 이었다.
  /// 진짜 기준은 서버의 보낸 초대 목록이고 ([_invitedIds] 참고),
  /// 이 집합은 그 목록이 도착하기 전의 빈틈만 메운다.
  final _invited = <String>{};

  /// 지금 '초대됨' 으로 보여야 할 사람들. build 에서 채운다.
  ///
  /// 오버레이(검색 목록)는 `overlayChildBuilder` 로 그려지는데, 거기서
  /// `ref.watch` 를 부르면 안 된다 — 본 화면이 아니라 오버레이 트리에서
  /// 돌기 때문이다. 그래서 본 build 에서 한 번 계산해 둔다.
  Set<String> _invitedShown = const {};

  /// 서버의 대기중 초대 ∪ 방금 누른 것.
  Set<String> _computeInvited(AsyncValue<List<LeagueInvite>> sent) => {
        for (final inv in sent.valueOrNull ?? const <LeagueInvite>[])
          if (inv.status == 'pending') inv.inviteeId,
        ..._invited,
      };

  @override
  void initState() {
    super.initState();
    _searchFocus.addListener(_onFocusChange);
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _searchFocus.removeListener(_onFocusChange);
    _searchFocus.dispose();
    _searchCtrl.dispose();
    super.dispose();
  }

  void _onFocusChange() {
    if (_searchFocus.hasFocus) {
      _panel.show();
    } else {
      _panel.hide();
    }
  }

  void _onChanged(String raw) {
    final q = raw.trim();
    if (q == _query) return;
    setState(() {
      _query = q;
      _hits = const [];
      _searchError = null;
      // 지운 경우엔 팔로잉으로 돌아가므로 로딩을 보일 필요가 없다.
      _searching = q.isNotEmpty;
    });
    _debounce?.cancel();
    if (q.isEmpty) return;
    _debounce = Timer(const Duration(milliseconds: 300), () => _search(q));
  }

  Future<void> _search(String q) async {
    try {
      final hits = await ref.read(leagueInviteRepositoryProvider).searchUsers(q);
      // 그 사이 더 쳤으면 이 결과는 버린다.
      if (!mounted || q != _query) return;
      setState(() {
        _hits = hits;
        _searching = false;
      });
    } catch (e) {
      if (!mounted || q != _query) return;
      setState(() {
        _searchError = '검색하지 못했어요: $e';
        _searching = false;
      });
    }
  }

  /// 한 명 보내고도 목록을 그대로 둔다.
  ///
  /// 예전에는 보내자마자 패널을 닫고 검색어까지 지웠다. 리그에 부르는
  /// 상대는 보통 여럿이라, 한 명 부를 때마다 칸을 다시 탭하고 다시 쳐야
  /// 했다. 이제 목록은 그대로 있고 방금 부른 사람만 '초대됨' 으로 바뀐다.
  Future<void> _onInvite(LeagueInviteUserHit hit) async {
    setState(() => _inviting = true);
    try {
      await ref.read(leagueInviteRepositoryProvider).inviteUser(
            leagueId: widget.leagueId,
            inviteeId: hit.id,
          );
      ref.invalidate(sentLeagueInvitesProvider(widget.leagueId));
      if (mounted) {
        AppSnackBar.success(context, '@${hit.userKey}님께 초대를 보냈어요');
        setState(() => _invited.add(hit.id));
      }
    } catch (e) {
      if (mounted) AppSnackBar.error(context, _humanizeError(e));
    } finally {
      if (mounted) setState(() => _inviting = false);
    }
  }

  Future<void> _onCancel(LeagueInvite inv) async {
    try {
      await ref.read(leagueInviteRepositoryProvider).cancelInvite(inv.id);
      ref.invalidate(sentLeagueInvitesProvider(widget.leagueId));
      // 낙관적 표시도 같이 거둔다. 안 그러면 서버 목록에서는 사라졌는데
      // 검색 목록은 계속 '초대됨' 이다 — 실수로 부른 사람을 취소해도
      // 다시 부를 수 없었다.
      if (mounted) {
        setState(() => _invited.remove(inv.inviteeId));
        AppSnackBar.info(context, '초대를 취소했어요');
      }
    } catch (e) {
      if (mounted) AppSnackBar.error(context, _humanizeError(e));
    }
  }

  String _humanizeError(Object e) {
    final s = e.toString();
    // PostgrestException 메시지 안에 한글이 들어있으면 그대로 노출
    final m = RegExp(r'message:\s*([^,}]+)').firstMatch(s);
    if (m != null) return m.group(1)!.trim();
    return s;
  }

  @override
  Widget build(BuildContext context) {
    final isDark = context.isDark;
    final sub = isDark ? AppColors.textSecondary : AppColors.lightTextSub;
    final sentAsync = ref.watch(sentLeagueInvitesProvider(widget.leagueId));
    // 검색 목록의 '초대됨' 표시는 서버의 보낸 초대가 기준이다. 취소하면
    // 그 목록에서 빠지므로 표시도 같이 풀린다.
    _invitedShown = _computeInvited(sentAsync);

    return Scaffold(
      appBar: const AppAppBar(title: '유저 초대'),
      body: RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(sentLeagueInvitesProvider(widget.leagueId));
          await ref.read(sentLeagueInvitesProvider(widget.leagueId).future);
        },
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
          children: [
            // 안내
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
              decoration: BoxDecoration(
                color: isDark
                    ? Colors.white.withValues(alpha: 0.05)
                    : Colors.black.withValues(alpha: 0.04),
                borderRadius: AppRadius.brSm,
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(LucideIcons.info, size: AppIconSize.sm, color: sub),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      '검색칸을 누르면 팔로잉 목록이 떠요. 닉네임이나 고유 이름을 쳐도 찾을 수 있어요.\n초대받은 사람은 참가 비밀번호 없이 들어옵니다.',
                      style:
                          AppTextStyles.bodySm.copyWith(color: sub, height: 1.5),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // 검색칸 + 아래로 떠오르는 결과 오버레이
            CompositedTransformTarget(
              link: _link,
              child: OverlayPortal(
                controller: _panel,
                overlayChildBuilder: _buildOverlay,
                child: AppTextField(
                  key: _fieldKey,
                  controller: _searchCtrl,
                  focusNode: _searchFocus,
                  hint: '닉네임 또는 고유 이름',
                  prefixIcon:
                      const Icon(LucideIcons.search, size: AppIconSize.md),
                  textInputAction: TextInputAction.search,
                  onChanged: _onChanged,
                  onSubmitted: (v) {
                    // 엔터는 기다리지 않고 바로 묻는다.
                    _debounce?.cancel();
                    final q = v.trim();
                    if (q.isNotEmpty) _search(q);
                  },
                ),
              ),
            ),
            const SizedBox(height: 28),

            Text(
              '보낸 초대',
              style: AppTextStyles.body.copyWith(
                fontWeight: FontWeight.w700,
                color: isDark ? AppColors.textPrimary : AppColors.lightText,
              ),
            ),
            const SizedBox(height: 8),

            sentAsync.when(
              loading: () => const Padding(
                padding: EdgeInsets.symmetric(vertical: 40),
                child: Center(child: CircularProgressIndicator()),
              ),
              error: (e, _) => Padding(
                padding: const EdgeInsets.symmetric(vertical: 24),
                child: Text(loadErrorText(e, subject: '초대 내역').title,
                    textAlign: TextAlign.center,
                    style:
                        AppTextStyles.bodySm.copyWith(color: AppColors.danger)),
              ),
              data: (list) {
                if (list.isEmpty) {
                  return Padding(
                    padding: const EdgeInsets.symmetric(vertical: 24),
                    child: EmptyState(
                      message: '보낸 초대가 없어요',
                      subColor: sub,
                    ),
                  );
                }
                return Column(
                  children: [
                    for (final inv in list)
                      _SentInviteTile(
                        invite: inv,
                        isDark: isDark,
                        onCancel: () => _onCancel(inv),
                      ),
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  // ──────────────────────────────────────────
  // 검색칸 아래 오버레이
  // ──────────────────────────────────────────
  Widget _buildOverlay(BuildContext context) {
    // 오버레이는 화면 전체를 덮으므로 칸과 같은 폭을 직접 맞춰 준다
    // (본문 좌우 패딩 16 × 2).
    final screen = MediaQuery.of(context).size;
    final width = screen.width - 32;
    final maxH = panelMaxHeight(context, _fieldKey);

    return Stack(
      children: [
        // 바깥을 누르면 닫힌다. 포커스를 놓으면 _onFocusChange 가 닫는다.
        Positioned.fill(
          // 버튼이 아니라 '여기 말고 다른 곳을 건드렸다' 는 신호를 받는
          // 자리라 AppTappable 의 최소 히트영역·눌림 축소가 맞지 않는다.
          // 누르는 순간이 아니라 뗄 때 닫는다 — 손이 닿자마자 닫으면
          // 목록을 끌어내리려는 손짓에서 패널이 먼저 사라진다.
          // 제스처 예외: 패널 바깥을 눌러 닫는 투명 배리어.
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTapUp: (_) => _searchFocus.unfocus(),
          ),
        ),
        CompositedTransformFollower(
          link: _link,
          targetAnchor: Alignment.bottomLeft,
          followerAnchor: Alignment.topLeft,
          offset: const Offset(0, 8),
          child: SizedBox(
            width: width,
            // 패널의 스크롤 알림이 뒤 화면까지 올라가지 않게 막는다.
            // 지금 이 화면 뒤는 keyboardDismissBehavior 가 manual 이라
            // 증상이 없지만, 피드에서는 같은 구조가 키보드를 닫아 패널을
            // 꺼뜨렸다. 구조가 같으면 같이 막아 둔다.
            child: NotificationListener<ScrollNotification>(
              onNotification: (_) => true,
              child: _SuggestionPanel(
              invited: _invitedShown,
              maxHeight: maxH,
              query: _query,
              searching: _searching,
              error: _searchError,
              hits: _hits,
                inviting: _inviting,
                onPick: _onInvite,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// 떠오르는 추천 패널. 입력이 비면 팔로잉, 있으면 검색 결과.
class _SuggestionPanel extends ConsumerStatefulWidget {
  const _SuggestionPanel({
    required this.invited,
    required this.maxHeight,
    required this.query,
    required this.searching,
    required this.error,
    required this.hits,
    required this.inviting,
    required this.onPick,
  });

  /// 이 화면에서 이미 초대한 사람들의 id.
  final Set<String> invited;

  /// 패널이 차지할 수 있는 최대 높이. 고정값(300)이면 다섯 줄에서 끊긴다.
  final double maxHeight;
  final String query;
  final bool searching;
  final String? error;
  final List<LeagueInviteUserHit> hits;
  final bool inviting;
  final void Function(LeagueInviteUserHit) onPick;

  @override
  ConsumerState<_SuggestionPanel> createState() => _SuggestionPanelState();
}

class _SuggestionPanelState extends ConsumerState<_SuggestionPanel> {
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

    return Material(
      elevation: 8,
      borderRadius: AppRadius.brMd,
      color: isDark ? AppColors.surface1 : AppColors.lightSurface,
      clipBehavior: Clip.antiAlias,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: widget.maxHeight),
        child: _body(context, ref),
      ),
    );
  }

  Widget _body(BuildContext context, WidgetRef ref) {
    if (widget.error != null) return _PanelNote(widget.error!);
    if (widget.searching) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 24),
        child: Center(
          child: SizedBox(
            width: 20,
            height: 20,
            child: CircularProgressIndicator(strokeWidth: 2),
          ),
        ),
      );
    }

    // 입력이 있으면 검색 결과.
    if (widget.query.isNotEmpty) {
      if (widget.hits.isEmpty) {
        return const _PanelNote('그런 유저를 찾을 수 없어요.');
      }
      return _rows(widget.hits);
    }

    // 비었으면 팔로잉. 리그에 부르는 상대는 대개 이미 팔로우한 사람이라
    // 이름을 떠올려 치게 하는 것보다 고르게 하는 편이 빠르다.
    //
    // 이미 초대했거나 참가 중인 사람도 함께 보인다 — 거르려면 두 목록을 더
    // 받아와야 하고, 눌러도 서버가 막으면서 이유를 말해 준다.
    final async = ref.watch(myFollowingsForFeedProvider);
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
      // 말없이 비워두면 '눌러도 아무 일이 없다' 로 보인다.
      error: (e, __) => _PanelNote('팔로잉을 불러오지 못했어요: $e'),
      data: (list) {
        if (list.isEmpty) {
          return const _PanelNote(
              '아직 팔로우한 사람이 없어요.\n닉네임이나 고유 이름으로 검색해보세요.');
        }
        return _rows([
          for (final u in list)
            LeagueInviteUserHit(
              id: u.userId,
              username: u.username,
              userKey: u.userKey,
              avatarUrl: u.avatarUrl,
            ),
        ], header: '팔로잉');
      },
    );
  }

  Widget _rows(List<LeagueInviteUserHit> items, {String? header}) {
    return Scrollbar(
      controller: _scrollCtrl,
      thumbVisibility: true,
      child: ListView(
      controller: _scrollCtrl,
      shrinkWrap: true,
      // 패널 안에서 끝까지 끌어내릴 수 있어야 한다.
      physics: const ClampingScrollPhysics(),
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
      children: [
        if (header != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(
                AppSpacing.lg, AppSpacing.xs, AppSpacing.lg, AppSpacing.xs),
            child: _PanelHeader(header),
          ),
        for (final hit in items)
          _SuggestionRow(
            hit: hit,
            invited: widget.invited.contains(hit.id),
            onTap: (widget.inviting || widget.invited.contains(hit.id))
                ? null
                : () => widget.onPick(hit),
          ),
      ],
      ),
    );
  }
}

class _PanelHeader extends StatelessWidget {
  const _PanelHeader(this.text);
  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: AppTextStyles.label.copyWith(
        color: context.isDark
            ? AppColors.textSecondary
            : AppColors.lightTextSub,
      ),
    );
  }
}

/// 추천 패널의 한 줄. 줄 전체가 초대 버튼이다 — 좁은 패널에
/// 따로 버튼을 두면 조준해서 눌러야 한다.
class _SuggestionRow extends StatelessWidget {
  const _SuggestionRow({
    required this.hit,
    required this.onTap,
    this.invited = false,
  });

  final LeagueInviteUserHit hit;
  final VoidCallback? onTap;

  /// 이미 보냈는가. 같은 사람을 두 번 부르면 서버가 막지만, 누르기 전에
  /// 보이는 편이 낫다.
  final bool invited;

  @override
  Widget build(BuildContext context) {
    final isDark = context.isDark;
    final sub = isDark ? AppColors.textSecondary : AppColors.lightTextSub;

    return AppTappable(
      onTap: onTap,
      minHitSize: 0,
      child: Padding(
        padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.lg, vertical: AppSpacing.md),
        child: Row(
          children: [
            UserAvatar(
              username: hit.username,
              avatarUrl: hit.avatarUrl,
              radius: 18,
              isDark: isDark,
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    hit.username,
                    style: AppTextStyles.bodySmTight
                        .copyWith(fontWeight: FontWeight.w700),
                    overflow: TextOverflow.ellipsis,
                  ),
                  Text(
                    '@${hit.userKey}',
                    style: AppTextStyles.bodySmTight.copyWith(color: sub),
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            if (invited)
              Row(mainAxisSize: MainAxisSize.min, children: [
                const Icon(LucideIcons.check,
                    size: AppIconSize.sm, color: AppColors.accent),
                const SizedBox(width: AppSpacing.xxs),
                Text('초대됨',
                    style: AppTextStyles.label.copyWith(color: sub)),
              ])
            else
              const Icon(LucideIcons.userPlus,
                  size: AppIconSize.md, color: AppColors.accent),
          ],
        ),
      ),
    );
  }
}

/// 패널이 비었거나 못 불러왔을 때의 한 줄 안내.
class _PanelNote extends StatelessWidget {
  const _PanelNote(this.message);

  final String message;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.lg, vertical: 20),
      child: Text(
        message,
        textAlign: TextAlign.center,
        style: AppTextStyles.bodySm.copyWith(
          color: context.isDark
              ? AppColors.textSecondary
              : AppColors.lightTextSub,
        ),
      ),
    );
  }
}

// ──────────────────────────────────────────
// 보낸 초대 타일
// ──────────────────────────────────────────
class _SentInviteTile extends StatelessWidget {
  const _SentInviteTile({
    required this.invite,
    required this.isDark,
    required this.onCancel,
  });
  final LeagueInvite invite;
  final bool isDark;
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) {
    final sub = isDark ? AppColors.textSecondary : AppColors.lightTextSub;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: AppCard(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        radius: 12,
        borderColor: isDark ? AppColors.surface2 : AppColors.lightDivider,
        child: Row(
          children: [
            UserAvatar(
              username: invite.inviteeUsername ?? '?',
              avatarUrl: invite.inviteeAvatarUrl,
              radius: 18,
              isDark: isDark,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    invite.inviteeUsername ?? '알 수 없음',
                    style: AppTextStyles.bodySm
                        .copyWith(fontWeight: FontWeight.w700),
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '@${invite.inviteeUserKey ?? ''}',
                    style: AppTextStyles.bodySm.copyWith(color: sub),
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            TextButton(
              onPressed: onCancel,
              style: TextButton.styleFrom(
                foregroundColor: AppColors.danger,
                padding: const EdgeInsets.symmetric(horizontal: 8),
                minimumSize: const Size(0, 32),
              ),
              child: const Text('취소', style: AppTextStyles.bodySm),
            ),
          ],
        ),
      ),
    );
  }
}
