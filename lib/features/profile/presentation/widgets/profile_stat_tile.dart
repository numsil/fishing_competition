import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_icon_size.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/stat_block.dart';

/// 프로필 상단의 통계 4칸 (리그참가 · 우승 · 런커 · 받은좋아요).
///
/// 폐기된 `StatBox` 를 대체한다. `StatBox` 는 테두리 1px 로 경계를
/// 만들었는데, Phase 6 은 테두리 대신 면을 한 단계 올린다 — 그래서
/// `AppCard`(surface1) 안에 숫자를 담는다.
///
/// 내 프로필과 남의 프로필 두 화면이 같은 모양을 쓰므로 feature 안의
/// 공용 위젯으로 둔다. core/widgets 로 올리지 않는다 — 프로필 전용이다.
class ProfileStatTile extends StatelessWidget {
  const ProfileStatTile({
    super.key,
    required this.icon,
    required this.value,
    required this.label,
  });

  final IconData icon;
  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: AppCard(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Column(
          children: [
            Icon(icon, size: AppIconSize.md, color: AppColors.textSecondary),
            const SizedBox(height: 6),
            StatBlock(
              value: value,
              label: label,
              emphasis: StatEmphasis.tertiary,
              crossAxisAlignment: CrossAxisAlignment.center,
            ),
          ],
        ),
      ),
    );
  }
}
