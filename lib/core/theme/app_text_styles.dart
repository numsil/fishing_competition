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

  // ── 폐기 예정 별칭 (Phase 6에서 제거) ──────────────
  // 이름을 남겨 45개 화면의 컴파일을 유지하면서, 값은 새 스케일을
  // 가리켜 Phase 1 완료 시점에 전 화면의 타이포가 정리되게 한다.
  //
  // 화면 제목(heading1)은 h2(20)로 매핑한다. spec 4.2의 20→28 상향은
  // 화면마다 무엇이 제목인지 판단해야 하므로 Phase 3~6에서 개별 적용한다.
  //
  // `body` 는 이름이 겹쳐 별칭을 만들 수 없다. 값만 14→15 로 올렸다.

  @Deprecated('AppTextStyles.h2 를 쓸 것. 화면 제목이면 h1. Phase 6에서 제거된다.')
  static const TextStyle heading1 = h2;

  @Deprecated('AppTextStyles.h3 를 쓸 것. Phase 6에서 제거된다.')
  static const TextStyle heading2 = h3;

  @Deprecated('AppTextStyles.h3 를 쓸 것. Phase 6에서 제거된다.')
  static const TextStyle heading3 = h3;

  @Deprecated('AppTextStyles.bodyBold 를 쓸 것. Phase 6에서 제거된다.')
  static const TextStyle heading4 = bodyBold;

  @Deprecated('AppTextStyles.body 를 쓸 것. Phase 6에서 제거된다.')
  static const TextStyle bodyBold =
      TextStyle(fontSize: 15, fontWeight: FontWeight.w700, letterSpacing: -0.15, height: 1.45);

  @Deprecated('AppTextStyles.bodySm 을 쓸 것. Phase 6에서 제거된다.')
  static const TextStyle bodySmall = bodySm;

  // 12px(87건)은 13px 과 1px 차이라 폐기했다. 이름을 가리키면 13px 로
  // 상향된다 — 전 화면의 메타정보가 1px 커진다.
  @Deprecated('AppTextStyles.bodySm 을 쓸 것. Phase 6에서 제거된다.')
  static const TextStyle caption = bodySm;

  @Deprecated('AppTextStyles.bodySm 을 쓸 것. Phase 6에서 제거된다.')
  static const TextStyle captionBold =
      TextStyle(fontSize: 13, fontWeight: FontWeight.w600, height: 1.45);

  // 기존 11px. 10px label 쪽이 더 가깝다.
  @Deprecated('AppTextStyles.label 을 쓸 것. Phase 6에서 제거된다.')
  static const TextStyle captionSmall = label;

  @Deprecated('AppTextStyles.label 을 쓸 것. Phase 6에서 제거된다.')
  static const TextStyle badge = label;
}
