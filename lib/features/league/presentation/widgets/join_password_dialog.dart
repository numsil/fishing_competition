import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../../../core/extensions/theme_extensions.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_icon_size.dart';
import '../../../../core/theme/app_radius.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_text_field.dart';

/// 비공개 리그의 참가 비밀번호를 묻는다. 취소하면 null.
Future<String?> showJoinPasswordDialog(BuildContext context) {
  return showDialog<String>(
    context: context,
    builder: (ctx) => const _JoinPasswordDialog(),
  );
}

class _JoinPasswordDialog extends StatefulWidget {
  const _JoinPasswordDialog();

  @override
  State<_JoinPasswordDialog> createState() => _JoinPasswordDialogState();
}

class _JoinPasswordDialogState extends State<_JoinPasswordDialog> {
  final _ctrl = TextEditingController();

  /// 빈 값이면 '참가' 를 누를 수 없게 한다. 눌러 봐야 서버가 거절한다.
  bool _canSubmit = false;

  @override
  void initState() {
    super.initState();
    _ctrl.addListener(() {
      final can = _ctrl.text.trim().isNotEmpty;
      if (can != _canSubmit) setState(() => _canSubmit = can);
    });
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  void _submit() {
    final pw = _ctrl.text.trim();
    if (pw.isEmpty) return;
    Navigator.of(context).pop(pw);
  }

  @override
  Widget build(BuildContext context) {
    final isDark = context.isDark;
    final sub = isDark ? AppColors.textSecondary : AppColors.lightTextSub;

    return Dialog(
      backgroundColor: isDark ? AppColors.surface1 : AppColors.lightSurface,
      shape: const RoundedRectangleBorder(borderRadius: AppRadius.brXl),
      insetPadding: const EdgeInsets.symmetric(horizontal: AppSpacing.xxl),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.xxl),
        child: Column(
          // 내용만큼만. 다이얼로그가 화면 끝까지 늘어나지 않게 한다.
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(LucideIcons.lock,
                    size: AppIconSize.sm, color: context.accentColor),
                const SizedBox(width: AppSpacing.md),
                Text('비밀번호를 넣어주세요',
                    style: AppTextStyles.body
                        .copyWith(fontWeight: FontWeight.w700)),
              ],
            ),
            const SizedBox(height: AppSpacing.xs),
            Text(
              '개설자에게 받은 번호입니다.',
              style: AppTextStyles.bodySm.copyWith(color: sub),
            ),
            const SizedBox(height: AppSpacing.xxl),

            // 비번은 짧은 숫자·글자 몇 개다. 가운데로 모으고 자간을 벌려
            // 한 글자씩 또렷하게 보이게 한다.
            AppTextField(
              controller: _ctrl,
              hint: '••••',
              autofocus: true,
              maxLength: 20,
              textAlign: TextAlign.center,
              textInputAction: TextInputAction.done,
              onSubmitted: (_) => _submit(),
              inputFormatters: [
                // 앞뒤 공백은 서버에서 잘리므로 애초에 못 넣게 한다.
                FilteringTextInputFormatter.deny(RegExp(r'\s')),
              ],
            ),
            const SizedBox(height: AppSpacing.xl),

            Row(
              children: [
                Expanded(
                  child: AppButton(
                    label: '취소',
                    variant: AppButtonVariant.quiet,
                    // Expanded 가 폭을 주므로 버튼도 그 폭을 다 쓴다.
                    fullWidth: true,
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ),
                const SizedBox(width: AppSpacing.lg),
                Expanded(
                  child: AppButton(
                    label: '참가',
                    fullWidth: true,
                    onPressed: _canSubmit ? _submit : null,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// 서버가 돌려준 코드를 사람이 읽을 문장으로.
///
/// 코드를 그대로 보여 주면 `not_recruiting` 같은 글자가 사용자에게 뜬다.
String joinPasswordMessage(String code) {
  switch (code) {
    case 'wrong':
      return '비밀번호가 맞지 않아요.';
    case 'full':
      return '정원이 다 찼어요.';
    case 'not_recruiting':
      return '이미 시작했거나 끝난 리그예요.';
    case 'no_password':
      // 비번 없이 만들어진 옛 비공개 리그. 지금은 개설할 때 비번이
      // 필수라 새로 생기지 않는다.
      return '아직 참가 비밀번호가 없는 리그예요. 개설자에게 문의해주세요.';
    case 'not_found':
      return '리그를 찾을 수 없어요.';
    case 'already':
      return '이미 참가 중이에요.';
    case 'joined':
      return '참가했습니다!';
    default:
      return '참가하지 못했어요. 잠시 뒤 다시 시도해주세요.';
  }
}
