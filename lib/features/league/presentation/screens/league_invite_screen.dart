import 'package:flutter/material.dart';
import '../../../../core/theme/app_radius.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../../../core/extensions/theme_extensions.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/app_snack_bar.dart';
import '../../../../core/widgets/app_text_field.dart';
import '../../../../core/widgets/empty_state.dart';
import '../../../../core/widgets/user_avatar.dart';
import '../../../follow/data/follow_repository.dart';
import '../../data/league_invite_repository.dart';
import '../../../../core/widgets/app_app_bar.dart';
import '../../../../core/theme/app_icon_size.dart';
import '../../../../core/theme/app_text_styles.dart';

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
  bool _searching = false;
  bool _inviting = false;
  bool _searched = false;
  List<LeagueInviteUserHit> _hits = const [];
  /// 빈 칸으로 검색을 눌렀는가. 그때만 팔로잉을 깔아 준다 — 화면에
  /// 들어오자마자 깔면 '보낸 초대' 목록이 한참 아래로 밀린다.
  bool _emptySearch = false;

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _onSearch() async {
    FocusScope.of(context).unfocus();
    final q = _searchCtrl.text.trim();
    // 빈 칸으로 눌렀으면 서버에 묻지 않고 팔로잉을 보여준다.
    if (q.isEmpty) {
      setState(() {
        _hits = const [];
        _emptySearch = true;
        _searched = true;
        _searching = false;
      });
      return;
    }

    setState(() {
      _searching = true;
      _searched = false;
      _emptySearch = false;
      _hits = const [];
    });
    try {
      final hits =
          await ref.read(leagueInviteRepositoryProvider).searchUsers(q);
      if (mounted) setState(() => _hits = hits);
    } catch (e) {
      if (mounted) AppSnackBar.error(context, '검색 실패: $e');
    } finally {
      if (mounted) {
        setState(() {
          _searching = false;
          _searched = true;
        });
      }
    }
  }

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
        setState(() {
          _hits = const [];
          _emptySearch = false;
          _searched = false;
          _searchCtrl.clear();
        });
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
      if (mounted) AppSnackBar.info(context, '초대를 취소했어요');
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
                      '@고유 이름으로 유저를 검색해 초대하세요.\n비공개 리그는 초대받은 사람만 참여할 수 있어요.',
                      style: AppTextStyles.bodySm.copyWith(color: sub, height: 1.5),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // 검색
            AppTextField(
              controller: _searchCtrl,
              hint: '닉네임 또는 고유 이름',
              prefixIcon: const Icon(LucideIcons.atSign, size: AppIconSize.md),
              textInputAction: TextInputAction.search,
              onSubmitted: (_) => _onSearch(),
            ),
            const SizedBox(height: 12),
            AppButton(
              label: '검색',
              loading: _searching,
              onPressed: _searching ? null : _onSearch,
            ),
            const SizedBox(height: 20),

            // 검색 결과
            // 빈 칸으로 검색을 누르면 팔로잉을 깔아 준다. 리그에 부르는
            // 상대는 대개 이미 팔로우한 사람이라, 이름을 떠올려 치게 하는
            // 것보다 고르게 하는 편이 빠르다.
            //
            // 닉네임은 중복될 수 있어 검색 결과는 여럿이다. 한 명만
            // 보여주면 동명이인 중 누구를 부르는지 고를 수 없다.
            if (_searched && !_searching)
              if (_emptySearch)
                _FollowingPicker(onInvite: _onInvite, inviting: _inviting)
              else if (_hits.isEmpty)
                _NotFound()
              else
                Column(
                  children: [
                    for (final hit in _hits) ...[
                      _UserHitCard(
                        hit: hit,
                        onInvite: _inviting ? null : () => _onInvite(hit),
                        inviting: _inviting,
                      ),
                      const SizedBox(height: 8),
                    ],
                  ],
                ),

            const SizedBox(height: 28),
            Text(
              '보낸 초대',
              style: AppTextStyles.body.copyWith(fontWeight: FontWeight.w700, color: isDark ? AppColors.textPrimary : AppColors.lightText),
            ),
            const SizedBox(height: 8),

            sentAsync.when(
              loading: () => const Padding(
                padding: EdgeInsets.symmetric(vertical: 40),
                child: Center(child: CircularProgressIndicator()),
              ),
              error: (e, _) => Padding(
                padding: const EdgeInsets.symmetric(vertical: 24),
                child: Text('불러오기 실패: $e',
                    style: AppTextStyles.bodySm.copyWith(color: AppColors.danger)),
              ),
              data: (list) {
                if (list.isEmpty) {
                  return Padding(
                    padding: const EdgeInsets.symmetric(vertical: 24),
                    child: EmptyState(
                      icon: LucideIcons.mailOpen,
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
}

// ──────────────────────────────────────────
// 검색 결과 카드
// ──────────────────────────────────────────
class _UserHitCard extends StatelessWidget {
  const _UserHitCard({
    required this.hit,
    required this.onInvite,
    required this.inviting,
  });
  final LeagueInviteUserHit hit;
  final VoidCallback? onInvite;
  final bool inviting;

  @override
  Widget build(BuildContext context) {
    final isDark = context.isDark;
    final border = isDark ? AppColors.surface2 : AppColors.lightDivider;
    final sub = isDark ? AppColors.textSecondary : AppColors.lightTextSub;

    return AppCard(
      padding: const EdgeInsets.all(AppSpacing.lg),
      radius: 14,
      borderColor: border,
      child: Row(
        children: [
          UserAvatar(
            username: hit.username,
            avatarUrl: hit.avatarUrl,
            radius: 22,
            isDark: isDark,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  hit.username,
                  style: AppTextStyles.body.copyWith(fontWeight: FontWeight.w700),
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 2),
                Text(
                  '@${hit.userKey}',
                  style: AppTextStyles.bodySm.copyWith(color: sub),
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          SizedBox(
            width: 96,
            child: AppButton(
              label: '초대',
              size: AppButtonSize.sm,
              loading: inviting,
              onPressed: onInvite,
              fullWidth: true,
            ),
          ),
        ],
      ),
    );
  }
}

class _NotFound extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final isDark = context.isDark;
    final sub = isDark ? AppColors.textSecondary : AppColors.lightTextSub;
    return AppCard(
      padding: const EdgeInsets.all(AppSpacing.lg),
      radius: 14,
      borderColor: isDark ? AppColors.surface2 : AppColors.lightDivider,
      child: Row(
        children: [
          Icon(LucideIcons.userX, size: AppIconSize.md, color: sub),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              '해당 고유 이름의 유저를 찾을 수 없어요.',
              style: AppTextStyles.bodySm.copyWith(color: sub),
            ),
          ),
        ],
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
                  style: AppTextStyles.bodySm.copyWith(fontWeight: FontWeight.w700),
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

/// 검색 전에 깔아 주는 팔로잉 목록.
///
/// 리그에 부르는 상대는 대개 이미 팔로우한 사람이다. 고유 이름을 외워
/// 치게 하는 것보다 고르게 하는 편이 빠르고, 오타로 못 찾는 일도 없다.
///
/// 이미 초대했거나 참가 중인 사람도 함께 보인다 — 거르려면 두 목록을 더
/// 받아와야 하고, 눌러도 서버가 막으면서 이유를 말해 준다.
class _FollowingPicker extends ConsumerWidget {
  const _FollowingPicker({required this.onInvite, required this.inviting});

  final void Function(LeagueInviteUserHit) onInvite;
  final bool inviting;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(myFollowingsForFeedProvider);

    return async.when(
      loading: () => const Padding(
        padding: EdgeInsets.symmetric(vertical: 24),
        child: Center(child: CircularProgressIndicator()),
      ),
      // 말없이 비워두면 '눌러도 아무 일이 없다' 로 보인다. 왜 비었는지
      // 말해 줘야 사용자도, 고치는 사람도 원인을 안다.
      error: (e, __) => _PickerNote('팔로잉을 불러오지 못했어요: $e'),
      data: (list) {
        if (list.isEmpty) {
          return const _PickerNote(
              '아직 팔로우한 사람이 없어요.\n이름이나 고유 이름으로 검색해보세요.');
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '팔로잉',
              style: AppTextStyles.body.copyWith(
                fontWeight: FontWeight.w700,
                color: context.isDark
                    ? AppColors.textPrimary
                    : AppColors.lightText,
              ),
            ),
            const SizedBox(height: 8),
            for (final u in list) ...[
              _UserHitCard(
                hit: LeagueInviteUserHit(
                  id: u.userId,
                  username: u.username,
                  userKey: u.userKey,
                  avatarUrl: u.avatarUrl,
                ),
                onInvite: inviting
                    ? null
                    : () => onInvite(LeagueInviteUserHit(
                          id: u.userId,
                          username: u.username,
                          userKey: u.userKey,
                          avatarUrl: u.avatarUrl,
                        )),
                inviting: inviting,
              ),
              const SizedBox(height: 8),
            ],
          ],
        );
      },
    );
  }
}

/// 팔로잉 목록이 비었거나 못 불러왔을 때의 한 줄 안내.
class _PickerNote extends StatelessWidget {
  const _PickerNote(this.message);

  final String message;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 20),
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
