import 'package:flutter/material.dart';

class AppColors {
  AppColors._();

  // ── Surface (배경) ───────────────────────────────
  /// scaffold 배경.
  static const Color bg = Color(0xFF09090B);

  /// 카드, 리스트 그룹.
  static const Color surface1 = Color(0xFF18181D);

  /// 카드 안의 박스, secondary 버튼, 눌림 상태.
  static const Color surface2 = Color(0xFF222228);

  /// 입력 필드, 꼭 필요한 hairline.
  static const Color surface3 = Color(0xFF2C2C34);

  // ── Text ─────────────────────────────────────────
  /// 본문, 제목. 모든 surface 위에서 AAA.
  static const Color textPrimary = Color(0xFFFAFAFA);

  /// 서브텍스트, 라벨.
  ///
  /// `bg`(5.81:1) / `surface1`(5.17:1) / `surface2`(4.62:1) 위에서 AA.
  /// `surface3`(4.22:1)에서는 미달하므로 **입력 필드 위에서는
  /// [textHint]를 쓴다.**
  static const Color textSecondary = Color(0xFF8A8A93);

  /// 입력 필드 placeholder 전용.
  ///
  /// `surface3`(입력 필드 면) 위에서 4.62:1 로 AA를 통과한다.
  /// [textSecondary]는 같은 면에서 4.05:1 로 미달한다.
  /// 입력 필드 밖에서는 [textSecondary]를 쓴다.
  static const Color textHint = Color(0xFF9494A0);

  /// 10px 대문자 마이크로 라벨 전용.
  ///
  /// `bg` 위에서만 AA(4.68:1)를 통과한다. `surface1`(4.16:1) /
  /// `surface2`(3.72:1) 위에서는 미달하므로 **카드 안에서는
  /// [textSecondary]를 쓴다.** 의미 전달에 필수적인 텍스트에 쓰지 않는다.
  static const Color textTertiary = Color(0xFF7A7A84);

  // ── Accent (브랜드) ───────────────────────────────
  /// 브랜드 색. 에디토리얼 화면에서는 화면당 2곳 이하로 제한한다.
  static const Color accent = Color(0xFF00FF88);

  /// accent 2차 상태.
  static const Color accentDim = Color(0xFF00CC6A);

  /// accent 위에 올리는 텍스트/아이콘.
  static const Color onAccent = Color(0xFF000000);

  /// dangerSolid 면 위에 올리는 텍스트/아이콘.
  static const Color onDanger = Color(0xFFFFFFFF);

  // ── Semantic ─────────────────────────────────────
  /// 빨강 기본값. 텍스트, 아이콘, 좌측 3px 선에 쓴다.
  ///
  /// 한 요소에 빨강은 **한 겹만** 적용한다. 틴트 배경 + 테두리 조합 금지.
  static const Color danger = Color(0xFFFF8A8A);

  /// 면 채움 전용 빨강. 최종 확인 다이얼로그에서만 쓴다.
  static const Color dangerSolid = Color(0xFFC9453F);

  static const Color warning = Color(0xFFE8B45A);

  /// 성공 = 브랜드 색 (spec 4.1 통합 결정).
  static const Color success = accent;

  static const Color info = Color(0xFF6FA8C7);

  /// 실시간 배지 점.
  static const Color live = Color(0xFFFF6B6B);

  // ── Medal (랭킹 1·2·3위) ──────────────────────────
  static const Color gold = Color(0xFFE8B45A);
  static const Color silver = Color(0xFFB8BCC4);
  static const Color bronze = Color(0xFFC08552);

  // ── Tier (점수 등급) ──────────────────────────────
  // 회색 → 블루 → 바이올렛 → 로즈 → 골드의 단일 색상환 진행.
  // 색상환 진행에 따라 서로 어울리게 한다. 단 tierRookie 는 의도적으로
  // 거의 무채색(채도 0.035)이다 — tier_test 가 이 성질에 의존하므로
  // 다른 티어에 맞춰 채도를 올리지 말 것. accent(녹색)와 혼동되지
  // 않도록 녹색 계열을 쓰지 않는다.
  static const Color tierRookie = Color(0xFF8A8A93);
  // info 와 hex 가 같지만 서로 독립이다 — 한쪽을 바꿔도 다른 쪽을 따라 바꾸지 않는다.
  static const Color tierAngler = Color(0xFF6FA8C7);
  static const Color tierPro = Color(0xFF5B8FE0);
  static const Color tierDiamond = Color(0xFF7D7BE8);
  static const Color tierMaster = Color(0xFFA86FD4);
  static const Color tierGrandmaster = Color(0xFFE07A9B);
  static const Color tierLegend = gold;

