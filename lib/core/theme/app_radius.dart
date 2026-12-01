import 'package:flutter/widgets.dart';

/// 모서리 반경 토큰 6종.
///
/// 기존 19종(2·3·4·5·6·7·8·9·10·11·12·14·15·16·18·20·22·999)을
/// 6종으로 줄였다 (spec 4.3 + xs).
///
/// `xs` 는 spec 의 5종에 없던 칸이다. 작은 요소(높이 2~6 진행바, 글자
/// 한 줄 배지, 48 이하 썸네일)에 `sm`(10) 을 주면 거의 알약이 되어
/// 네모로 읽히지 않는다. 실제로 화면에는 2·3·4·5·6·7 이 흩어져 있었다 —
/// 그 자리를 하나로 모은다.
class AppRadius {
  AppRadius._();

  /// 작은 요소 전용. 진행바, 한 줄 배지, 작은 썸네일.
  /// 높이 48 이상인 것에는 쓰지 않는다 (그건 `sm` 이상).
  static const double xs = 6;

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

  /// 작은 것부터 6개. 허용 목록 검증용 (테스트에서 쓴다).
  static const List<double> all = [xs, sm, md, lg, xl, pill];

  static const BorderRadius brXs = BorderRadius.all(Radius.circular(xs));
  static const BorderRadius brSm = BorderRadius.all(Radius.circular(sm));
  static const BorderRadius brMd = BorderRadius.all(Radius.circular(md));
  static const BorderRadius brLg = BorderRadius.all(Radius.circular(lg));
  static const BorderRadius brXl = BorderRadius.all(Radius.circular(xl));
  static const BorderRadius brPill = BorderRadius.all(Radius.circular(pill));

  /// 바텀시트 상단만 둥글게.
  static const BorderRadius brTopXl =
      BorderRadius.vertical(top: Radius.circular(xl));
}
