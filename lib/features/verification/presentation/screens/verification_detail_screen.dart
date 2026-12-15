import 'package:cached_network_image/cached_network_image.dart';
import '../../../../core/theme/app_icon_size.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons/lucide_icons.dart';
import '../../../../core/extensions/theme_extensions.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/widgets/app_snack_bar.dart';
import '../../../../core/utils/banned_error_handler.dart';
import '../../../auth/data/auth_repository.dart';
import '../../../feed/data/feed_repository.dart';
import '../../../profile/data/profile_repository.dart';
import '../../../ranking/data/ranking_repository.dart';
import '../../data/verification_model.dart';
import '../../data/verification_repository.dart';
import '../../../../core/widgets/app_app_bar.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/utils/load_error_text.dart';

class VerificationDetailScreen extends ConsumerStatefulWidget {
  const VerificationDetailScreen({super.key, required this.request});
  final VerificationRequest request;

  @override
  ConsumerState<VerificationDetailScreen> createState() =>
      _VerificationDetailScreenState();
}

class _VerificationDetailScreenState
    extends ConsumerState<VerificationDetailScreen> {
  bool _loading = false;

  String? get _userId => ref.read(currentUserProvider)?.id;

  Future<void> _vote(String vote) async {
    setState(() => _loading = true);
    try {
      final uid = _userId;
      if (uid == null) {
        AppSnackBar.error(context, '로그인이 필요합니다');
        return;
      }
      final isAdmin = await ref.read(isAdminUserProvider.future);
      if (isAdmin) {
        await ref
            .read(verificationRepositoryProvider)
            .adminResolveVerification(widget.request.id, widget.request.postId, vote);
      } else {
        await ref
            .read(verificationRepositoryProvider)
            .submitVote(widget.request.id, uid, vote);
      }
      ref.invalidate(myPendingVerificationsProvider);
      ref.invalidate(myVerificationHistoryProvider);
      // 인증 결과가 posts.review_status에 반영되므로 관련 캐시도 무효화
      ref.invalidate(myPersonalRecordsProvider);
      ref.invalidate(myProfileProvider);
      ref.invalidate(personalScoreRankingProvider);
      ref.invalidate(leagueScoreRankingProvider);
      ref.invalidate(feedPostsProvider);
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (await handleIfBanned(e)) return;
      if (mounted) AppSnackBar.error(context, actionErrorText(e, failed: '처리하지 못했어요.'));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final req = widget.request;
    final isDark = context.isDark;
    final accent = context.accentColor;
    final sub = isDark ? AppColors.textSecondary : AppColors.lightTextSub;
    final alreadyVoted = req.myVote != null;

    return Scaffold(
      appBar: const AppAppBar(title: '인증 심사'),
      body: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight: MediaQuery.of(context).size.height * 0.7,
              ),
              child: Container(
                color: isDark ? AppColors.bg : AppColors.lightBg,
                child: InteractiveViewer(
                  minScale: 1.0,
                  maxScale: 5.0,
                  clipBehavior: Clip.hardEdge,
                  child: CachedNetworkImage(
                    imageUrl: req.imageUrl,
                    fit: BoxFit.contain,
                    placeholder: (_, __) => SizedBox(
                      height: 320,
                      child: const Center(child: CircularProgressIndicator()),
                    ),
                    errorWidget: (_, __, ___) => SizedBox(
                      height: 320,
                      child: Center(
                        child: Icon(LucideIcons.imageOff, color: sub),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      CircleAvatar(
                        radius: 18,
                        backgroundImage: req.submitterAvatar.isNotEmpty
                            ? CachedNetworkImageProvider(req.submitterAvatar)
                            : null,
                        child: req.submitterAvatar.isEmpty
                            ? Text(
                                req.submitterName.isNotEmpty
                                    ? req.submitterName[0].toUpperCase()
                                    : '?',
                                style: AppTextStyles.body,
                              )
                            : null,
                      ),
                      const SizedBox(width: 10),
                      Text(
                        req.submitterName,
                        style: AppTextStyles.body.copyWith(fontWeight: FontWeight.w700),
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  if (req.length != null)
                    _InfoRow(
                      icon: LucideIcons.ruler,
                      label: '길이',
                      value: '${req.length!.toStringAsFixed(1)} cm',
                      accent: accent,
                    ),
                  if (req.weight != null)
                    _InfoRow(
                      icon: LucideIcons.scale,
                      label: '무게',
                      value: '${req.weight!.toStringAsFixed(2)} kg',
                      accent: accent,
                    ),
                  if (req.location != null && req.location!.isNotEmpty)
                    _InfoRow(
                      icon: LucideIcons.mapPin,
                      label: '위치',
                      value: req.location!,
                      accent: accent,
                    ),
                  const SizedBox(height: 28),
                  if (alreadyVoted)
                    Center(
                      child: Text(
                        req.myVote == 'approve' ? '✅ 승인 완료' : '❌ 거부 완료',
                        style: AppTextStyles.h3.copyWith(fontWeight: FontWeight.w700, color: req.myVote == 'approve'
                              ? AppColors.success
                              : AppColors.danger),
                      ),
                    )
                  else
                    Row(
                      children: [
                        Expanded(
                          // Colors.red 생짜 + 테두리 + 아이콘이었다.
                          // 거부는 글자만 빨강, 승인은 주 액션 1개 (spec §3.4).
                          child: AppButton(
                            label: '거부',
                            variant: AppButtonVariant.danger,
                            fullWidth: true,
                            loading: _loading,
                            onPressed: () => _vote('reject'),
                          ),
                        ),
                        const SizedBox(width: AppSpacing.lg),
                        Expanded(
                          child: AppButton(
                            label: '승인',
                            fullWidth: true,
                            loading: _loading,
                            onPressed: () => _vote('approve'),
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

class _InfoRow extends StatelessWidget {
  const _InfoRow({
    required this.icon,
    required this.label,
    required this.value,
    required this.accent,
  });

  final IconData icon;
  final String label;
  final String value;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Icon(icon, size: AppIconSize.sm, color: accent),
          const SizedBox(width: 8),
          Text(
            label,
            style: AppTextStyles.bodySm.copyWith(fontWeight: FontWeight.w600),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              value,
              style: AppTextStyles.bodySm,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }
}
