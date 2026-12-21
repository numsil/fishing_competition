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
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/widgets/app_tappable.dart';
import '../../../../core/utils/load_error_text.dart';

/// 기록 사진 상자의 크기. 폭을 가득 채우되, 그러면 [maxHeight] 를 넘는
/// 긴 사진은 높이를 상한에 맞추고 폭을 줄인다. [aspect] 는 가로/세로.
///
/// 사진은 이 상자 안에 자르지 않고(`BoxFit.contain`) 그린다 — 자 눈금과
/// 꼬리가 사진 끝에 걸쳐 있어서 잘리면 길이를 확인할 수 없다.
Size recordPhotoSize({
  required double width,
  required double maxHeight,
  required double aspect,
}) {
  final height = width / aspect;
  if (height <= maxHeight) return Size(width, height);
  return Size(maxHeight * aspect, maxHeight);
}

class PersonalRecordDetailScreen extends ConsumerStatefulWidget {
  const PersonalRecordDetailScreen({super.key, required this.post});
  final Post post;

  @override
  ConsumerState<PersonalRecordDetailScreen> createState() => _PersonalRecordDetailScreenState();
}

class _PersonalRecordDetailScreenState extends ConsumerState<PersonalRecordDetailScreen> {
  bool _sharing = false;
  bool _downloading = false;

  /// 옆으로 넘길 기록들 — 화면을 열 때의 앨범 목록(최신 먼저) 그대로.
  ///
  /// 처음 한 번만 읽는다. 보는 도중 보관함 사진이 올라가 목록이 바뀌어도
  /// 넘기던 순서와 보고 있던 기록이 흔들리지 않게 하려는 것이다. 목록이
  /// 아직 없거나 그 기록이 목록에 없으면 그 한 장만 보여 준다.
  late final List<Post> _records;

  /// 지금 보고 있는 쪽.
  late int _index;
  late final PageController _pageCtrl;

  @override
  void initState() {
    super.initState();
    final list = ref.read(myPersonalRecordsProvider).valueOrNull;
    final at = list?.indexWhere((p) => p.id == widget.post.id) ?? -1;
    _records = at >= 0 ? List.of(list!) : [widget.post];
    _index = at >= 0 ? at : 0;
    _pageCtrl = PageController(initialPage: _index);
  }

  @override
  void dispose() {
    _pageCtrl.dispose();
    super.dispose();
  }

