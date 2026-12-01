import 'package:flutter/material.dart';

/// 그림자 토큰.
///
/// 깊이는 surface 3단으로 표현한다. 섀도우는 **모달과 상단 배너
/// 2곳만** 쓴다 (spec 4.6). 일반 카드에 그림자를 넣지 않는다.
class AppElevation {
  AppElevation._();

  /// 다이얼로그 / 바텀시트. 모달이 떠 있음을 알린다.
  static List<BoxShadow> modal(Color color) => [
        BoxShadow(
          color: color.withValues(alpha: 0.25),
          blurRadius: 24,
          offset: const Offset(0, 8),
        ),
      ];

  /// 상단 스낵바 배너.
  static List<BoxShadow> banner(Color color) => [
        BoxShadow(
          color: color.withValues(alpha: 0.20),
          blurRadius: 12,
          offset: const Offset(0, 4),
        ),
      ];

  // ── 폐기 예정 별칭 (Phase 6에서 제거) ──────────────

  @Deprecated('섀도우 대신 surface 단계로 깊이를 표현할 것. Phase 6에서 제거된다.')
  static List<BoxShadow> sm(Color color) => banner(color);

  @Deprecated('AppElevation.banner 를 쓸 것. Phase 6에서 제거된다.')
  static List<BoxShadow> md(Color color) => banner(color);

  @Deprecated('AppElevation.modal 을 쓸 것. Phase 6에서 제거된다.')
  static List<BoxShadow> lg(Color color) => modal(color);
}
