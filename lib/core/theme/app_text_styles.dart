import 'package:flutter/material.dart';

/// 타이포 스케일 7단.
///
/// 사이즈와 weight만 정의한다. **색은 담지 않는다** — `Theme`의
/// `textTheme` 또는 호출부에서 `.copyWith(color:)`로 정한다.
///
/// 기존 18종 fontSize를 7종으로 줄였다. 14→15, 12→13, 20→28 상향으로
/// 위계를 만든다. 인접 쌍이 모두 2px 이상 차이난다 (spec 4.2).
class AppTextStyles {
  AppTextStyles._();

  static const String fontFamily = 'Pretendard';

  /// 에디토리얼 화면의 핵심 숫자 (순위, 총 마리수).
  static const TextStyle display = TextStyle(
    fontSize: 40,
    fontWeight: FontWeight.w700,
    letterSpacing: -1.8, // -0.045em
    height: 1.0,
  );

  /// 화면 제목, 큰 숫자.
  static const TextStyle h1 = TextStyle(
    fontSize: 28,
    fontWeight: FontWeight.w700,
    letterSpacing: -0.98, // -0.035em
    height: 1.15,
  );

  /// 섹션 제목, 카드 제목, AppBar 타이틀.
  static const TextStyle h2 = TextStyle(
    fontSize: 20,
    fontWeight: FontWeight.w700,
    letterSpacing: -0.6, // -0.03em
    height: 1.25,
  );

  /// 리스트 섹션 헤더, 로우 제목.
  static const TextStyle h3 = TextStyle(
    fontSize: 17,
    fontWeight: FontWeight.w600,
    letterSpacing: -0.34, // -0.02em
    height: 1.3,
  );

  /// 기본 본문, 버튼 라벨(lg/md).
  static const TextStyle body = TextStyle(
    fontSize: 15,
    fontWeight: FontWeight.w500,
    letterSpacing: -0.15, // -0.01em
    height: 1.45,
  );

  /// 보조 본문, 로우 서브텍스트, 메타정보, 시간, 버튼 라벨(sm).
  ///
  /// 기존 12px(87건)과 13px(147건)을 여기로 합쳤다. 1px 차이는 위계를
  /// 만들지 못하면서 종류만 늘렸다.
  static const TextStyle bodySm = TextStyle(
    fontSize: 13,
    fontWeight: FontWeight.w500,
    height: 1.45,
  );

  /// 마이크로 라벨 (10px). 섹션 라벨, 배지, 바텀 네비 라벨.
  ///
  /// 자간은 0 이다. 이 앱의 라벨은 전부 한글이고, 한글에 양의 자간을 주면
  /// 글자가 흩어져 보인다. 영문 대문자 라벨이 필요한 호출부가 생기면
  /// 그쪽에서 `.copyWith(letterSpacing: 0.9)` 를 명시한다.
  static const TextStyle label = TextStyle(
    fontSize: 10,
    fontWeight: FontWeight.w700,
    height: 1.2,
  );

  /// 큰 것부터 7개. 테스트와 카탈로그에서 쓴다.
  ///
  /// 인접 쌍이 모두 2px 이상 차이난다 — 40/28/20/17/15/13/10.
  static const List<TextStyle> scale = [
    display,
    h1,
    h2,
    h3,
    body,
    bodySm,
    label,
  ];
}
