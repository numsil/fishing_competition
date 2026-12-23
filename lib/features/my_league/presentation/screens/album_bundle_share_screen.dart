import 'package:cached_network_image/cached_network_image.dart';
import '../../../../core/theme/app_radius.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons/lucide_icons.dart';
import '../../../../core/extensions/theme_extensions.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/app_snack_bar.dart';
import '../../../feed/data/feed_repository.dart';
import '../../../feed/data/post_model.dart';
import '../../../profile/data/profile_repository.dart';
import '../../../../core/widgets/app_app_bar.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/theme/app_icon_size.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/widgets/app_tappable.dart';
import '../../../../core/utils/load_error_text.dart';
import '../../../../core/utils/measure_input.dart';

class AlbumBundleShareScreen extends ConsumerStatefulWidget {
  const AlbumBundleShareScreen({super.key, required this.posts});

  /// 선택 순서대로 전달된 포스트 목록 (최대 5개)
  final List<Post> posts;

  @override
  ConsumerState<AlbumBundleShareScreen> createState() =>
      _AlbumBundleShareScreenState();
}

class _AlbumBundleShareScreenState
    extends ConsumerState<AlbumBundleShareScreen> {
  final _captionCtrl = TextEditingController();
  final _locationCtrl = TextEditingController();
  final _lengthCtrl = TextEditingController();
  final _weightCtrl = TextEditingController();
  bool _sharing = false;

  @override
  void initState() {
    super.initState();
    // 첫 번째 선택 사진의 메타데이터로 초기값 채움
    final first = widget.posts.first;
    if (first.location != null && first.location!.isNotEmpty) {
      _locationCtrl.text = first.location!;
    }
    if (first.length != null) {
      _lengthCtrl.text = first.length.toString();
    }
    if (first.weight != null) {
      _weightCtrl.text = first.weight.toString();
    }
  }

  @override
  void dispose() {
    _captionCtrl.dispose();
    _locationCtrl.dispose();
    _lengthCtrl.dispose();
    _weightCtrl.dispose();
    super.dispose();
  }

  Future<void> _share() async {
    if (_sharing) return;

    // 길이·무게는 비워 둬도 되는 칸이지만, 적었다면 제대로 적혀야 한다.
    // 쉼표 사고(42,5 → 425)와 오타를 여기서 잡는다.
    final lengthVal = parseMeasure(_lengthCtrl.text);
    final weightVal = parseMeasure(_weightCtrl.text);
    final measureErr =
        measureRangeError(lengthVal, isWeight: false, required: false) ??
            measureRangeError(weightVal, isWeight: true, required: false);
    if (measureErr != null) {
      AppSnackBar.warning(context, measureErr);
      return;
    }

    setState(() => _sharing = true);
    try {
      await ref.read(feedRepositoryProvider).shareMultiplePostsToFeed(
        posts: widget.posts,
        caption: _captionCtrl.text.trim().isEmpty
            ? null
            : _captionCtrl.text.trim(),
        location: _locationCtrl.text.trim().isEmpty
            ? null
            : _locationCtrl.text.trim(),
        length: lengthVal,
        weight: weightVal,
        // 리그 태그는 없앴다(계획 결정 15). 손으로 적은 길이로 리그 글을
        // 만들면 카메라 전용 규칙과 촬영 시각 확인을 비켜 가므로, 묶음
        // 공유는 항상 일반 피드로 보낸다.
        leagueId: null,
      );
      ref.invalidate(feedPostsProvider);
      ref.invalidate(myPostsProvider);
      if (mounted) {
        Navigator.of(context).pop(true); // true = 공유 성공
      }
    } catch (e) {
      if (mounted) {
        setState(() => _sharing = false);
        AppSnackBar.error(context, actionErrorText(e, failed: '공유하지 못했어요.'));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = context.isDark;
    final accent = context.accentColor;
    final bg = isDark ? AppColors.bg : Colors.white;
    final sub = isDark ? AppColors.textSecondary : AppColors.lightTextSub;
    final divColor = isDark ? AppColors.surface3 : AppColors.lightDivider;
    final textColor = isDark ? Colors.white : Colors.black;
    final isMulti = widget.posts.length > 1;

    return Scaffold(
      backgroundColor: bg,
      appBar: AppAppBar(
        title: '피드에 공유',
        leadingEnabled: !_sharing,
        actions: [
          AppButton(
            label: '공유',
            size: AppButtonSize.sm,
            variant: AppButtonVariant.quiet,
            loading: _sharing,
            onPressed: _sharing ? null : _share,
          ),
        ],
      ),
      body: AppTappable(
        onTap: () => FocusScope.of(context).unfocus(),
        child: ListView(
          padding: EdgeInsets.only(
              bottom: MediaQuery.of(context).viewInsets.bottom + 40),
          children: [
            // ── 사진 썸네일 스트립 (2장 이상일 때) ──
            if (isMulti) ...[
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 0, 8),
                child: Row(children: [
                  Text(
                    '선택된 사진 ${widget.posts.length}/5',
                    style: AppTextStyles.bodySm.copyWith(fontWeight: FontWeight.w700, color: textColor),
                  ),
                ]),
              ),
              SizedBox(
                height: 96,
                child: ListView.builder(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 0),
                  itemCount: widget.posts.length,
                  itemBuilder: (_, i) {
                    final post = widget.posts[i];
                    return Stack(
                      children: [
                        Container(
                          width: 60,
                          height: 75,
                          margin: const EdgeInsets.only(right: 8),
                          decoration: BoxDecoration(
                            borderRadius: AppRadius.brSm,
                            border: Border.all(
                              color: i == 0 ? accent : divColor,
                              width: i == 0 ? 2 : 1,
                            ),
                          ),
                          child: ClipRRect(
                            borderRadius: AppRadius.brXs,
                            child: CachedNetworkImage(
                              imageUrl: post.imageUrl,
                              fit: BoxFit.cover,
                              errorWidget: (_, __, ___) => Container(
                                color: isDark
                                    ? AppColors.surface2
                                    : AppColors.lightDivider,
                                child: Icon(LucideIcons.image,
                                    size: AppIconSize.md, color: sub),
                              ),
                            ),
                          ),
                        ),
                        if (i == 0)
                          Positioned(
                            bottom: 4,
                            left: 4,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 5, vertical: 2),
                              decoration: BoxDecoration(
                                color: accent,
                                borderRadius: AppRadius.brXs,
                              ),
                              child: Text('대표',
                                  style: AppTextStyles.label.copyWith(color: Colors.black)),
                            ),
                          ),
                      ],
                    );
                  },
                ),
              ),
              const Divider(height: 1),
            ],

            // ── 첫 번째 썸네일 + 캡션 ──
            Padding(
              padding: const EdgeInsets.all(14),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Stack(
                    children: [
                      ClipRRect(
                        borderRadius: AppRadius.brXs,
                        child: SizedBox(
                          width: 72,
                          height: 72,
                          child: CachedNetworkImage(
                            imageUrl: widget.posts.first.imageUrl,
                            fit: BoxFit.cover,
                            errorWidget: (_, __, ___) => Container(
                              color: isDark
                                  ? AppColors.surface2
                                  : AppColors.lightDivider,
                              child: Icon(LucideIcons.image,
                                  size: 28, color: sub),
                            ),
                          ),
                        ),
                      ),
                      if (isMulti)
                        Positioned(
                          bottom: 4,
                          right: 4,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 5, vertical: 2),
                            decoration: BoxDecoration(
                              color: Colors.black.withValues(alpha: 0.65),
                              borderRadius: AppRadius.brXs,
                            ),
                            child: Text(
                              '+${widget.posts.length - 1}',
                              style: AppTextStyles.label.copyWith(color: Colors.white),
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: ClipRect(
                      child: TextField(
                        controller: _captionCtrl,
                        maxLines: 5,
                        minLines: 3,
                        autofocus: true,
                        style: AppTextStyles.body.copyWith(color: textColor),
                        decoration: InputDecoration(
                          hintText: '문구를 작성하세요...',
                          hintStyle: AppTextStyles.body.copyWith(color: sub),
                          border: InputBorder.none,
                          contentPadding: const EdgeInsets.only(top: 2),
                          isDense: true,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),

            const Divider(height: 1),

            // ── 위치 추가 ──
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              child: TextField(
                controller: _locationCtrl,
                style: AppTextStyles.body.copyWith(color: textColor),
                decoration: InputDecoration(
                  hintText: '위치 추가',
                  hintStyle: AppTextStyles.body.copyWith(color: sub),
                  border: InputBorder.none,
                  suffixIcon:
                      Icon(LucideIcons.mapPin, color: sub, size: AppIconSize.md),
                  contentPadding: const EdgeInsets.symmetric(vertical: 12),
                  isDense: true,
                ),
              ),
            ),

            const Divider(height: 1),
            const SizedBox(height: 20),

            // ── 길이 / 무게 ──
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('길이 (cm)',
                            style: AppTextStyles.bodySm.copyWith(fontWeight: FontWeight.w700, color: textColor)),
                        const SizedBox(height: 8),
                        TextField(
                          controller: _lengthCtrl,
                          keyboardType: const TextInputType.numberWithOptions(
                              decimal: true),
                          inputFormatters: measureInputFormatters(),
                          style: AppTextStyles.body.copyWith(color: textColor),
                          decoration: InputDecoration(
                            hintText: '예) 42.5',
                            hintStyle: AppTextStyles.body.copyWith(color: sub),
                            contentPadding: const EdgeInsets.symmetric(
                                horizontal: 12, vertical: 10),
                            isDense: true,
                            border: OutlineInputBorder(
                                borderRadius: AppRadius.brSm,
                                borderSide: BorderSide(color: divColor)),
                            enabledBorder: OutlineInputBorder(
                                borderRadius: AppRadius.brSm,
                                borderSide: BorderSide(color: divColor)),
                            focusedBorder: OutlineInputBorder(
                                borderRadius: AppRadius.brSm,
                                borderSide: BorderSide(color: accent)),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('무게 (g)',
                            style: AppTextStyles.bodySm.copyWith(fontWeight: FontWeight.w700, color: textColor)),
                        const SizedBox(height: 8),
                        TextField(
                          controller: _weightCtrl,
                          keyboardType: const TextInputType.numberWithOptions(
                              decimal: true),
                          inputFormatters: measureInputFormatters(),
                          style: AppTextStyles.body.copyWith(color: textColor),
                          decoration: InputDecoration(
                            hintText: '예) 980',
                            hintStyle: AppTextStyles.body.copyWith(color: sub),
                            contentPadding: const EdgeInsets.symmetric(
                                horizontal: 12, vertical: 10),
                            isDense: true,
                            border: OutlineInputBorder(
                                borderRadius: AppRadius.brSm,
                                borderSide: BorderSide(color: divColor)),
                            enabledBorder: OutlineInputBorder(
                                borderRadius: AppRadius.brSm,
                                borderSide: BorderSide(color: divColor)),
                            focusedBorder: OutlineInputBorder(
                                borderRadius: AppRadius.brSm,
                                borderSide: BorderSide(color: accent)),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 20),
            const Divider(height: 1),

            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              child: Row(children: [
                Text('공개 범위',
                    style: AppTextStyles.body.copyWith(color: textColor)),
                const Spacer(),
                Text('전체 공개',
                    style: AppTextStyles.body.copyWith(color: sub)),
                const SizedBox(width: 4),
                Icon(LucideIcons.chevronRight,
                    size: AppIconSize.sm, color: sub),
              ]),
            ),
            const Divider(height: 1),
          ],
        ),
      ),
    );
  }
}
