import 'package:flutter/material.dart';
import '../../../../core/theme/app_radius.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/extensions/theme_extensions.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_snack_bar.dart';
import '../../../../core/utils/banned_error_handler.dart';
import '../../data/report_repository.dart';
import 'package:lucide_icons/lucide_icons.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/app_tappable.dart';
import '../../../../core/theme/app_icon_size.dart';
import '../../../../core/utils/load_error_text.dart';

const _reasons = <String>[
  '음란물·선정성',
  '욕설·혐오 표현',
  '스팸·광고',
  '저작권 침해',
  '기타',
];

class ReportReasonSheet extends ConsumerStatefulWidget {
  const ReportReasonSheet(
      {super.key,
      this.postId,
      this.commentId,
      this.parentPostId,
      this.marketplaceItemId})
      : assert(postId != null || commentId != null || marketplaceItemId != null);
  final String? postId;
  final String? commentId;     // 댓글 신고 대상
  final String? parentPostId;  // 댓글 신고 시 부모 게시물(맥락용)
  final String? marketplaceItemId; // 중고거래 매물 신고 대상

  bool get isComment => commentId != null;
  bool get isMarketplace => marketplaceItemId != null;

  static Future<void> show(BuildContext context, String postId) {
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => ReportReasonSheet(postId: postId),
    );
  }

  static Future<void> showForMarketplace(BuildContext context, String itemId) {
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => ReportReasonSheet(marketplaceItemId: itemId),
    );
  }

  static Future<void> showForComment(
    BuildContext context,
    String commentId, {
    String? postId,
  }) {
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => ReportReasonSheet(commentId: commentId, parentPostId: postId),
    );
  }

  @override
  ConsumerState<ReportReasonSheet> createState() => _ReportReasonSheetState();
}

class _ReportReasonSheetState extends ConsumerState<ReportReasonSheet> {
  String? _selected;
  bool _submitting = false;

  Future<void> _submit() async {
    final reason = _selected;
    if (reason == null) return;
    setState(() => _submitting = true);
    try {
      if (widget.isMarketplace) {
        await ref.read(reportRepositoryProvider).reportMarketplaceItem(
              itemId: widget.marketplaceItemId!,
              reason: reason,
            );
      } else if (widget.isComment) {
        await ref.read(reportRepositoryProvider).reportComment(
              commentId: widget.commentId!,
              postId: widget.parentPostId,
              reason: reason,
            );
      } else {
        await ref.read(reportRepositoryProvider).reportPost(
              postId: widget.postId!,
              reason: reason,
            );
      }
      if (!mounted) return;
      Navigator.pop(context);
      AppSnackBar.success(context, '신고가 접수되었습니다');
    } on AlreadyReportedException {
      if (!mounted) return;
      Navigator.pop(context);
      AppSnackBar.warning(
          context,
          widget.isMarketplace
              ? '이미 신고한 매물입니다'
              : widget.isComment
                  ? '이미 신고한 댓글입니다'
                  : '이미 신고한 게시물입니다');
    } on NotAuthenticatedException {
      if (!mounted) return;
      AppSnackBar.error(context, '로그인이 필요합니다');
      setState(() => _submitting = false);
    } catch (e) {
      if (await handleIfBanned(e)) return;
      if (!mounted) return;
      AppSnackBar.error(context, actionErrorText(e, failed: '신고를 접수하지 못했어요.'));
      setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = context.isDark;
    final bg = isDark ? AppColors.surface1 : AppColors.lightSurface;
    final textColor = isDark ? Colors.white : Colors.black;
    final subColor =
        isDark ? AppColors.textSecondary : AppColors.lightTextSub;

    return Container(
      decoration: BoxDecoration(
        color: bg,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(AppRadius.lg)),
      ),
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 36,
                  height: 4,
                  decoration: BoxDecoration(
                    color: isDark
                        ? AppColors.surface3
                        : AppColors.lightDivider,
                    borderRadius: AppRadius.brXs,
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                '신고 사유 선택',
                style: AppTextStyles.h3.copyWith(color: textColor),
              ),
              const SizedBox(height: 4),
              Text(
                '신고 내용은 운영팀이 검토 후 처리합니다.',
                style: AppTextStyles.bodySm.copyWith(color: subColor),
              ),
              const SizedBox(height: 16),
              for (final r in _reasons) ...[
                _ReasonTile(
                  label: r,
                  selected: _selected == r,
                  textColor: textColor,
                  onTap: _submitting
                      ? null
                      : () => setState(() => _selected = r),
                ),
                const Divider(height: 1),
              ],
              const SizedBox(height: 16),
              AppButton(
                fullWidth: true,
                label: '신고 제출',
                variant: AppButtonVariant.destructive,
                onPressed:
                    (_selected == null || _submitting) ? null : _submit,
                loading: _submitting,
              ),
              const SizedBox(height: 8),
              AppButton(
                fullWidth: true,
                label: '취소',
                variant: AppButtonVariant.ghost,
                onPressed:
                    _submitting ? null : () => Navigator.pop(context),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ReasonTile extends StatelessWidget {
  const _ReasonTile({
    required this.label,
    required this.selected,
    required this.textColor,
    required this.onTap,
  });
  final String label;
  final bool selected;
  final Color textColor;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final accent = context.accentColor;
    return AppTappable(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 4),
        child: Row(
          children: [
            Icon(
              selected ? LucideIcons.circleDot : LucideIcons.circle,
              color: selected ? accent : textColor.withValues(alpha: 0.4),
              size: AppIconSize.lg,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                label,
                style: AppTextStyles.body.copyWith(color: textColor),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