  /// 낮은 티어부터 7개.
  static const List<Color> tierColors = [
    tierRookie,
    tierAngler,
    tierPro,
    tierDiamond,
    tierMaster,
    tierGrandmaster,
    tierLegend,
  ];

  // ── 라이트 모드 (Phase 7까지 보류, 컴파일만 유지) ──
  static const Color lightBg = Color(0xFFFBFAF8);
  static const Color lightSurface = Color(0xFFFFFFFF);
  static const Color navy = Color(0xFF1A2A6C);
  static const Color navyLight = Color(0xFF2E4099);
  static const Color lightText = Color(0xFF09090B);
  static const Color lightTextSub = Color(0xFF71717A);
  static const Color lightDivider = Color(0xFFE4E4E7);

  // ── 폐기 예정 별칭 (Phase 6에서 제거) ──────────────
  // 이름을 남겨 45개 화면의 컴파일을 유지하면서, 값은 새 토큰을
  // 가리켜 Phase 1 완료 시점에 전 화면이 새 모습이 되게 한다.

  @Deprecated('AppColors.bg 를 쓸 것. Phase 6에서 제거된다.')
  static const Color darkBg = bg;

  @Deprecated('AppColors.surface1 을 쓸 것. Phase 6에서 제거된다.')
  static const Color darkSurface = surface1;

  @Deprecated('AppColors.surface2 를 쓸 것. Phase 6에서 제거된다.')
  static const Color darkSurface2 = surface2;

  @Deprecated('AppColors.textPrimary 를 쓸 것. Phase 6에서 제거된다.')
  static const Color darkText = textPrimary;

  @Deprecated('AppColors.textSecondary 를 쓸 것. Phase 6에서 제거된다.')
  static const Color darkTextSub = textSecondary;

  @Deprecated('테두리 대신 surface 단계로 구분할 것. Phase 6에서 제거된다.')
  static const Color darkDivider = surface3;

  @Deprecated('AppColors.accent 를 쓸 것. Phase 6에서 제거된다.')
  static const Color neonGreen = accent;

  @Deprecated('AppColors.accentDim 을 쓸 것. Phase 6에서 제거된다.')
  static const Color neonGreenDim = accentDim;

  @Deprecated('AppColors.danger(텍스트) 또는 dangerSolid(면)를 쓸 것. Phase 6에서 제거된다.')
  static const Color error = danger;

  @Deprecated('AppColors.live 를 쓸 것. Phase 6에서 제거된다.')
  static const Color liveRed = live;

  // ── 팀전 팀 색상 ──
  // 키는 league_teams.color 에 저장되는 값이다. 변경 금지.
  // 색상만으로 구분되지 않도록 UI 에서 팀명을 항상 함께 표시한다.
  static const Map<String, Color> teamColors = {
    'red': Color(0xFFE8674B),
    'blue': Color(0xFF4B8FE8),
    'green': Color(0xFF3DD6A0),
    'amber': Color(0xFFE8B84B),
    'purple': Color(0xFFA77BE8),
    'pink': Color(0xFFE86BA8),
  };

  /// 저장된 색 키를 Color 로. 알 수 없는 키/없는 값은 첫 색으로 대체한다.
  static Color teamColor(String? key) =>
      teamColors[key] ?? teamColors.values.first;

  /// 새 팀에 돌아가며 배정할 색 키.
  static String teamColorKeyAt(int index) =>
      teamColors.keys.elementAt(index % teamColors.length);

  /// 아직 쓰지 않은 첫 색 키. 팔레트를 다 쓰면 첫 색으로 되돌아간다.
  ///
  /// 팀 개수를 인덱스로 쓰면 중간 팀을 삭제한 뒤 추가할 때 남은 팀과 색이
  /// 겹쳐 호스트가 구분할 수 없게 된다 (색 변경 외에 되돌릴 방법이 없다).
  static String nextUnusedTeamColorKey(Iterable<String?> usedKeys) {
    final used = usedKeys.whereType<String>().toSet();
    for (final key in teamColors.keys) {
      if (!used.contains(key)) return key;
    }
    return teamColors.keys.first;
  }
}
