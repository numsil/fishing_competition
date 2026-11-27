/// 아이콘 크기 토큰 4종 + 빈 상태 전용.
///
/// 기존 16종(10·11·12·13·14·15·16·18·20·22·24·28·32·36·48·60)을
/// 4종으로 줄였다 (spec 4.4 + xs). 아이콘 체계는 `LucideIcons` 하나만 쓴다.
///
/// `xs` 는 spec 의 3종에 없던 칸이다. 카드 안의 촘촘한 메타 행
/// (장소 · 날짜 · 인원처럼 bodySm 13 글자 옆에 붙는 아이콘)에
/// `sm`(16) 을 주면 글자보다 커져 행이 아이콘 줄처럼 보인다.
/// 화면에는 10·11·12·13 이 43곳에 흩어져 있었다 — 그 자리를 모은다.
/// 12 로 둔 이유는 4px 사다리(12·16·20·24)를 깨지 않기 때문이다.
class AppIconSize {
  AppIconSize._();

  /// 촘촘한 메타 행 전용. bodySm(13) 글자 옆.
  /// 단독으로 쓰지 않는다 — 혼자 있는 아이콘은 `sm` 이상이어야 보인다.
  static const double xs = 12;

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

  /// 작은 것부터 4개. `hero`는 포함하지 않는다.
  static const List<double> all = [xs, sm, md, lg];
}
