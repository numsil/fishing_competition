import 'package:flutter/material.dart';

import '../theme/app_icon_size.dart';
import '../theme/app_spacing.dart';
import '../theme/app_text_styles.dart';
import 'app_svg.dart';

/// 빈 목록/화면 공통 위젯.
///
/// [icon] 을 주지 않으면 NAKSTAR 워드마크가 대신 들어간다. 무엇이 없는지를
/// 그림으로 설명하기 어려운 자리(참가자가 없다, 조과가 없다)에 물고기 같은
/// 아이콘을 놓으면 뜻은 전하지 못하면서 빈 화면만 어수선해진다. 그럴 땐
/// 로고를 두고 설명은 글이 맡는다.
class EmptyState extends StatelessWidget {
  const EmptyState({
    super.key,
    this.icon,
    required this.message,
    this.subMessage,
    required this.subColor,
    this.footer,
  });

  /// null 이면 NAKSTAR 워드마크를 쓴다.
  final IconData? icon;
  final String message;
  final String? subMessage;
  final Color subColor;

  /// 안내 밑에 덧붙일 한 줄 (강조색 힌트 등).
  final Widget? footer;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          if (icon != null)
            Container(
              width: 72,
              height: 72,
              decoration: BoxDecoration(
                color: subColor.withValues(alpha: 0.08),
                shape: BoxShape.circle,
              ),
              child: Icon(icon, size: AppIconSize.hero, color: subColor),
            )
          else
            // 로고는 동그란 바탕을 깔지 않는다 — 가로로 긴 워드마크라
            // 원 안에 넣으면 작아져 읽히지 않는다.
            Opacity(
              opacity: 0.5,
              child: AppSvg(
                'assets/images/nakstar.svg',
                height: 24,
                color: subColor,
              ),
            ),
          const SizedBox(height: AppSpacing.xl),
          Text(
            message,
            textAlign: TextAlign.center,
            style: AppTextStyles.body
                .copyWith(fontWeight: FontWeight.w600, color: subColor),
          ),
          if (subMessage != null) ...[
            const SizedBox(height: AppSpacing.sm),
            Text(
              subMessage!,
              style: AppTextStyles.bodySm.copyWith(color: subColor),
              textAlign: TextAlign.center,
            ),
          ],
          if (footer != null) ...[
            const SizedBox(height: AppSpacing.md),
            footer!,
          ],
        ],
      ),
    );
  }
}
