/// 아이콘 크기 토큰 3종 + 빈 상태 전용.
///
/// 기존 16종(10·11·12·13·14·15·16·18·20·22·24·28·32·36·48·60)을
/// 3종으로 줄였다 (spec 4.4). 아이콘 체계는 `LucideIcons` 하나만 쓴다.
class AppIconSize {
  AppIconSize._();

  /// 인라인, 리스트 로우 내부.
  static const double sm = 16;

  /// 기본. AppIconButton, 버튼 내 아이콘.
  static const double md = 20;

  /// 바텀네비, 강조.
  static const double lg = 24;

  /// 빈 상태 일러스트 전용. `EmptyState` 내부에서만 쓴다.
  /// 화면에서 직접 호출 금지.
  static const double hero = 48;

  /// Lucide 아이콘 선 두께. 전 앱 통일.
  static const double stroke = 1.6;

  /// 작은 것부터 3개. `hero`는 포함하지 않는다.
  static const List<double> all = [sm, md, lg];
}
