import 'package:cached_network_image/cached_network_image.dart';
import '../../../../core/theme/app_radius.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:latlong2/latlong.dart';
import 'package:lucide_icons/lucide_icons.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/address_utils.dart';
import '../../../../core/widgets/app_snack_bar.dart';
import '../../../../core/utils/banned_error_handler.dart';
import '../../../../core/widgets/slide_to_confirm.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/menu_item.dart';
import '../../../../core/widgets/app_action_sheet.dart';
import '../../../auth/data/auth_repository.dart';
import '../../../feed/data/feed_repository.dart';
import '../../../feed/data/post_model.dart';
import '../../../feed/presentation/widgets/fullscreen_image_viewer.dart';
import '../../../profile/data/profile_repository.dart';
import '../../../ranking/data/score_cache_invalidation.dart';
import '../../../../core/extensions/theme_extensions.dart';
import '../../../../core/utils/image_downloader.dart';
import '../../../../core/watermark/watermark_spec.dart';
import '../../../../core/widgets/app_app_bar.dart';
import '../../../../core/widgets/app_icon_button.dart';
import '../../../../core/theme/app_icon_size.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/widgets/app_tappable.dart';
import '../../../../core/utils/load_error_text.dart';

class PersonalRecordDetailScreen extends ConsumerStatefulWidget {
  const PersonalRecordDetailScreen({super.key, required this.post});
  final Post post;

  @override
  ConsumerState<PersonalRecordDetailScreen> createState() => _PersonalRecordDetailScreenState();
}

class _PersonalRecordDetailScreenState extends ConsumerState<PersonalRecordDetailScreen> {
  bool _sharing = false;
  bool _downloading = false;

  late Post _post;
  Post get post => _post;

  @override
  void initState() {
    super.initState();
    _post = widget.post;
  }

  Future<void> _delete() async {
    await showDeleteConfirmSheet(
      context,
      title: '기록 삭제',
      content: '이 조과 기록을 삭제하시겠습니까?\n삭제된 기록은 복구할 수 없습니다.',
      onConfirmed: () async {
        try {
          await ref.read(feedRepositoryProvider).deletePost(post.id);
          ref.invalidate(myPersonalRecordsProvider);
          invalidateScoreCaches(ref);
          if (mounted) Navigator.pop(context);
        } catch (e) {
          if (mounted) AppSnackBar.error(context, actionErrorText(e, failed: '삭제하지 못했어요.'));
        }
      },
    );
  }

  void _openMoreMenu(bool isDark, Color accent) {
    showAppActionSheet(
      context,
      items: [
        AppMenuItem(
          icon: LucideIcons.pencil,
          label: '수정하기',
          onTap: () {
            Navigator.pop(context);
            _openEditSheet();
          },
        ),
        AppMenuItem(
          icon: LucideIcons.send,
          label: '내 피드에 공유하기',
          onTap: () {
            Navigator.pop(context);
            _shareToFeed();
          },
        ),
        AppMenuItem(
          icon: LucideIcons.download,
          label: '사진 저장',
          onTap: () {
            Navigator.pop(context);
            _downloadImage();
          },
        ),
        const AppMenuDivider(),
        AppMenuItem(
          icon: LucideIcons.trash2,
          label: '기록 삭제',
          destructive: true,
          onTap: () {
            Navigator.pop(context);
            _delete();
          },
        ),
      ],
    );
  }

