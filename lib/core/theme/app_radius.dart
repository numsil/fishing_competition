import 'package:flutter/widgets.dart';

/// 모서리 반경 토큰 5종.
///
/// 기존 19종(2·3·4·5·6·7·8·9·10·11·12·14·15·16·18·20·22·999)을
/// 5종으로 줄였다 (spec 4.3).
class AppRadius {
  AppRadius._();

  /// 작은 칩, sm 버튼(32), 인라인 박스.
  static const double sm = 10;

  /// md/lg 버튼(40/48), 입력 필드, 리스트 그룹.
  static const double md = 14;

  /// 카드, 큰 컨테이너.
  static const double lg = 18;

  /// 바텀시트, 다이얼로그.
  static const double xl = 28;

  /// 알약 모양. 상태 pill, SlideToConfirm.
  static const double pill = 9999;

  /// 작은 것부터 5개. 허용 목록 검증용 (테스트에서 쓴다).
  static const List<double> all = [sm, md, lg, xl, pill];

  static const BorderRadius brSm = BorderRadius.all(Radius.circular(sm));
  static const BorderRadius brMd = BorderRadius.all(Radius.circular(md));
  static const BorderRadius brLg = BorderRadius.all(Radius.circular(lg));
  static const BorderRadius brXl = BorderRadius.all(Radius.circular(xl));
  static const BorderRadius brPill = BorderRadius.all(Radius.circular(pill));

  /// 바텀시트 상단만 둥글게.
  static const BorderRadius brTopXl =
      BorderRadius.vertical(top: Radius.circular(xl));

  // ── 폐기 예정 별칭 (Phase 6에서 제거) ──────────────

  @Deprecated('AppRadius.sm(10) 을 쓸 것. Phase 6에서 제거된다.')
  static const double xs = sm;

  @Deprecated('AppRadius.xl(28) 을 쓸 것. Phase 6에서 제거된다.')
  static const double xxl = xl;
}
