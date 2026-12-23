import 'dart:io';
import '../../../../core/theme/app_radius.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import '../../../../core/utils/load_error_text.dart';
import '../../../../core/widgets/empty_state.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:intl/intl.dart';
import 'package:package_info_plus/package_info_plus.dart';
import '../../../../core/constants/app_constants.dart';
import '../../../../core/router/app_router.dart';
import '../../../verification/data/verification_repository.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../dm/data/dm_repository.dart';
import '../../../../core/widgets/score_card.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/user_avatar.dart';
import '../../data/profile_repository.dart';
import '../../../auth/data/auth_repository.dart';
import '../../../my_league/data/my_league_repository.dart';
import '../../../marketplace/presentation/widgets/marketplace_profile_list.dart';
import '../../../../core/widgets/confirm_dialog.dart';
import '../../../../core/widgets/app_snack_bar.dart';
import '../../../../core/widgets/app_action_sheet.dart';
import '../../../../core/widgets/menu_item.dart';
import '../../../../core/extensions/theme_extensions.dart';
import '../../../../core/widgets/app_app_bar.dart';
import '../../../../core/widgets/app_icon_button.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/theme/app_icon_size.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/widgets/app_tappable.dart';
import '../widgets/profile_stat_tile.dart';
import '../../../../core/widgets/stat_block.dart';

class ProfileScreen extends ConsumerStatefulWidget {
  const ProfileScreen({super.key});

  @override
  ConsumerState<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends ConsumerState<ProfileScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tab;
  bool _uploadingAvatar = false;

  @override
  void initState() {
    super.initState();
    _tab = TabController(length: 2, vsync: this);
  }

  @override
  void dispose() {
    _tab.dispose();
    super.dispose();
  }

  Future<void> _pickAndUploadAvatar() async {

    // 카메라 / 갤러리 선택
    final choice = await showAppActionSheet<ImageSource>(
      context,
      items: [
        AppMenuItem(
          icon: LucideIcons.camera,
          label: '카메라로 촬영',
          showIcon: true,
          onTap: () => Navigator.pop(context, ImageSource.camera),
        ),
        AppMenuItem(
          icon: LucideIcons.image,
          label: '갤러리에서 선택',
          showIcon: true,
          onTap: () => Navigator.pop(context, ImageSource.gallery),
        ),
      ],
    );

    if (choice == null) return;

    final picked = await ImagePicker().pickImage(
      source: choice,
      imageQuality: 85,
      maxWidth: 400,
    );
    if (picked == null) return;

    setState(() => _uploadingAvatar = true);
    try {
      await ref.read(profileRepositoryProvider).uploadAvatar(File(picked.path));
      ref.invalidate(myProfileProvider);
      if (mounted) {
                AppSnackBar.success(context, '프로필 사진이 업데이트되었습니다!');
      }
    } catch (e) {
      if (mounted) {
                AppSnackBar.error(context, actionErrorText(e, failed: '올리지 못했어요.'));
      }
    } finally {
      if (mounted) setState(() => _uploadingAvatar = false);
    }
  }

  Future<void> _openAdminDm() async {
    try {
      final conversationId = await ref
          .read(dmRepositoryProvider)
          .getOrCreateConversation(AppConstants.adminUserId);
      if (!mounted) return;
      context.push(
        AppRoutes.dmChat,
        extra: DmConversation(
          id: conversationId,
          otherUserId: AppConstants.adminUserId,
          otherUsername: AppConstants.adminUsername,
          otherAvatarUrl: null,
          lastMessageAt: DateTime.now(),
          hasUnread: false,
        ),
      );
    } catch (e) {
      if (mounted) AppSnackBar.error(context, '문의 화면을 열 수 없습니다');
    }
  }

