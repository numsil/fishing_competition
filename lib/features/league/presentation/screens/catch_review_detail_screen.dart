import 'package:cached_network_image/cached_network_image.dart';
import '../../../../core/theme/app_radius.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons/lucide_icons.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_snack_bar.dart';
import '../../../../core/utils/banned_error_handler.dart';
import '../../../../core/extensions/theme_extensions.dart';
import '../../../../core/utils/address_utils.dart';
import '../../../feed/data/post_model.dart';
import '../../../ranking/data/score_cache_invalidation.dart';
import '../../data/league_repository.dart';
import '../widgets/measure_edit_dialog.dart';
import '../../../../core/widgets/app_app_bar.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/theme/app_icon_size.dart';
import '../../../../core/utils/load_error_text.dart';

class CatchReviewDetailScreen extends ConsumerStatefulWidget {
  const CatchReviewDetailScreen({
    super.key,
    required this.post,
    required this.leagueId,
  });

  final Post post;
  final String leagueId;

  @override
  ConsumerState<CatchReviewDetailScreen> createState() =>
      _CatchReviewDetailScreenState();
}

class _CatchReviewDetailScreenState
    extends ConsumerState<CatchReviewDetailScreen> {
  late Post _post;
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    _post = widget.post;
  }

  bool get _isHeld => _post.reviewStatus == 'held';

  /// 무게 규칙 리그 여부. 리그 조과 등록은 길이·무게 중 하나만 채우므로
  /// 글 자체로 판별할 수 있다 (rule을 화면까지 전달하지 않아도 된다).
  bool get _isWeightRule => _post.weight != null && _post.length == null;

  String get _unit => _isWeightRule ? 'g' : 'cm';

  double? get _currentValue => _isWeightRule ? _post.weight : _post.length;

  double? get _originalValue =>
      _isWeightRule ? _post.originalWeight : _post.originalLength;

  String _formatValue(double v) =>
      _isWeightRule ? v.toStringAsFixed(0) : v.toStringAsFixed(1);

  Future<void> _editMeasure() async {
    final current = _currentValue;

    final value = await showDialog<double>(
      context: context,
      builder: (_) => MeasureEditDialog(
        currentValue: current,
        isWeight: _isWeightRule,
      ),
    );

    if (value == null || value == current) return;

    setState(() => _loading = true);
    try {
      final result = await ref
          .read(leagueRepositoryProvider)
          .editCatchMeasure(_post.id, value);
      setState(() {
        _post = _post.copyWith(
          length: result.length,
          weight: result.weight,
          score: result.score,
          isLunker: result.isLunker,
          originalLength: _post.originalLength ?? _post.length,
          originalWeight: _post.originalWeight ?? _post.weight,
        );
      });
      ref.invalidate(leagueCatchesForReviewProvider(widget.leagueId));
      ref.invalidate(leagueRankingProvider(widget.leagueId));
      ref.invalidate(leagueUserPostsProvider(widget.leagueId, _post.userId));
      invalidateScoreCaches(ref);
      if (mounted) AppSnackBar.success(context, '수정되었습니다');
    } catch (e) {
      if (await handleIfBanned(e)) return;
      if (mounted) AppSnackBar.error(context, catchMeasureErrorMessage(e));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _toggleHold() async {
    setState(() => _loading = true);
    try {
      if (_isHeld) {
        await ref.read(leagueRepositoryProvider).unholdPost(_post.id);
        setState(() => _post = _post.copyWith(reviewStatus: 'approved'));
      } else {
        await ref.read(leagueRepositoryProvider).holdPost(_post.id);
        setState(() => _post = _post.copyWith(reviewStatus: 'held'));
      }
      ref.invalidate(leagueCatchesForReviewProvider(widget.leagueId));
      ref.invalidate(leagueRankingProvider(widget.leagueId));
      invalidateScoreCaches(ref);
    } catch (e) {
      if (await handleIfBanned(e)) return;
      if (mounted) AppSnackBar.error(context, actionErrorText(e, failed: '처리하지 못했어요.'));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = context.isDark;
    final accent = context.accentColor;
    final sub = isDark ? AppColors.textSecondary : AppColors.lightTextSub;

    return Scaffold(
      backgroundColor: AppColors.bg,
      appBar: AppAppBar(
        title: _post.username,
        actions: [
          if (_isHeld)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: AppColors.danger.withValues(alpha: 0.2),
                borderRadius: AppRadius.brXs,
              ),
              child: Text(
                '보류 중',
                style: AppTextStyles.label
                    .copyWith(color: AppColors.danger),
              ),
            ),
        ],
      ),
      body: Column(
        children: [
          // ── 사진 ──────────────────────────────────────
          Expanded(
            child: InteractiveViewer(
              minScale: 0.8,
              maxScale: 4.0,
              child: Center(
                child: CachedNetworkImage(
                  imageUrl: _post.imageUrl,
                  fit: BoxFit.contain,
                  placeholder: (_, __) =>
                      const Center(child: CircularProgressIndicator()),
                  errorWidget: (_, __, ___) => const Icon(
                    LucideIcons.imageOff,
                    size: 64,
                    color: Colors.white38,
                  ),
                ),
              ),
            ),
          ),

          // ── 하단 정보 + 버튼 ──────────────────────────
          Container(
            color: isDark ? AppColors.surface1 : Colors.white,
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // 조과 정보
                Row(
                  children: [
                    Text(
                      DateFormat('yyyy.MM.dd HH:mm').format(_post.createdAt.toLocal()),
                      style: AppTextStyles.bodySm.copyWith(color: sub),
                    ),
                  ],
                ),
                // 찍은 곳 — 촬영 시각 바로 밑에 (2026-12-25).
                if (catchPlaceText(_post.location, _post.lat, _post.lng)
                    case final place?) ...[
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      Icon(LucideIcons.mapPin, size: AppIconSize.xs, color: sub),
                      const SizedBox(width: 4),
                      Expanded(
                        child: Text(place,
                            style: AppTextStyles.bodySm.copyWith(color: sub)),
                      ),
                    ],
                  ),
                ],
                const SizedBox(height: 8),
                Row(
                  children: [
                    if (_post.length != null) ...[
                      Icon(LucideIcons.ruler, size: AppIconSize.xs, color: sub),
                      const SizedBox(width: 4),
                      Text(
                        '${_post.length!.toStringAsFixed(1)}cm',
                        style: AppTextStyles.h2,
                      ),
                      const SizedBox(width: 16),
                    ],
                    if (_post.weight != null) ...[
                      Icon(LucideIcons.scale, size: AppIconSize.xs, color: sub),
                      const SizedBox(width: 4),
                      Text(
                        '${_post.weight!.toStringAsFixed(0)}g',
                        style: AppTextStyles.h2,
                      ),
                    ],
                    const Spacer(),
                    // 수치 수정 (호스트/어드민만 이 화면에 진입한다)
                    TextButton.icon(
                      onPressed: _loading ? null : _editMeasure,
                      icon: Icon(LucideIcons.pencil, size: AppIconSize.sm, color: accent),
                      label: Text(
                        '수정',
                        style: AppTextStyles.bodySm.copyWith(fontWeight: FontWeight.w700, color: accent),
                      ),
                      style: TextButton.styleFrom(
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        minimumSize: const Size(0, 32),
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                    ),
                  ],
                ),
                // 수정된 글이면 참가자가 올린 최초 값을 호스트에게만 보여준다
                if (_originalValue != null) ...[
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      Icon(LucideIcons.history, size: AppIconSize.xs, color: sub),
                      const SizedBox(width: 4),
                      Text(
                        '원래 ${_formatValue(_originalValue!)}$_unit (수정됨)',
                        style: AppTextStyles.bodySm.copyWith(color: sub),
                      ),
                    ],
                  ),
                ],
                if (_post.caption != null && _post.caption!.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Text(
                    _post.caption!,
                    style: AppTextStyles.bodySm.copyWith(color: sub),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
                const SizedBox(height: 16),
                // 보류 / 해지 버튼
                // 보류는 파괴적 액션이지만 최종 확인 다이얼로그가 아니므로
                // 빨간 채움이 아니라 danger(중성 면 + 빨간 글자)를 쓴다.
                AppButton(
                  label: _isHeld ? '보류 해지' : '보류 처리',
                  variant: _isHeld
                      ? AppButtonVariant.secondary
                      : AppButtonVariant.danger,
                  fullWidth: true,
                  loading: _loading,
                  onPressed: _toggleHold,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
