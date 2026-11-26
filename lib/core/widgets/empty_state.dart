import 'package:flutter/material.dart';

import '../theme/app_icon_size.dart';
import '../theme/app_text_styles.dart';

/// 빈 목록/화면 공통 위젯
class EmptyState extends StatelessWidget {
  const EmptyState({
    super.key,
    required this.icon,
    required this.message,
    this.subMessage,
    required this.subColor,
  });

  final IconData icon;
  final String message;
  final String? subMessage;
  final Color subColor;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: 72,
            height: 72,
            decoration: BoxDecoration(
              color: subColor.withValues(alpha: 0.08),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, size: AppIconSize.hero, color: subColor),
          ),
          const SizedBox(height: 16),
          Text(
            message,
            style: AppTextStyles.body
                .copyWith(fontWeight: FontWeight.w600, color: subColor),
          ),
          if (subMessage != null) ...[
            const SizedBox(height: 6),
            Text(
              subMessage!,
              style: AppTextStyles.bodySm.copyWith(color: subColor),
              textAlign: TextAlign.center,
            ),
          ],
        ],
      ),
    );
  }
}