  void _openEditSheet() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: context.isDark ? AppColors.surface1 : AppColors.lightSurface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.lg)),
      ),
      builder: (_) => _PersonalRecordEditSheet(
        post: _post,
        isDark: context.isDark,
        accent: context.accentColor,
        onSaved: (updated) {
          if (mounted) setState(() => _post = updated);
          ref.invalidate(myPersonalRecordsProvider);
          ref.invalidate(myProfileProvider);
        },
      ),
    );
  }

  Future<void> _downloadImage() async {
    if (_downloading) return;
    setState(() => _downloading = true);
    try {
      await downloadImageToGallery(
        post.imageUrl,
        watermark: watermarkSpecFor(
          length: post.length,
          weight: post.weight,
          weightRule: false,
          verified: personalRecordVerifiedMark(reviewStatus: post.reviewStatus),
          capturedAt: post.capturedAt,
          createdAt: post.createdAt,
        ),
      );
      if (mounted) AppSnackBar.success(context, '갤러리에 저장되었습니다');
    } catch (e) {
      if (mounted) AppSnackBar.error(context, actionErrorText(e, failed: '저장하지 못했어요.'));
    } finally {
      if (mounted) setState(() => _downloading = false);
    }
  }

  Future<void> _shareToFeed() async {
    if (_sharing) return;
    setState(() => _sharing = true);
    try {
      await ref.read(feedRepositoryProvider).sharePostToFeed(post);
      ref.invalidate(feedPostsProvider);
      ref.invalidate(myPostsProvider);
      ref.invalidate(myProfileProvider);
      if (mounted) AppSnackBar.success(context, '내 피드에 공유되었습니다');
    } catch (e) {
      if (await handleIfBanned(e)) return;
      if (mounted) AppSnackBar.error(context, actionErrorText(e, failed: '공유하지 못했어요.'));
    } finally {
      if (mounted) setState(() => _sharing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final bg = context.isDark ? AppColors.bg : Colors.white;
    final sub = context.isDark ? AppColors.textSecondary : AppColors.lightTextSub;
    final hasGps = post.lat != null && post.lng != null;
    final isOwner = ref.watch(currentUserProvider)?.id == post.userId;

    return Scaffold(
      backgroundColor: bg,
      appBar: AppAppBar(
        title: '내 기록',
        actions: [
          if (isOwner)
            (_sharing || _downloading)
                ? Center(
                    child: SizedBox(
                      width: 18, height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2, color: context.accentColor),
                    ),
                  )
                : AppIconButton(
                    icon: LucideIcons.moreHorizontal,
                    semanticLabel: '더보기',
                    onTap: () => _openMoreMenu(context.isDark, context.accentColor),
                  ),
        ],
      ),
      body: ListView(
        children: [
          // ── 사진 ───────────────────────────────
          AppTappable(
            onTap: post.imageUrl.isEmpty
            ? null
            : () => FullscreenImageViewer.open(
                      context,
                      urls: [post.imageUrl],
                      initialIndex: 0,
                    ),
            child: AspectRatio(
              aspectRatio: (post.aspectRatio ?? (4 / 3)).clamp(0.8, 1.91),
              child: Container(
                color: context.isDark ? AppColors.bg : AppColors.lightBg,
                child: CachedNetworkImage(
                  imageUrl: post.imageUrl,
                  fit: BoxFit.cover,
                  placeholder: (_, __) => Center(
                    child: CircularProgressIndicator(strokeWidth: 2, color: context.accentColor),
                  ),
                  errorWidget: (_, __, ___) => Center(
                    child: Icon(LucideIcons.image, size: 60, color: sub),
                  ),
                ),
              ),
            ),
          ),

          const SizedBox(height: 20),

          // ── 배스 크기 ────────────────────────────
          if (post.length != null)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
                decoration: BoxDecoration(
                  color: context.accentColor.withValues(alpha: 0.08),
                  borderRadius: AppRadius.brMd,
                ),
                child: Row(children: [
                  Icon(LucideIcons.fish, size: AppIconSize.lg, color: context.accentColor),
                  const Spacer(),
                  Text('${post.length}',
                      style: AppTextStyles.h1.copyWith(color: context.accentColor)),
                  const SizedBox(width: 4),
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text('cm',
                        style: AppTextStyles.bodySm.copyWith(color: context.accentColor, fontWeight: FontWeight.w700)),
                  ),
                  if (post.isLunker) ...[
                    const SizedBox(width: 10),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        color: AppColors.gold,
                        borderRadius: AppRadius.brXs,
                      ),
                      child: Row(mainAxisSize: MainAxisSize.min, children: [
                        Icon(LucideIcons.award, size: AppIconSize.xs, color: Colors.black),
                        SizedBox(width: 3),
                        Text('런커',
                            style: AppTextStyles.bodySm.copyWith(fontWeight: FontWeight.w700, color: Colors.black)),
                      ]),
                    ),
                  ],
                  if (post.reviewStatus == 'approved') ...[
                    const SizedBox(width: 10),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        color: AppColors.success.withValues(alpha: 0.12),
                        borderRadius: AppRadius.brXs,
                      ),
                      child: Row(mainAxisSize: MainAxisSize.min, children: [
                        Icon(LucideIcons.badgeCheck, size: AppIconSize.xs, color: AppColors.success),
                        const SizedBox(width: 3),
                        Text('인증',
                            style: AppTextStyles.bodySm.copyWith(fontWeight: FontWeight.w700, color: AppColors.success)),
                      ]),
                    ),
                  ] else if (post.reviewStatus == 'rejected') ...[
                    const SizedBox(width: 10),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        color: AppColors.danger.withValues(alpha: 0.12),
                        borderRadius: AppRadius.brXs,
                      ),
                      child: Row(mainAxisSize: MainAxisSize.min, children: [
                        Icon(LucideIcons.shieldOff, size: AppIconSize.xs, color: AppColors.danger),
                        const SizedBox(width: 3),
                        Text('거부',
                            style: AppTextStyles.bodySm.copyWith(fontWeight: FontWeight.w700, color: AppColors.danger)),
                      ]),
                    ),
                  ] else if (post.reviewStatus == 'pending') ...[
                    const SizedBox(width: 10),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        color: AppColors.warning.withValues(alpha: 0.12),
                        borderRadius: AppRadius.brXs,
                      ),
                      child: Row(mainAxisSize: MainAxisSize.min, children: [
                        Icon(LucideIcons.clock, size: AppIconSize.xs, color: AppColors.warning),
                        const SizedBox(width: 3),
                        Text('인증 중',
                            style: AppTextStyles.bodySm.copyWith(fontWeight: FontWeight.w700, color: AppColors.warning)),
                      ]),
                    ),
                  ],
                ]),
              ),
            ),

          // ── 거부 안내 배너 ────────────────────────
          if (post.reviewStatus == 'rejected')
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
              child: Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppColors.danger.withValues(alpha: 0.08),
                  borderRadius: AppRadius.brMd,
                ),
                child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Icon(LucideIcons.alertTriangle, size: AppIconSize.md, color: AppColors.danger),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('인증이 거부되었습니다',
                            style: AppTextStyles.bodySm.copyWith(fontWeight: FontWeight.w700, color: AppColors.danger)),
                        const SizedBox(height: 4),
                        Text(
                          '점수에 반영되지 않습니다. 사진이 명확하지 않거나 측정값이 부정확할 수 있습니다. 삭제 후 다시 등록해주세요.',
                          style: AppTextStyles.bodySm.copyWith(color: AppColors.danger.withValues(alpha: 0.85), height: 1.4),
                        ),
                      ],
                    ),
                  ),
                ]),
              ),
            ),

          const SizedBox(height: 12),

          // ── 위치 (GPS) ────────────────────────────
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: AppCard(
              padding: EdgeInsets.zero,
              radius: 14,
              borderColor: context.isDark ? AppColors.surface2 : AppColors.lightDivider,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Padding(
                    padding: EdgeInsets.fromLTRB(16, 14, 16, hasGps ? 12 : 14),
                    child: Row(children: [
                      Icon(LucideIcons.mapPin, size: AppIconSize.md, color: context.accentColor),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              post.location?.isNotEmpty == true
                                  ? dedupeAddress(post.location!)
                                  : (hasGps ? '촬영 위치' : '위치 정보 없음'),
                              style: AppTextStyles.body.copyWith(fontWeight: FontWeight.w700),
                            ),
                            if (hasGps) ...[
                              const SizedBox(height: 2),
                              Text(
                                '${post.lat!.toStringAsFixed(6)}, ${post.lng!.toStringAsFixed(6)}',
                                style: AppTextStyles.bodySm.copyWith(color: sub),
                              ),
                            ],
                          ],
                        ),
                      ),
                      if (hasGps)
                        IconButton(
                          icon: Icon(LucideIcons.copy, size: AppIconSize.sm, color: sub),
                          onPressed: () {
                            Clipboard.setData(ClipboardData(
                              text: '${post.lat},${post.lng}',
                            ));
                            AppSnackBar.info(context, '좌표가 복사되었습니다');
                          },
                        ),
                    ]),
                  ),
                  if (hasGps)
                    ClipRRect(
                      borderRadius: const BorderRadius.vertical(bottom: Radius.circular(AppRadius.md)),
                      child: SizedBox(
                        height: 200,
                        child: FlutterMap(
                          options: MapOptions(
                            initialCenter: LatLng(post.lat!, post.lng!),
                            initialZoom: 14,
                            interactionOptions: const InteractionOptions(
                              flags: InteractiveFlag.pinchZoom | InteractiveFlag.drag,
                            ),
                          ),
                          children: [
                            TileLayer(
                              urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                              userAgentPackageName: 'com.glution.nakstar',
                            ),
                            MarkerLayer(markers: [
                              Marker(
                                point: LatLng(post.lat!, post.lng!),
                                width: 36, height: 36,
                                child: Icon(LucideIcons.mapPin, color: context.accentColor, size: 32),
                              ),
                            ]),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),

          const SizedBox(height: 16),

          // ── 촬영 시간 ────────────────────────────
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Row(children: [
              Icon(LucideIcons.clock, size: AppIconSize.xs, color: sub),
              const SizedBox(width: 6),
              Text(_formatDate(post.createdAt), style: AppTextStyles.bodySm.copyWith(color: sub)),
            ]),
          ),

          const SizedBox(height: 32),
        ],
      ),
    );
  }

  String _formatDate(DateTime dt) {
    final l = dt.toLocal();
    String two(int n) => n.toString().padLeft(2, '0');
    return '${l.year}.${two(l.month)}.${two(l.day)} ${two(l.hour)}:${two(l.minute)}';
  }
}