  Future<void> _logout() async {
    final confirm = await showConfirmDialog(
      context,
      title: '로그아웃',
      content: '정말 로그아웃 하시겠어요?',
      confirmText: '로그아웃',
      confirmColor: AppColors.danger,
      icon: LucideIcons.logOut,
    );
    if (!confirm) return;
    // navigate 먼저: signOut() 호출 시 authState 변화로
    // myProfile이 재빌드되어 에러 화면이 보이는 문제 방지
    if (mounted) context.go(AppRoutes.login);
    await ref.read(authRepositoryProvider).signOut();
  }

  Future<void> _showSettingsSheet(BuildContext rootContext, UserProfile profile) async {
    await showAppActionSheet<void>(
      rootContext,
      items: [
        AppMenuItem(
          icon: LucideIcons.pencil,
          label: '프로필 수정',
          onTap: () {
            Navigator.pop(rootContext);
            rootContext.push(AppRoutes.profileEdit, extra: profile);
          },
        ),
        // 구글·애플로 가입한 계정은 비밀번호가 없다
        if (!ref.read(authRepositoryProvider).isSocialAccount)
          AppMenuItem(
            icon: LucideIcons.lock,
            label: '비밀번호 변경',
            onTap: () {
              Navigator.pop(rootContext);
              rootContext.push(AppRoutes.passwordChange);
            },
          ),
        AppMenuItem(
          icon: LucideIcons.headphones,
          label: '관리자에게 문의',
          onTap: () {
            Navigator.pop(rootContext);
            _openAdminDm();
          },
        ),
        // 문의함은 운영자(role=admin)에게만 보인다. 일반 사용자에게는
        // 메뉴 자체가 없고, 서버 RPC 도 운영자가 아니면 거부한다 —
        // 메뉴를 숨기는 것에 기대지 않는다.
        //
        // 비동기 답이 아직 없을 때는 캐시로 판단한다. `valueOrNull ?? false`
        // 로 두면 메뉴가 **숨었다 나타난다** — provider 의 keepAlive 가
        // 10분 뒤 닫혀 다시 로딩부터 시작하므로 계속 반복된다.
        if (isOperatorView(
          ref.watch(isAdminUserProvider).valueOrNull,
          AuthRepository.cachedAccountStatus,
        ))
          AppMenuItem(
            icon: LucideIcons.inbox,
            label: '문의함',
            onTap: () {
              Navigator.pop(rootContext);
              rootContext.push(AppRoutes.inquiry);
            },
          ),
        AppMenuItem(
          icon: LucideIcons.ban,
          label: '차단한 사용자',
          onTap: () {
            Navigator.pop(rootContext);
            rootContext.push(AppRoutes.blockedUsers);
          },
        ),
        const AppMenuDivider(),
        AppMenuItem(
          icon: LucideIcons.fileText,
          label: '서비스 이용약관',
          onTap: () {
            Navigator.pop(rootContext);
            rootContext.push(AppRoutes.terms);
          },
        ),
        AppMenuItem(
          icon: LucideIcons.shield,
          label: '개인정보처리방침',
          onTap: () {
            Navigator.pop(rootContext);
            rootContext.push(AppRoutes.privacy);
          },
        ),
        const AppMenuDivider(),
        AppMenuItem(
          icon: LucideIcons.logOut,
          label: '로그아웃',
          destructive: true,
          onTap: () {
            Navigator.pop(rootContext);
            _logout();
          },
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final sub = context.isDark ? AppColors.textSecondary : AppColors.lightTextSub;

    return ref.watch(myProfileProvider).when(
      data: (profile) {
        return Scaffold(
          appBar: AppAppBar(
            title: '프로필',
            showBack: false,
            actions: [
              AppIconButton(
                icon: LucideIcons.menu,
                semanticLabel: '메뉴',
                onTap: () => _showSettingsSheet(context, profile),
              ),
            ],
          ),
          body: RefreshIndicator(
            onRefresh: () async {
              ref.invalidate(myProfileProvider);
              ref.invalidate(myPostsProvider);
              ref.invalidate(myLeaguesProvider);
            },
            child: NestedScrollView(
            headerSliverBuilder: (context, _) => [
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
              child: Column(
                children: [
                  // 프로필 행
                  Row(
                    children: [
                      AppTappable(
                        onTap: _uploadingAvatar ? null : _pickAndUploadAvatar,
                        child: Stack(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(2),
                              decoration: BoxDecoration(
                                borderRadius: AppRadius.brMd,
                                border: Border.all(color: context.accentColor.withValues(alpha: 0.35), width: 2),
                              ),
                              child: _uploadingAvatar
                                  ? SizedBox(
                                      width: 76, height: 76,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2.5, color: context.accentColor),
                                    )
                                  : UserAvatar(
                                      username: profile.username,
                                      avatarUrl: profile.avatarUrl,
                                      radius: 38,
                                      isDark: context.isDark,
                                    ),
                            ),
                            Positioned(
                              bottom: 2, right: 2,
                              child: Container(
                                width: 24, height: 24,
                                decoration: BoxDecoration(
                                  color: context.accentColor,
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: context.isDark ? AppColors.bg : Colors.white,
                                    width: 2,
                                  ),
                                ),
                                child: Icon(
                                  LucideIcons.camera,
                                  size: AppIconSize.xs,
                                  color: context.isDark ? Colors.black : Colors.white,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 20),
                      Expanded(
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceAround,
                          children: [
                            StatBlock(value: '${profile.postCount}', label: '게시물', emphasis: StatEmphasis.tertiary, crossAxisAlignment: CrossAxisAlignment.center),
                            AppTappable(
                              onTap: () => context.push(
                                '${AppRoutes.userProfile}/${profile.id}/followers',
                                extra: profile.username,
                              ),
                              child: StatBlock(value: '${profile.followerCount}', label: '팔로워', emphasis: StatEmphasis.tertiary, crossAxisAlignment: CrossAxisAlignment.center),
                            ),
                            AppTappable(
                              onTap: () => context.push(
                                '${AppRoutes.userProfile}/${profile.id}/following',
                                extra: profile.username,
                              ),
                              child: StatBlock(value: '${profile.followingCount}', label: '팔로잉', emphasis: StatEmphasis.tertiary, crossAxisAlignment: CrossAxisAlignment.center),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Text(profile.username, style: AppTextStyles.body.copyWith(fontWeight: FontWeight.w700)),
                      const SizedBox(width: 6),
                      if (profile.isLunkerClub) const _LunkerBadge(),
                      const Spacer(),
                      FutureBuilder<PackageInfo>(
                        future: PackageInfo.fromPlatform(),
                        builder: (_, snap) {
                          if (!snap.hasData) return const SizedBox();
                          final versionText = Text('v${snap.data!.version}', style: AppTextStyles.bodySm.copyWith(color: sub));
                          if (!kDebugMode) return versionText;
                          return AppTappable(
                            onLongPress: () => context.push(AppRoutes.widgetCatalog),
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                              decoration: BoxDecoration(
                                color: AppColors.warning.withValues(alpha: 0.12),
                                borderRadius: AppRadius.brXs,
                              ),
                              child: Text('v${snap.data!.version} DEV', style: AppTextStyles.bodySm.copyWith(color: AppColors.warning)),
                            ),
                          );
                        },
                      ),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Text('@${profile.userKey}', style: AppTextStyles.bodySm.copyWith(color: sub)),
                  ),
                  const SizedBox(height: 14),
                  // 버튼
                  // 테두리 대신 면으로 구분한다 (spec §3.2).
                  //
                  // 옆에 '친구 추가'(userPlus) 아이콘 버튼이 있었으나 onTap 이
                  // 비어 있었다 — 친구 추가 기능 자체가 앱에 없고, 여기는 내
                  // 프로필이라 자기에게 친구 요청을 보낼 일도 없다. 눌러도
                  // 아무 일이 없는 버튼이라 지운다.
                  AppButton(
                    label: '프로필 수정',
                    variant: AppButtonVariant.secondary,
                    size: AppButtonSize.md,
                    fullWidth: true,
                    onPressed: () =>
                        context.push(AppRoutes.profileEdit, extra: profile),
                  ),
                  const SizedBox(height: 16),

                  ScoreCard(
                    label: '리그 점수',
                    icon: LucideIcons.trophy,
                    score: profile.leagueScore,
                    isDark: context.isDark,
                    accent: context.accentColor,
                  ),
                  const SizedBox(height: 8),
                  ScoreCard(
                    label: '앵글러 점수',
                    icon: LucideIcons.star,
                    score: profile.anglerScore,
                    isDark: context.isDark,
                    accent: context.accentColor,
                  ),
                  const SizedBox(height: 10),

                  // 런커 기록
                  if (profile.maxFishPost != null)
                    AppCard(
                      variant: AppCardVariant.tinted,
                      tintColor: AppColors.gold,
                      tintAlpha: 0.05,
                      borderColor: AppColors.gold.withValues(alpha: 0.2),
                      radius: 14,
                      padding: const EdgeInsets.all(14),
                      child: Row(children: [
                        Icon(LucideIcons.award, size: 32, color: AppColors.gold),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text('역대 최대어', style: AppTextStyles.bodySm.copyWith(color: sub)),
                            Text(
                              '${profile.maxFishPost!.length!.toStringAsFixed(1)}cm',
                              style: AppTextStyles.h3.copyWith(fontWeight: FontWeight.w700, color: AppColors.gold),
                            ),
                            Text(
                              '${DateFormat('yyyy.MM.dd').format(profile.maxFishPost!.createdAt)}'
                              '${profile.maxFishPost!.location != null && profile.maxFishPost!.location!.isNotEmpty ? " · ${profile.maxFishPost!.location}" : ""}',
                              style: AppTextStyles.bodySm.copyWith(color: sub),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ]),
                        ),
                        const SizedBox(width: 8),
                        Column(children: [
                          Icon(LucideIcons.checkCircle, color: AppColors.gold, size: AppIconSize.sm),
                          const SizedBox(height: 2),
                          Text('인증', style: AppTextStyles.label.copyWith(color: AppColors.gold)),
                        ]),
                      ]),
                    ),
                  const SizedBox(height: 10),

                  // 통계 4칸
                  Row(children: [
                    ProfileStatTile(icon: LucideIcons.waves, value: '${profile.participationCount}', label: '리그참가'),
                    const SizedBox(width: 8),
                    ProfileStatTile(icon: LucideIcons.medal, value: '${profile.winCount}', label: '우승'),
                    const SizedBox(width: 8),
                    ProfileStatTile(icon: LucideIcons.fish, value: '${profile.lunkerCount}', label: '런커'),
                    const SizedBox(width: 8),
                    ProfileStatTile(icon: LucideIcons.heart, value: '${profile.totalLikesReceived}', label: '받은좋아요'),
                  ]),
                  const SizedBox(height: 6),

                  // 탭
                  TabBar(
                    controller: _tab,
                    tabs: const [
                      Tab(icon: Icon(LucideIcons.layoutGrid, size: AppIconSize.md)),
                      Tab(icon: Icon(LucideIcons.shoppingBag, size: AppIconSize.md)),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
            body: TabBarView(
              controller: _tab,
              children: [
                _Grid(isDark: context.isDark),
                const MarketplaceProfileList(),
              ],
            ),
          ),
          ),
        );
      },
      loading: () => const Scaffold(body: Center(child: CircularProgressIndicator())),
      error: (e, st) => _buildLoadFailed(context, e, sub),
    );
  }

  /// 프로필을 못 불러왔을 때의 화면.
  ///
  /// **로그아웃 버튼이 반드시 있어야 한다.** 전에는 이 자리에 문장 한 줄만
  /// 있었고, 로그아웃은 프로필이 떴을 때만 그려지는 상단 메뉴 안에 있었다.
  /// 그래서 프로필 조회가 실패하면 계정을 바꿀 방법이 없어 앱 데이터를
  /// 지워야 빠져나올 수 있었다.
  Widget _buildLoadFailed(BuildContext context, Object error, Color sub) {
    final t = loadErrorText(error, subject: '프로필');
    return Scaffold(
      appBar: const AppAppBar(title: '프로필', showBack: false),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 32),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(t.title,
                  textAlign: TextAlign.center, style: AppTextStyles.h3),
              const SizedBox(height: 8),
              Text(t.hint,
                  textAlign: TextAlign.center,
                  style: AppTextStyles.body.copyWith(color: sub)),
              const SizedBox(height: 28),
              AppButton(
                label: '다시 시도',
                fullWidth: true,
                onPressed: () {
                  ref.invalidate(myProfileProvider);
                  ref.invalidate(myPostsProvider);
                },
              ),
              const SizedBox(height: 10),
              AppButton(
                label: '로그아웃',
                variant: AppButtonVariant.quiet,
                fullWidth: true,
                onPressed: _logout,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _LunkerBadge extends StatelessWidget {
  const _LunkerBadge();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: AppColors.gold.withValues(alpha: 0.1),
        borderRadius: AppRadius.brXs,
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(LucideIcons.award, size: AppIconSize.xs, color: AppColors.gold),
        const SizedBox(width: 4),
        Text('런커', style: AppTextStyles.label.copyWith(color: AppColors.gold)),
      ]),
    );
  }
}


class _Grid extends ConsumerWidget {
  const _Grid({required this.isDark});
  final bool isDark;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return ref.watch(myPostsProvider).when(
      data: (posts) {
        if (posts.isEmpty) {
          return Center(
            child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
              Icon(LucideIcons.image, size: 48, color: isDark ? AppColors.surface3 : AppColors.lightTextSub),
              const SizedBox(height: 12),
              Text('아직 게시물이 없어요', style: AppTextStyles.body.copyWith(color: isDark ? AppColors.textSecondary : AppColors.lightTextSub)),
            ]),
          );
        }
        return GridView.builder(
          padding: const EdgeInsets.all(2),
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 3, crossAxisSpacing: 2, mainAxisSpacing: 2,
          ),
          itemCount: posts.length,
          itemBuilder: (_, i) {
            final post = posts[i];
            return AppTappable(
              onTap: () => context.push(AppRoutes.postDetail, extra: post),
              child: Stack(
              fit: StackFit.expand,
              children: [
                CachedNetworkImage(
                  imageUrl: post.imageUrl,
                  fit: BoxFit.cover,
                  errorWidget: (_, __, ___) => Container(
                    color: isDark ? AppColors.surface2 : AppColors.lightDivider,
                    child: Icon(LucideIcons.image, size: AppIconSize.lg, color: isDark ? AppColors.surface3 : AppColors.lightTextSub),
                  ),
                ),
                if (post.videoUrl != null)
                  const Positioned(
                    top: 6, right: 6,
                    child: Icon(LucideIcons.video, color: Colors.white, size: AppIconSize.sm, shadows: [
                      Shadow(color: Colors.black54, blurRadius: 4),
                    ]),
                  )
                else if ((post.imageUrls?.length ?? 0) > 1)
                  const Positioned(
                    top: 6, right: 6,
                    child: Icon(LucideIcons.copy, color: Colors.white, size: AppIconSize.sm, shadows: [
                      Shadow(color: Colors.black54, blurRadius: 4),
                    ]),
                  ),
                if (post.isLunker)
                  Positioned(
                    bottom: 4, right: 4,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                      decoration: BoxDecoration(color: AppColors.gold, borderRadius: AppRadius.brXs),
                      child: Text(
                        post.length != null ? '${post.length}cm' : '런커',
                        style: AppTextStyles.label.copyWith(color: Colors.black),
                      ),
                    ),
                  ),
              ],
            ),
            );
          },
        );
      },
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => _loadError(context, e, '프로필'),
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
