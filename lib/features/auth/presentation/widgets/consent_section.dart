import 'package:flutter/material.dart';

import '../../../../core/extensions/theme_extensions.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_radius.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/widgets/app_tappable.dart';

/// 가입 약관 동의 묶음. 이메일 가입 화면과 구글·애플 가입 추가 정보 화면이 같이 쓴다.
class ConsentSection extends StatelessWidget {
  const ConsentSection({
    super.key,
    required this.agreeAll,
    required this.agreeTerms,
    required this.agreePrivacy,
    required this.agreeAge,
    required this.agreeMarketing,
    required this.onAgreeAll,
    required this.onAgreeTerms,
    required this.onAgreePrivacy,
    required this.onAgreeAge,
    required this.onAgreeMarketing,
    required this.onTapTerms,
    required this.onTapPrivacy,
  });

  final bool agreeAll;
  final bool agreeTerms;
  final bool agreePrivacy;
  final bool agreeAge;
  final bool agreeMarketing;
  final ValueChanged<bool?> onAgreeAll;
  final ValueChanged<bool?> onAgreeTerms;
  final ValueChanged<bool?> onAgreePrivacy;
  final ValueChanged<bool?> onAgreeAge;
  final ValueChanged<bool?> onAgreeMarketing;
  final VoidCallback onTapTerms;
  final VoidCallback onTapPrivacy;

  @override
  Widget build(BuildContext context) {
    final isDark = context.isDark;

    return Container(
      decoration: BoxDecoration(
        color: isDark ? AppColors.surface1 : AppColors.lightSurface,
        borderRadius: AppRadius.brSm,
      ),
      child: Column(
        children: [
          _ConsentRow(
            value: agreeAll,
            onChanged: onAgreeAll,
            label: '전체 동의',
            bold: true,
          ),
          const Divider(height: 1),
          _ConsentRow(
            value: agreeAge,
            onChanged: onAgreeAge,
            label: '[필수] 만 14세 이상입니다',
          ),
          const Divider(height: 1, indent: 12, endIndent: 12),
          _ConsentRow(
            value: agreeTerms,
            onChanged: onAgreeTerms,
            label: '[필수] 서비스 이용약관 동의',
            trailingLabel: '보기',
            onTrailingTap: onTapTerms,
          ),
          const Divider(height: 1, indent: 12, endIndent: 12),
          _ConsentRow(
            value: agreePrivacy,
            onChanged: onAgreePrivacy,
            label: '[필수] 개인정보 수집·이용 동의',
            trailingLabel: '보기',
            onTrailingTap: onTapPrivacy,
          ),
          const Divider(height: 1, indent: 12, endIndent: 12),
          _ConsentRow(
            value: agreeMarketing,
            onChanged: onAgreeMarketing,
            label: '[선택] 마케팅 정보 수신 동의',
          ),
        ],
      ),
    );
  }
}

class _ConsentRow extends StatelessWidget {
  const _ConsentRow({
    required this.value,
    required this.onChanged,
    required this.label,
    this.bold = false,
    this.trailingLabel,
    this.onTrailingTap,
  });

  final bool value;
  final ValueChanged<bool?> onChanged;
  final String label;
  final bool bold;
  final String? trailingLabel;
  final VoidCallback? onTrailingTap;

  @override
  Widget build(BuildContext context) {
    return AppTappable(
      onTap: () => onChanged(!value),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        child: Row(
          children: [
            Checkbox(
              value: value,
              onChanged: onChanged,
              materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
              visualDensity: VisualDensity.compact,
            ),
            Expanded(
              child: Text(
                label,
                style: AppTextStyles.bodySm.copyWith(fontWeight: bold ? FontWeight.w700 : FontWeight.w500),
              ),
            ),
            if (trailingLabel != null)
              TextButton(
                onPressed: onTrailingTap,
                style: TextButton.styleFrom(
                  minimumSize: const Size(40, 32),
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                ),
                child: Text(
                  trailingLabel!,
                  style: AppTextStyles.bodySm.copyWith(color: context.accentColor, decoration: TextDecoration.underline),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