class _PersonalRecordEditSheet extends ConsumerStatefulWidget {
  const _PersonalRecordEditSheet({
    required this.post,
    required this.isDark,
    required this.accent,
    required this.onSaved,
  });
  final Post post;
  final bool isDark;
  final Color accent;
  final void Function(Post updated) onSaved;

  @override
  ConsumerState<_PersonalRecordEditSheet> createState() => _PersonalRecordEditSheetState();
}

class _PersonalRecordEditSheetState extends ConsumerState<_PersonalRecordEditSheet> {
  late final TextEditingController _locationCtrl;
  late final TextEditingController _captionCtrl;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _locationCtrl = TextEditingController(text: widget.post.location ?? '');
    _captionCtrl = TextEditingController(text: widget.post.caption ?? '');
  }

  @override
  void dispose() {
    _locationCtrl.dispose();
    _captionCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    try {
      final newCaption = _captionCtrl.text.trim();
      final newLocation = _locationCtrl.text.trim();
      await ref.read(feedRepositoryProvider).updatePostMeta(
        postId: widget.post.id,
        caption: newCaption,
        location: newLocation,
      );
      // 로컬 화면 즉시 갱신을 위해 업데이트된 Post 반환
      final updated = widget.post.copyWith(
        caption: newCaption.isEmpty ? null : newCaption,
        location: newLocation.isEmpty ? null : newLocation,
      );
      widget.onSaved(updated);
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
            Text('장소', style: AppTextStyles.bodySm.copyWith(fontWeight: FontWeight.w600, color: sub)),
            const SizedBox(height: 8),
            TextField(
              controller: _locationCtrl,
              autofocus: true,
              style: AppTextStyles.body.copyWith(color: isDark ? Colors.white : Colors.black),
              decoration: InputDecoration(
                hintText: '예) 충주호, 소양강 등',
                hintStyle: AppTextStyles.bodySm.copyWith(color: sub),
                prefixIcon: Icon(LucideIcons.mapPin, size: AppIconSize.sm, color: sub),
                border: OutlineInputBorder(borderRadius: AppRadius.brSm, borderSide: BorderSide(color: divColor)),
                enabledBorder: OutlineInputBorder(borderRadius: AppRadius.brSm, borderSide: BorderSide(color: divColor)),
                focusedBorder: OutlineInputBorder(borderRadius: AppRadius.brSm, borderSide: BorderSide(color: accent)),
                contentPadding: const EdgeInsets.symmetric(vertical: 12, horizontal: 12),
              ),
            ),
            const SizedBox(height: 16),
            Text('메모', style: AppTextStyles.bodySm.copyWith(fontWeight: FontWeight.w600, color: sub)),
            const SizedBox(height: 8),
            TextField(
              controller: _captionCtrl,
              maxLines: 4,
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