  Future<void> _delete(Post post) async {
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

  /// [post] 는 메뉴를 연 순간 보고 있던 기록이다. 메뉴 뒤의 동작은 모두
  /// 그 기록에 적용한다 — 그사이 넘겨도 다른 기록을 지우거나 고치지 않게.
  void _openMoreMenu(Post post) {
    showAppActionSheet(
      context,
      items: [
        AppMenuItem(
          icon: LucideIcons.pencil,
          label: '수정하기',
          onTap: () {
            Navigator.pop(context);
            _openEditSheet(post);
          },
        ),
        AppMenuItem(
          icon: LucideIcons.send,
          label: '내 피드에 공유하기',
          onTap: () {
            Navigator.pop(context);
            _shareToFeed(post);
          },
        ),
        AppMenuItem(
          icon: LucideIcons.download,
          label: '사진 저장',
          onTap: () {
            Navigator.pop(context);
            _downloadImage(post);
          },
        ),
        const AppMenuDivider(),
        AppMenuItem(
          icon: LucideIcons.trash2,
          label: '기록 삭제',
          destructive: true,
          onTap: () {
            Navigator.pop(context);
            _delete(post);
          },
        ),
      ],
    );
  }

  void _openEditSheet(Post post) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: context.isDark ? AppColors.surface1 : AppColors.lightSurface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.lg)),
      ),
      builder: (_) => _PersonalRecordEditSheet(
        post: post,
        isDark: context.isDark,
        accent: context.accentColor,
        onSaved: (updated) {
          // 넘기는 목록에서 그 기록 자리만 바꿔 바로 보이게 한다.
          final at = _records.indexWhere((p) => p.id == updated.id);
          if (mounted && at >= 0) setState(() => _records[at] = updated);
          ref.invalidate(myPersonalRecordsProvider);
          ref.invalidate(myProfileProvider);
        },
      ),
    );
  }

  Future<void> _downloadImage(Post post) async {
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
          userKey: post.userKey,
        ),
      );
      if (mounted) AppSnackBar.success(context, '갤러리에 저장되었습니다');
    } catch (e) {
      if (mounted) AppSnackBar.error(context, actionErrorText(e, failed: '저장하지 못했어요.'));
    } finally {
      if (mounted) setState(() => _downloading = false);
    }
  }

  Future<void> _shareToFeed(Post post) async {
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
    final current = _records[_index];
    final isOwner = ref.watch(currentUserProvider)?.id == current.userId;

    return Scaffold(
      backgroundColor: bg,
      appBar: AppAppBar(
        title: _records.length > 1 ? null : '내 기록',
        titleWidget: _records.length > 1 ? _titleWithPosition() : null,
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
                    onTap: () => _openMoreMenu(current),
                  ),
        ],
      ),
      // 기록 한 장이 한 쪽이다. 옆으로 밀면 앨범 순서대로 넘어간다 —
      // 왼쪽으로 밀면 더 예전 기록, 오른쪽으로 밀면 더 최근 기록.
      body: PageView.builder(
        controller: _pageCtrl,
        itemCount: _records.length,
        onPageChanged: (i) => setState(() => _index = i),
        itemBuilder: (_, i) => _RecordPage(
          key: ValueKey(_records[i].id),
          post: _records[i],
        ),
      ),
    );
  }

  /// '내 기록  2 / 41' — 몇 번째 기록을 보고 있는지. 앨범 순서(최신 먼저).
  Widget _titleWithPosition() {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Flexible(
          child: Text(
            '내 기록',
            style: AppTextStyles.h2.copyWith(color: AppColors.textPrimary),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
        const SizedBox(width: AppSpacing.md),
        Text(
          '${_index + 1} / ${_records.length}',
          style: AppTextStyles.bodySm.copyWith(
            color: AppColors.textSecondary,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }
}

/// 기록 한 장 — 사진, 길이, 거부 안내, 장소, 시간. 옆으로 넘기는 한 쪽이고,
/// 위아래로는 이 쪽 안에서 내린다.
class _RecordPage extends StatelessWidget {
  const _RecordPage({super.key, required this.post});
  final Post post;

  @override
  Widget build(BuildContext context) {
    final sub = context.isDark ? AppColors.textSecondary : AppColors.lightTextSub;
    final hasGps = post.lat != null && post.lng != null;

    return ListView(
      children: [
        // ── 사진 ───────────────────────────────
        _RecordPhoto(post: post),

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
                          // 지도는 두 손가락 확대·축소만 받는다. 끌기(drag)를
                          // 켜면 지도가 한 손가락 끌기를 가져가서, 지도 위에서
                          // 밀 때 기록이 넘어가지 않고 화면도 안 내려간다.
                          interactionOptions: const InteractionOptions(
                            flags: InteractiveFlag.pinchZoom,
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
    );
  }

  String _formatDate(DateTime dt) {
    final l = dt.toLocal();
    String two(int n) => n.toString().padLeft(2, '0');
    return '${l.year}.${two(l.month)}.${two(l.day)} ${two(l.hour)}:${two(l.minute)}';
  }
}

/// 기록 사진. 자르지 않고 실제 모양대로 화면 폭 가득 그린다
/// ([recordPhotoSize]). 누르면 크게 보는 화면이 열린다.
///
/// 틀은 저장된 모양 값으로 먼저 잡고(없으면 3:4), 사진을 불러오면 실제
/// 가로/세로로 바꾼다. 저장 값은 올릴 때 0.8~1.91 로 묶이고(3:4 사진도
/// 0.8), 11월 말~12월 초 기록 일부는 아예 비어 있어서 그대로 믿으면 틀이
/// 사진과 어긋난다.
class _RecordPhoto extends StatefulWidget {
  const _RecordPhoto({required this.post});
  final Post post;

  @override
  State<_RecordPhoto> createState() => _RecordPhotoState();
}

class _RecordPhotoState extends State<_RecordPhoto> {
  /// 조과 사진은 대부분 휴대폰을 세워 찍는다.
  static const double _defaultAspect = 3 / 4;

  late double _aspect = _storedAspect(widget.post);
  ImageStream? _stream;
  // 못 불러온 사진은 CachedNetworkImage 가 그림 아이콘으로 보여 준다.
  // 여기서는 틀만 저장 값으로 남긴다.
  late final ImageStreamListener _listener =
      ImageStreamListener(_onImage, onError: (_, __) {});

  static double _storedAspect(Post p) {
    final r = p.aspectRatio;
    return (r == null || r <= 0) ? _defaultAspect : r;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _resolve();
  }

  @override
  void didUpdateWidget(_RecordPhoto old) {
    super.didUpdateWidget(old);
    if (old.post.imageUrl != widget.post.imageUrl) {
      _aspect = _storedAspect(widget.post);
      _resolve();
    }
  }

  /// 화면의 CachedNetworkImage 와 같은 키라 사진을 두 번 받지 않는다.
  void _resolve() {
    if (widget.post.imageUrl.isEmpty) return;
    final stream = CachedNetworkImageProvider(widget.post.imageUrl)
        .resolve(createLocalImageConfiguration(context));
    if (stream.key == _stream?.key) return;
    _stream?.removeListener(_listener);
    _stream = stream..addListener(_listener);
  }

  void _onImage(ImageInfo info, bool synchronousCall) {
    final w = info.image.width;
    final h = info.image.height;
    info.dispose();
    if (w <= 0 || h <= 0) return;
    final aspect = w / h;
    if (synchronousCall) {
      // 이미 받아 둔 사진 — 곧 이어질 그리기에서 이 값을 쓴다.
      _aspect = aspect;
    } else if (mounted && aspect != _aspect) {
      setState(() => _aspect = aspect);
    }
  }

  @override
  void dispose() {
    _stream?.removeListener(_listener);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final post = widget.post;
    final maxHeight = MediaQuery.sizeOf(context).height * 2 / 3;
    return LayoutBuilder(
      builder: (context, box) {
        final size = recordPhotoSize(
          width: box.maxWidth,
          maxHeight: maxHeight,
          aspect: _aspect,
        );
        return Center(
          child: SizedBox(
            key: ValueKey('record-photo-${post.id}'),
            width: size.width,
            height: size.height,
            child: AppTappable(
              onTap: post.imageUrl.isEmpty
                  ? null
                  : () => FullscreenImageViewer.open(
                        context,
                        urls: [post.imageUrl],
                        initialIndex: 0,
                      ),
              child: CachedNetworkImage(
                imageUrl: post.imageUrl,
                fit: BoxFit.contain,
                placeholder: (_, __) => Center(
                  child: CircularProgressIndicator(strokeWidth: 2, color: context.accentColor),
                ),
                errorWidget: (_, __, ___) => Center(
                  child: Icon(LucideIcons.image, size: 60, color: AppColors.textSecondary),
                ),
              ),
            ),
          ),
        );
      },
    );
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
