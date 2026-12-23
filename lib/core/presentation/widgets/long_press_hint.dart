import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../theme/app_colors.dart';
import '../../theme/app_radius.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_text_styles.dart';
import '../../widgets/app_tappable.dart';

const _seenKey = 'catch_box.long_press_hint_seen';

/// 길게 누르기 안내를 띄울 차례인가. 처음 한 번만 true 를 주고 곧바로
/// 기록한다(띄우다 앱이 꺼져도 다시 띄우지 않는다). 읽지 못하면 false.
Future<bool> takeLongPressHintTurn() async {
  try {
    final prefs = await SharedPreferences.getInstance();
    if (prefs.getBool(_seenKey) ?? false) return false;
    await prefs.setBool(_seenKey, true);
    return true;
  } catch (e) {
    debugPrint('[LongPressHint] 안내 기록을 읽지 못함: $e');
    return false;
  }
}

/// 가운데 버튼 위에 처음 한 번 띄우는 말풍선 (스펙 §5-5). MainScreen 전용.
/// 겉으로 안 보이는 기능이라 알려 준다. 누르면 닫힌다.
class LongPressHint extends StatelessWidget {
  const LongPressHint({super.key, required this.onDismiss});

  final VoidCallback onDismiss;

  static const double _tail = 10;

  @override
  Widget build(BuildContext context) {
    return AppTappable(
      onTap: onDismiss,
      radius: AppRadius.brSm,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          DecoratedBox(
            decoration: const BoxDecoration(
              color: AppColors.accent,
              borderRadius: AppRadius.brSm,
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.lg, vertical: AppSpacing.md),
              child: Text(
                '길게 누르면 바로 촬영',
                style: AppTextStyles.bodySm.copyWith(
                  color: AppColors.onAccent,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
          // 꼬리: 아래 가운데 버튼을 가리킨다. 반쯤 말풍선에 겹친다.
          Transform.translate(
            offset: const Offset(0, -_tail / 2),
            child: Transform.rotate(
              angle: math.pi / 4,
              child: const SizedBox(
                width: _tail,
                height: _tail,
                child: ColoredBox(color: AppColors.accent),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
