# UI 리뉴얼 Phase 1~2 (토큰 + 공용 위젯) 구현 계획

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** 디자인 토큰을 재정의하고 탭 가능한 모든 요소가 경유할 공용 위젯 세트를 만들어, 이후 Phase에서 화면을 한 곳 수정으로 바꿀 수 있는 기반을 세운다.

**Architecture:** `lib/core/theme/`의 토큰을 먼저 교체한다. 기존 토큰 이름은 `@Deprecated`로 남기고 **값만 새 값을 가리키게** 해서 45개 화면이 컴파일을 유지한 채 즉시 새 모습이 되게 한다. 그 위에 `AppTappable`을 신설하고 이를 기반으로 `AppButton`/`AppIconButton`/`AppListRow`를 만들어 눌림·히트영역·비활성 처리를 한 곳으로 모은다. Phase 1~2에서는 `lib/features`를 건드리지 않는다.

**Tech Stack:** Flutter 3.41.9 / Dart SDK ^3.8.1 / `flutter_test` (기존 단위 테스트 13개, 위젯 테스트는 이 계획에서 처음 도입) / `lucide_icons` / Pretendard (신규 에셋)

**Spec:** `docs/superpowers/specs/2026-11-25-ui-renewal-design.md`

## Global Constraints

- **`lib/features`를 수정하지 않는다.** Phase 1~2의 변경 범위는 `lib/core/theme/`, `lib/core/widgets/`, `lib/dev/`, `test/`, `pubspec.yaml`, `assets/fonts/`, `docs/`뿐이다.
- **기존 토큰 이름을 삭제하지 않는다.** `@Deprecated('...')` 주석을 붙이고 새 토큰을 가리키게 한다. 실제 삭제는 Phase 6이다.
- **기존 기능을 절대 유지한다** (CLAUDE.md). 토큰 값과 위젯 외형만 바꾼다.
- **`league_teams.color`에 저장되는 6개 팀 색상 키와 값은 변경 금지** (`AppColors.teamColors`).
- **티어 이름과 점수 경계는 변경 금지.** 색만 바꾼다. 경계값: 300 / 800 / 2,000 / 5,000 / 10,000 / 20,000.
- **색상 하드코딩 금지.** `Color(0x…)` 리터럴은 `lib/core/theme/app_colors.dart` 안에서만 허용한다.
- **Material Icons(`Icons.*`) 신규 사용 금지.** 새로 쓰는 아이콘은 `LucideIcons.*`만.
- **`FontWeight` 상한 w700.** w800/w900 신규 사용 금지.
- **`Border.all` / `BorderSide` 신규 사용 금지** (`lib/core/widgets/`, `lib/core/theme/` 범위).
- **radius는 `AppRadius` 토큰 5개만**: 10 / 14 / 18 / 28 / 9999.
- **아이콘 크기는 3개 + `EmptyState` 전용 48**: 16 / 20 / 24 / (48).
- **fontSize는 7개만**: 40 / 28 / 20 / 17 / 15 / 13 / 10. 인접 쌍이 모두 2px 이상 차이나야 한다.
- **`themeMode: ThemeMode.dark` 유지.** 라이트 모드는 Phase 7까지 보류하되, `lightTheme`이 컴파일은 되어야 한다.
- **커밋만 하고 push하지 않는다** (CLAUDE.md). 커밋 메시지 마지막 줄: `Co-Authored-By: Claude Opus 5 <noreply@anthropic.com>`
- 테스트 실행: `flutter test`. 정적 분석: `flutter analyze`.

## Review Focus

spec이 함의하지만 어느 Task의 테스트도 직접 다루지 않는 입력 조건들이다. 각 줄의 테스트를 해당 코드를 소유한 Task에 추가했다.

1. **긴 한글 라벨** — `AppButton(label: '참가 신청을 취소하고 리그에서 나가기')`가 좁은 폭에서 오버플로우한다. 한 줄 ellipsis여야 한다. → Task 7
2. **접근성 글자 크기 확대** — OS 글자 크기를 2.0배로 둔 사용자에게 48px 고정 높이 버튼의 라벨이 잘린다. 높이가 늘거나 라벨이 축소돼야 한다. → Task 7
3. **`onPressed == null`과 `loading == true` 동시 지정** — 어느 상태가 이기는지 정의되지 않았다. loading이 우선(스피너 표시)이고 둘 다 탭을 막아야 한다. → Task 7
4. **`AppListRow`에 `value`와 `trailing` 동시 지정** — 우측에 두 요소가 겹친다. `trailing`이 `value`를 대체해야 한다. → Task 10
5. **좁은 화면(375pt)의 `StatBlock` display(40px) + 긴 단위** — `'1,240'` + `'pt'`가 한 줄에 안 들어가면 넘친다. 값은 축소하지 않고 단위가 줄바꿈되거나 전체가 축소돼야 한다. → Task 11

---

## 파일 구조

### Phase 1 — 토큰

| 파일 | 책임 |
|---|---|
| `lib/core/theme/app_colors.dart` (수정) | surface 3단 + 입력, text 3단, accent, semantic(빨강 2토큰), tier 7색, medal 3색, team 6색(불변). `Color(0x…)` 리터럴이 허용되는 유일한 파일 |
| `lib/core/theme/app_text_styles.dart` (수정) | 7단 타이포 스케일. 색은 담지 않음 |
| `lib/core/theme/app_radius.dart` (수정) | radius 5종 + `all` 목록(테스트용) |
| `lib/core/theme/app_icon_size.dart` (신규) | 아이콘 크기 3종 + `EmptyState` 전용 hero, stroke 상수 |
| `lib/core/theme/app_spacing.dart` (수정) | `section 32` / `block 48` 추가, `card` 14→16, `listRow` 추가 |
| `lib/core/theme/app_elevation.dart` (수정) | 모달·스낵바 2종만 남김 |
| `lib/core/theme/app_theme.dart` (수정) | 새 토큰 반영. `elevatedButtonTheme` 유지(Phase 6에서 제거) |
| `pubspec.yaml` (수정) | Pretendard `fonts:` 선언 활성화 |
| `assets/fonts/Pretendard-*.ttf` (신규) | 400/500/600/700 4종 |
| `lib/core/widgets/score_card.dart` (수정) | 티어 색 정의를 `AppColors`로 이동. `scoreTier()` 경계 로직은 그대로 |

### Phase 2 — 공용 위젯

| 파일 | 책임 |
|---|---|
| `lib/core/widgets/app_tappable.dart` (신규) | 모든 탭 피드백의 단일 소스. 눌림 scale+오버레이, 비활성 opacity, 최소 히트영역 44×44 |
| `lib/core/widgets/app_button.dart` (수정) | 라벨 버튼. 3 size × 5 variant |
| `lib/core/widgets/app_icon_button.dart` (신규) | 아이콘 전용 버튼. 2 size |
| `lib/core/widgets/app_list_row.dart` (신규) | `AppListRow` + `AppListGroup` |
| `lib/core/widgets/app_card.dart` (수정) | 4 variant, 테두리 파라미터 제거 |
| `lib/core/widgets/status_dot.dart` (신규) | 6px 점 + 중성 텍스트 |
| `lib/core/widgets/stat_block.dart` (신규) | 비대칭 스탯. 균등분할 불가 구조 |
| `lib/core/widgets/app_section_header.dart` (신규) | 섹션 제목 + 우측 보조값 |
| `lib/core/widgets/danger_zone.dart` (신규) | 위험 액션 격리 컨테이너 |
| `lib/core/widgets/app_app_bar.dart` (신규) | 공용 AppBar |
| `lib/dev/widget_catalog_screen.dart` (수정) | 신규/개편 위젯 전부 추가 |

### 테스트

| 파일 | 대상 |
|---|---|
| `test/core/theme/app_colors_test.dart` | 대비비, 토큰 불변식 |
| `test/core/theme/tier_test.dart` | 티어 경계·색 |
| `test/core/theme/app_text_styles_test.dart` | 7단 스케일 불변식 |
| `test/core/theme/app_radius_test.dart` | radius·아이콘 크기 종류 수 |
| `test/core/theme/app_theme_test.dart` | ThemeData 연결, 테두리 제거 |
| `test/core/widgets/app_tappable_test.dart` | 탭/비활성/히트영역 |
| `test/core/widgets/app_button_test.dart` | size·variant·상태·오버플로우 |
| `test/core/widgets/app_icon_button_test.dart` | 히트영역, 시맨틱 |
| `test/core/widgets/app_card_test.dart` | 테두리 없음, variant |
| `test/core/widgets/app_list_row_test.dart` | 렌더, value/trailing 우선순위 |
| `test/core/widgets/stat_widgets_test.dart` | `StatusDot` 1겹, `StatBlock` 축소 |
| `test/core/widgets/danger_zone_test.dart` | 섹션 헤더, 위험 구역 빨강 1겹 |
| `test/core/widgets/app_app_bar_test.dart` | 타이틀·뒤로가기·액션 |
| `test/core/design_system_guard_test.dart` | 금지 패턴 소스 검사 |

---

## Task 1: 컬러 토큰

**Files:**
- Modify: `lib/core/theme/app_colors.dart`
- Test: `test/core/theme/app_colors_test.dart` (신규)

**Interfaces:**
- Consumes: 없음 (첫 Task)
- Produces: `AppColors.bg` `surface1` `surface2` `surface3` `textPrimary` `textSecondary` `textTertiary` `accent` `accentDim` `onAccent` `danger` `dangerSolid` `warning` `success` `info` `live` — 모두 `static const Color`. 기존 `darkBg` `darkSurface` `darkSurface2` `darkText` `darkTextSub` `darkDivider` `neonGreen` `neonGreenDim` `error` `liveRed`는 `@Deprecated` 별칭으로 남되 **새 값을 가리킨다**. 테스트 헬퍼 `contrastRatio(Color, Color) → double`는 테스트 파일 안에만 둔다.

- [ ] **Step 1: 실패하는 테스트 작성**

`test/core/theme/app_colors_test.dart`:

```dart
import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:fishing_competition/core/theme/app_colors.dart';

/// WCAG 2.1 상대 휘도.
double _luminance(Color c) {
  double ch(int v) {
    final s = v / 255.0;
    return s <= 0.03928 ? s / 12.92 : math.pow((s + 0.055) / 1.055, 2.4).toDouble();
  }

  return 0.2126 * ch((c.r * 255).round()) +
      0.7152 * ch((c.g * 255).round()) +
      0.0722 * ch((c.b * 255).round());
}

/// WCAG 2.1 명암비. 1.0 ~ 21.0.
double contrastRatio(Color a, Color b) {
  final la = _luminance(a);
  final lb = _luminance(b);
  final hi = math.max(la, lb);
  final lo = math.min(la, lb);
  return (hi + 0.05) / (lo + 0.05);
}

void main() {
  group('Surface — 테두리 없이 깊이를 만들려면 3단이 서로 구분돼야 한다', () {
    test('bg < surface1 < surface2 < surface3 순으로 밝아진다', () {
      expect(_luminance(AppColors.bg), lessThan(_luminance(AppColors.surface1)));
      expect(_luminance(AppColors.surface1), lessThan(_luminance(AppColors.surface2)));
      expect(_luminance(AppColors.surface2), lessThan(_luminance(AppColors.surface3)));
    });

    test('인접 단끼리 휘도가 1.5배 이상 차이난다 — 테두리 없이도 경계가 보인다', () {
      // WCAG 명암비는 어두운 면끼리 비교할 때 쓸 수 없다. 공식의 +0.05
      // 항이 저휘도에서 지배해 모든 다크 ladder 가 1.0~1.15 로 압축된다
      // (GitHub dark 1.094, Linear 1.073 도 같은 범위다). 어두운 면의
      // 분리를 보는 지표는 휘도 배율이다.
      final ladder = [
        AppColors.bg,
        AppColors.surface1,
        AppColors.surface2,
        AppColors.surface3,
      ];
      for (var i = 1; i < ladder.length; i++) {
        final ratio = _luminance(ladder[i]) / _luminance(ladder[i - 1]);
        expect(ratio, greaterThanOrEqualTo(1.5),
            reason: '${i - 1}단 → $i단 휘도 배율이 ${ratio.toStringAsFixed(2)}x 다. '
                '1.5x 미만이면 테두리 없이 구분되지 않는다');
      }
    });

    test('가장 밝은 surface3 도 textSecondary 보다 어둡다 — 면이 글자를 덮지 않는다', () {
      expect(_luminance(AppColors.surface3),
          lessThan(_luminance(AppColors.textSecondary)));
    });
  });

  group('Text — WCAG AA (4.5:1)', () {
    test('textPrimary는 3개 surface 위에서 AAA(7:1) 이상', () {
      for (final bg in [AppColors.bg, AppColors.surface1, AppColors.surface2]) {
        expect(contrastRatio(AppColors.textPrimary, bg), greaterThanOrEqualTo(7.0));
      }
    });

    test('textSecondary는 3개 surface 위에서 AA(4.5:1) 이상', () {
      for (final bg in [AppColors.bg, AppColors.surface1, AppColors.surface2]) {
        expect(contrastRatio(AppColors.textSecondary, bg), greaterThanOrEqualTo(4.5));
      }
    });

    test('textTertiary는 bg 위에서만 AA를 통과한다 — 카드 안에서는 쓰지 않는다', () {
      expect(contrastRatio(AppColors.textTertiary, AppColors.bg),
          greaterThanOrEqualTo(4.5));
      // surface1/2 위에서는 미달한다. 이 사실을 테스트로 고정해 오용을 막는다.
      expect(contrastRatio(AppColors.textTertiary, AppColors.surface1),
          lessThan(4.5));
    });
  });

  group('Accent / Semantic', () {
    test('accent는 bg 위에서 AA 이상이고, onAccent는 accent 위에서 AA 이상', () {
      expect(contrastRatio(AppColors.accent, AppColors.bg), greaterThanOrEqualTo(4.5));
      expect(contrastRatio(AppColors.onAccent, AppColors.accent),
          greaterThanOrEqualTo(4.5));
    });

    test('danger는 3개 surface 위에서 AA 이상 — 텍스트로 쓰는 색이므로', () {
      for (final bg in [AppColors.bg, AppColors.surface1, AppColors.surface2]) {
        expect(contrastRatio(AppColors.danger, bg), greaterThanOrEqualTo(4.5));
      }
    });

    test('dangerSolid 위의 흰 텍스트가 AA 이상 — 면 채움 전용이므로', () {
      expect(contrastRatio(const Color(0xFFFFFFFF), AppColors.dangerSolid),
          greaterThanOrEqualTo(4.5));
    });

    test('danger는 dangerSolid보다 밝다 — 어두운 배경에서 텍스트로 읽히려면', () {
      expect(_luminance(AppColors.danger),
          greaterThan(_luminance(AppColors.dangerSolid)));
    });

    test('success는 accent와 동일하다 — spec 4.1에서 통합 결정', () {
      expect(AppColors.success, AppColors.accent);
    });
  });

  group('폐기 토큰 — 이름은 남기고 값은 새 토큰을 가리킨다', () {
    test('구 surface 토큰이 새 값을 가리킨다', () {
      expect(AppColors.darkBg, AppColors.bg);
      expect(AppColors.darkSurface, AppColors.surface1);
      expect(AppColors.darkSurface2, AppColors.surface2);
    });

    test('구 텍스트 토큰이 새 값을 가리킨다', () {
      expect(AppColors.darkText, AppColors.textPrimary);
      expect(AppColors.darkTextSub, AppColors.textSecondary);
    });

    test('구 error가 danger를 가리킨다 — 빨강 진동 제거가 45개 화면에 즉시 적용된다', () {
      expect(AppColors.error, AppColors.danger);
    });

    test('구 divider가 surface3을 가리킨다', () {
      expect(AppColors.darkDivider, AppColors.surface3);
    });
  });

  group('팀 색상 — DB에 저장되는 키라 변경 금지', () {
    test('키 6개와 순서가 그대로다', () {
      expect(AppColors.teamColors.keys.toList(),
          ['red', 'blue', 'green', 'amber', 'purple', 'pink']);
    });

    test('값이 그대로다', () {
      expect(AppColors.teamColors['red'], const Color(0xFFE8674B));
      expect(AppColors.teamColors['pink'], const Color(0xFFE86BA8));
    });
  });
}
```

- [ ] **Step 2: 테스트가 실패하는지 확인**

Run: `flutter test test/core/theme/app_colors_test.dart`
Expected: FAIL — `AppColors.bg` 등 새 토큰이 없어 컴파일 에러

- [ ] **Step 3: `app_colors.dart`의 다크/라이트/공통 섹션 교체**

`lib/core/theme/app_colors.dart`에서 `// ── 다크 모드 (기본) ──` 부터 `// ── 공통 ──` 블록 끝(`static const Color liveRed = ...`)까지를 아래로 바꾼다. `teamColors` 이하는 그대로 둔다.

```dart
  // ── Surface (배경) ───────────────────────────────
  /// scaffold 배경.
  static const Color bg = Color(0xFF09090B);

  /// 카드, 리스트 그룹.
  static const Color surface1 = Color(0xFF141417);

  /// 카드 안의 박스, secondary 버튼, 눌림 상태.
  static const Color surface2 = Color(0xFF1C1C21);

  /// 입력 필드, 꼭 필요한 hairline.
  static const Color surface3 = Color(0xFF26262C);

  // ── Text ─────────────────────────────────────────
  /// 본문, 제목. 모든 surface 위에서 AAA.
  static const Color textPrimary = Color(0xFFFAFAFA);

  /// 서브텍스트, 라벨. 모든 surface 위에서 AA.
  static const Color textSecondary = Color(0xFF8A8A93);

  /// 10px 대문자 마이크로 라벨 전용.
  ///
  /// `bg` 위에서만 AA(4.68:1)를 통과한다. `surface1`(4.28:1) /
  /// `surface2`(3.99:1) 위에서는 미달하므로 **카드 안에서는
  /// [textSecondary]를 쓴다.** 의미 전달에 필수적인 텍스트에 쓰지 않는다.
  static const Color textTertiary = Color(0xFF7A7A84);

  // ── Accent (브랜드) ───────────────────────────────
  /// 브랜드 색. 에디토리얼 화면에서는 화면당 2곳 이하로 제한한다.
  static const Color accent = Color(0xFF00FF88);

  /// accent 2차 상태.
  static const Color accentDim = Color(0xFF00CC6A);

  /// accent 위에 올리는 텍스트/아이콘.
  static const Color onAccent = Color(0xFF000000);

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
```

- [ ] **Step 4: 테스트 통과 확인**

Run: `flutter test test/core/theme/app_colors_test.dart`
Expected: PASS (6 group, 18 test)

- [ ] **Step 5: 앱 전체 컴파일 확인**

Run: `flutter analyze`
Expected: 에러 0. `@Deprecated` 사용에 대한 `deprecated_member_use_from_same_package` info/warning은 예상된 것이므로 허용한다. 에러가 나면 삭제한 토큰이 있다는 뜻이므로 별칭을 추가한다.

- [ ] **Step 6: 커밋**

```bash
git add lib/core/theme/app_colors.dart test/core/theme/app_colors_test.dart
git commit -m "$(cat <<'MSG'
feat(theme): 컬러 토큰 재정의 — surface 3단, 빨강 2토큰 분리

테두리 없이 깊이를 만들기 위해 surface를 3단(+입력)으로 나누고,
텍스트를 3단으로 정리한다. error #EF4444 를 폐기하고 텍스트용
danger #FF8A8A 와 면 채움용 dangerSolid #C9453F 로 분리해 검정
배경에서 생기던 진동을 없앤다.

구 토큰 이름은 @Deprecated 별칭으로 남기고 값만 새 토큰을 가리키게
해서, 45개 화면이 컴파일을 유지한 채 즉시 새 색을 쓰게 한다.

WCAG 2.1 명암비를 테스트로 고정한다. textTertiary 가 surface 위에서
AA 미달이라는 사실도 테스트로 박아 오용을 막는다.

Co-Authored-By: Claude Opus 5 <noreply@anthropic.com>
MSG
)"
```

---

## Task 2: 티어 · 메달 색상 교체

Material Design 2014 기본 팔레트(Green 500, Blue 500, Cyan 500, Purple 500, Pink 500)를 회색→블루→바이올렛→로즈→골드의 단일 색상환 진행으로 바꾼다. 티어 색 정의를 `score_card.dart`에서 `AppColors`로 옮겨 다른 화면도 같은 색을 쓸 수 있게 한다.

**Files:**
- Modify: `lib/core/theme/app_colors.dart` (티어 색 추가)
- Modify: `lib/core/widgets/score_card.dart:5-16` (색 정의 제거, 그라데이션 폐지)
- Test: `test/core/theme/tier_test.dart` (신규)

**Interfaces:**
- Consumes: Task 1의 `AppColors.accent` `textSecondary` `gold` `silver` `bronze`
- Produces: `AppColors.tierRookie` `tierAngler` `tierPro` `tierDiamond` `tierMaster` `tierGrandmaster` `tierLegend`, 그리고 `AppColors.tierColors → List<Color>` (낮은 티어부터 7개). `score_card.dart`의 `scoreTier(int) → ({String name, Color color, int next, int prev})` 시그니처와 경계값은 **변경 없음**. `_gradientForScore()`와 `_gmTextColors` / `_legendTextColors`는 삭제된다.

- [ ] **Step 1: 실패하는 테스트 작성**

`test/core/theme/tier_test.dart`:

```dart
import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:fishing_competition/core/theme/app_colors.dart';
import 'package:fishing_competition/core/widgets/score_card.dart';

double _luminance(Color c) {
  double ch(int v) {
    final s = v / 255.0;
    return s <= 0.03928 ? s / 12.92 : math.pow((s + 0.055) / 1.055, 2.4).toDouble();
  }

  return 0.2126 * ch((c.r * 255).round()) +
      0.7152 * ch((c.g * 255).round()) +
      0.0722 * ch((c.b * 255).round());
}

double _contrast(Color a, Color b) {
  final hi = math.max(_luminance(a), _luminance(b));
  final lo = math.min(_luminance(a), _luminance(b));
  return (hi + 0.05) / (lo + 0.05);
}

/// 0~360. 무채색이면 null.
///
/// 임계값 0.05 — `tierRookie #8A8A93` 은 R·G 와 B 가 9/255(0.035) 차이나는
/// 미세하게 찬 회색이다. 더 낮은 임계값을 쓰면 유채색으로 잡힌다.
double? _hue(Color c) {
  final r = c.r, g = c.g, b = c.b;
  final mx = math.max(r, math.max(g, b));
  final mn = math.min(r, math.min(g, b));
  if ((mx - mn) < 0.05) return null;
  final d = mx - mn;
  double h;
  if (mx == r) {
    h = ((g - b) / d) % 6;
  } else if (mx == g) {
    h = (b - r) / d + 2;
  } else {
    h = (r - g) / d + 4;
  }
  return (h * 60) % 360;
}

void main() {
  group('scoreTier — 경계와 이름은 변경 금지', () {
    test('점수 경계가 그대로다', () {
      expect(scoreTier(0).name, '루키');
      expect(scoreTier(299).name, '루키');
      expect(scoreTier(300).name, '앵글러');
      expect(scoreTier(799).name, '앵글러');
      expect(scoreTier(800).name, '프로');
      expect(scoreTier(1999).name, '프로');
      expect(scoreTier(2000).name, '다이아몬드');
      expect(scoreTier(4999).name, '다이아몬드');
      expect(scoreTier(5000).name, '마스터');
      expect(scoreTier(9999).name, '마스터');
      expect(scoreTier(10000).name, '그랜드마스터');
      expect(scoreTier(19999).name, '그랜드마스터');
      expect(scoreTier(20000).name, '레전드');
      expect(scoreTier(999999).name, '레전드');
    });

    test('next / prev 가 그대로다', () {
      expect(scoreTier(0).next, 300);
      expect(scoreTier(0).prev, 0);
      expect(scoreTier(1500).next, 2000);
      expect(scoreTier(1500).prev, 800);
      expect(scoreTier(20000).next, 20000);
      expect(scoreTier(20000).prev, 20000);
    });

    test('각 티어가 AppColors 의 티어 토큰을 쓴다', () {
      expect(scoreTier(0).color, AppColors.tierRookie);
      expect(scoreTier(300).color, AppColors.tierAngler);
      expect(scoreTier(800).color, AppColors.tierPro);
      expect(scoreTier(2000).color, AppColors.tierDiamond);
      expect(scoreTier(5000).color, AppColors.tierMaster);
      expect(scoreTier(10000).color, AppColors.tierGrandmaster);
      expect(scoreTier(20000).color, AppColors.tierLegend);
    });
  });

  group('티어 색 — Material 2014 팔레트를 쓰지 않는다', () {
    test('tierColors 는 낮은 티어부터 7개다', () {
      expect(AppColors.tierColors.length, 7);
      expect(AppColors.tierColors.first, AppColors.tierRookie);
      expect(AppColors.tierColors.last, AppColors.tierLegend);
    });

    test('Material 500 팔레트 색이 하나도 없다', () {
      const banned = [
        Color(0xFF9E9E9E), // Grey 500
        Color(0xFF4CAF50), // Green 500
        Color(0xFF2196F3), // Blue 500
        Color(0xFF00BCD4), // Cyan 500
        Color(0xFF9C27B0), // Purple 500
        Color(0xFFE91E63), // Pink 500
        Color(0xFFFFD700), // 구 gold
      ];
      for (final c in AppColors.tierColors) {
        expect(banned, isNot(contains(c)), reason: '$c 는 Material 2014 팔레트다');
      }
    });

    test('7색이 서로 다르다', () {
      expect(AppColors.tierColors.toSet().length, 7);
    });

    test('모두 bg 위에서 3:1 이상 — 그래픽 요소 최소 대비', () {
      for (final c in AppColors.tierColors) {
        expect(_contrast(c, AppColors.bg), greaterThanOrEqualTo(3.0));
      }
    });

    test('accent 와 색상이 겹치지 않는다 — 브랜드색과 티어가 혼동되면 안 된다', () {
      final accentHue = _hue(AppColors.accent)!;
      for (final c in AppColors.tierColors) {
        final h = _hue(c);
        if (h == null) continue; // 루키는 무채색
        final d = (h - accentHue).abs();
        final dist = math.min(d, 360 - d);
        expect(dist, greaterThan(40.0), reason: '$c 의 hue 가 accent 와 $dist 밖에 안 떨어졌다');
      }
    });

    test('루키만 무채색이고 나머지는 유채색이다', () {
      expect(_hue(AppColors.tierRookie), isNull);
      for (final c in AppColors.tierColors.skip(1)) {
        expect(_hue(c), isNotNull);
      }
    });
  });

  group('메달 색 — 채도를 낮춘다', () {
    test('구 값을 쓰지 않는다', () {
      expect(AppColors.gold, isNot(const Color(0xFFFFD700)));
      expect(AppColors.silver, isNot(const Color(0xFFB0BEC5)));
      expect(AppColors.bronze, isNot(const Color(0xFFCD7F32)));
    });

    test('셋 다 bg 위에서 3:1 이상 — 그래픽 요소 최소 대비', () {
      expect(_contrast(AppColors.gold, AppColors.bg), greaterThanOrEqualTo(3.0));
      expect(_contrast(AppColors.silver, AppColors.bg), greaterThanOrEqualTo(3.0));
      expect(_contrast(AppColors.bronze, AppColors.bg), greaterThanOrEqualTo(3.0));
    });

    test('금·동은 따뜻한 유채색이고 은은 무채색 — 셋이 구분되는 실제 근거', () {
      // 금(L 0.505)과 은(L 0.501)은 명도가 0.8% 차이라 명도로는 구분되지
      // 않는다. 셋을 구분하는 것은 "금·동은 따뜻한 색, 은은 회색"이라는
      // 색상 차이다. 명도 순서를 주장하는 테스트는 값이 조금만 바뀌어도
      // 뒤집히므로 쓰지 않는다.
      expect(_hue(AppColors.gold), isNotNull, reason: '금은 유채색이어야 한다');
      expect(_hue(AppColors.bronze), isNotNull, reason: '동은 유채색이어야 한다');
      expect(_hue(AppColors.silver), isNull, reason: '은은 무채색이어야 한다');

      // 따뜻한 영역(0~60도)에 있어야 금속 느낌이 난다.
      expect(_hue(AppColors.gold)!, lessThan(60.0));
      expect(_hue(AppColors.bronze)!, lessThan(60.0));
    });

    test('금과 동은 휘도가 1.5배 이상 차이난다 — 1·3위가 섞이지 않는다', () {
      expect(_luminance(AppColors.gold) / _luminance(AppColors.bronze),
          greaterThanOrEqualTo(1.5));
    });

    test('레전드 티어는 금색과 같다', () {
      expect(AppColors.tierLegend, AppColors.gold);
    });
  });
}
```

- [ ] **Step 2: 테스트가 실패하는지 확인**

Run: `flutter test test/core/theme/tier_test.dart`
Expected: FAIL — `AppColors.tierRookie` 등이 없어 컴파일 에러

- [ ] **Step 3: `AppColors`에 티어 토큰 추가**

`lib/core/theme/app_colors.dart`의 `// ── Medal` 블록 **위**에 추가한다.

```dart
  // ── Tier (점수 등급) ──────────────────────────────
  // 회색 → 블루 → 바이올렛 → 로즈 → 골드의 단일 색상환 진행.
  // 명도·채도를 맞춰 서로 어울리게 한다. accent(녹색)와 혼동되지
  // 않도록 녹색 계열을 쓰지 않는다.
  static const Color tierRookie = Color(0xFF8A8A93);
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
```

`tierLegend`가 `gold`를 참조하므로 `gold` 선언이 이보다 **위**에 있어야 한다. `// ── Medal` 블록을 `// ── Tier` 블록 위로 옮긴다.

- [ ] **Step 4: `score_card.dart`에서 색 정의 제거**

`lib/core/widgets/score_card.dart:5-16`을 아래로 교체한다.

```dart
({String name, Color color, int next, int prev}) scoreTier(int score) {
  if (score < 300)   return (name: '루키',         color: AppColors.tierRookie,      next: 300,   prev: 0);
  if (score < 800)   return (name: '앵글러',       color: AppColors.tierAngler,      next: 800,   prev: 300);
  if (score < 2000)  return (name: '프로',         color: AppColors.tierPro,         next: 2000,  prev: 800);
  if (score < 5000)  return (name: '다이아몬드',   color: AppColors.tierDiamond,     next: 5000,  prev: 2000);
  if (score < 10000) return (name: '마스터',       color: AppColors.tierMaster,      next: 10000, prev: 5000);
  if (score < 20000) return (name: '그랜드마스터', color: AppColors.tierGrandmaster, next: 20000, prev: 10000);
  return                    (name: '레전드',       color: AppColors.tierLegend,      next: 20000, prev: 20000);
}
```

- [ ] **Step 5: 그라데이션 폐지**

`_gmTextColors` / `_legendTextColors` 상수(5-6행)와 `_gradientForScore()` 함수(87-91행)를 삭제한다. 순수 원색 3~5색 그라데이션은 spec §4.1에서 폐기 결정했다.

`_gradientForScore()` 호출부를 찾아 `null`을 넘기거나 그라데이션 분기를 제거한다.

Run: `grep -n '_gradientForScore\|_gmTextColors\|_legendTextColors' lib/core/widgets/score_card.dart`
Expected: 출력 없음

- [ ] **Step 6: 테스트 통과 확인**

Run: `flutter test test/core/theme/tier_test.dart test/core/theme/app_colors_test.dart`
Expected: PASS

- [ ] **Step 7: 기존 테스트 회귀 확인**

Run: `flutter test && flutter analyze`
Expected: 테스트 전부 PASS, analyze 에러 0

- [ ] **Step 8: 커밋**

```bash
git add lib/core/theme/app_colors.dart lib/core/widgets/score_card.dart test/core/theme/tier_test.dart
git commit -m "$(cat <<'MSG'
feat(theme): 티어·메달 색상 교체 — Material 2014 팔레트 제거

티어 7색이 Green/Blue/Cyan/Purple/Pink 500 이라 10년 전 안드로이드
기본색이었다. 회색→블루→바이올렛→로즈→골드의 단일 색상환 진행으로
바꾸고 명도를 맞춘다. 메달 3색도 채도를 낮춘다.

색 정의를 score_card 에서 AppColors 로 옮겨 다른 화면도 같은 색을
쓰게 한다. 순수 원색 그라데이션(_gmTextColors/_legendTextColors)은
폐지한다.

티어 이름과 점수 경계(300/800/2000/5000/10000/20000)는 그대로 두고
테스트로 고정한다. accent 와 hue 거리 40도 이상도 테스트로 보장한다.

Co-Authored-By: Claude Opus 5 <noreply@anthropic.com>
MSG
)"
```

---

## Task 3: 타이포 7단 + Pretendard

현재 fontSize 18종이 쓰이고 그중 80%가 11~14px에 뭉쳐 있다. 7단으로 줄이고 14→15 / 12→13 / 20→28 상향으로 위계를 만든다. 인접 쌍은 모두 2px 이상 차이나게 한다. 폰트는 시스템 기본에서 Pretendard로 바꾼다.

**Files:**
- Create: `assets/fonts/Pretendard-Regular.ttf` `-Medium.ttf` `-SemiBold.ttf` `-Bold.ttf`
- Modify: `pubspec.yaml:112-119` (fonts 주석 해제)
- Modify: `lib/core/theme/app_text_styles.dart` (전체 교체)
- Test: `test/core/theme/app_text_styles_test.dart` (신규)

**Interfaces:**
- Consumes: 없음 (색을 담지 않으므로 `AppColors` 의존 없음)
- Produces: `AppTextStyles.display` `h1` `h2` `h3` `body` `bodySm` `caption` `label` — 모두 `static const TextStyle`. `AppTextStyles.scale → List<TextStyle>` (큰 것부터 8개). 기존 `heading1` `heading2` `heading3` `heading4` `bodyBold` `body` `bodySmall` `caption` `captionBold` `captionSmall` `badge`는 `@Deprecated` 별칭. `AppTextStyles.fontFamily → String` = `'Pretendard'`.

> **주의:** 기존 `body`(14 w500)와 신규 `body`(15 w500)는 **이름이 같다.** 별칭을 만들 수 없으므로 `body`는 값만 15로 올린다(spec §4.2의 14→15 상향이 이 경로로 적용된다). 기존 `caption`(12 w500)은 신규 `caption`과 값이 같아 그대로다.

- [ ] **Step 1: Pretendard 폰트 파일 확보**

사용자가 파일을 주지 않았으므로 공식 저장소 릴리스에서 받는다. 버전은 실행 시점의 최신을 쓴다 — URL을 추측하지 말고 먼저 릴리스를 조회한다.

```bash
cd /Users/jun/Desktop/code/HUK/fishing_competition
mkdir -p assets/fonts
# 1) 최신 릴리스의 자산 목록을 확인한다
gh release view --repo orioncactus/pretendard --json tagName,assets \
  --jq '.tagName, (.assets[].name)'
```

출력에서 `Pretendard-<version>.zip` (또는 `Pretendard.zip`) 자산 이름을 확인한 뒤:

```bash
# 2) 내려받아 격리된 디렉토리에 푼다
WORK=$(mktemp -d)
gh release download --repo orioncactus/pretendard \
  --pattern 'Pretendard-*.zip' --dir "$WORK"
unzip -q "$WORK"/Pretendard-*.zip -d "$WORK/unz"

# 3) 필요한 4개 weight 만 복사한다 (static/ 아래에 있다)
find "$WORK/unz" -name 'Pretendard-Regular.ttf'  -exec cp {} assets/fonts/ \;
find "$WORK/unz" -name 'Pretendard-Medium.ttf'   -exec cp {} assets/fonts/ \;
find "$WORK/unz" -name 'Pretendard-SemiBold.ttf' -exec cp {} assets/fonts/ \;
find "$WORK/unz" -name 'Pretendard-Bold.ttf'     -exec cp {} assets/fonts/ \;
rm -rf "$WORK"

ls -la assets/fonts/
```

Expected: 4개 `.ttf` 파일. 각 1~2MB 수준.

`gh`가 없거나 실패하면 `curl -L -o "$WORK/p.zip" https://github.com/orioncactus/pretendard/releases/latest/download/Pretendard-<version>.zip` 로 대체한다 (`<version>`은 1단계에서 확인한 값).

라이선스: SIL Open Font License 1.1 — 상용 포함 무료. 저장소 전체를 복사하지 말고 `.ttf` 4개만 둔다.

- [ ] **Step 2: 실패하는 테스트 작성**

`test/core/theme/app_text_styles_test.dart`:

```dart
import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fishing_competition/core/theme/app_text_styles.dart';

void main() {
  group('7단 스케일 — 18종을 7종으로 줄인다', () {
    test('scale 은 7개다', () {
      expect(AppTextStyles.scale.length, 7);
    });

    test('fontSize 가 큰 것부터 엄격히 작아진다 — 같은 크기가 둘 있으면 위계가 없다', () {
      final sizes = AppTextStyles.scale.map((s) => s.fontSize!).toList();
      for (var i = 1; i < sizes.length; i++) {
        expect(sizes[i], lessThan(sizes[i - 1]),
            reason: '$i 번째 ${sizes[i]} 가 앞의 ${sizes[i - 1]} 보다 작지 않다');
      }
    });

    test('허용된 7개 값만 쓴다', () {
      expect(AppTextStyles.scale.map((s) => s.fontSize).toList(),
          [40.0, 28.0, 20.0, 17.0, 15.0, 13.0, 10.0]);
    });

    test('모든 인접 쌍이 최소 2px 차이 — 1px 차이는 위계를 만들지 못한다', () {
      final sizes = AppTextStyles.scale.map((s) => s.fontSize!).toList();
      for (var i = 1; i < sizes.length; i++) {
        expect(sizes[i - 1] - sizes[i], greaterThanOrEqualTo(2.0),
            reason: '${sizes[i - 1]} 와 ${sizes[i]} 가 2px 미만 차이다');
      }
    });

    test('12px 이 없다 — 13px(147건)과 1px 차이라 폐기했다', () {
      expect(AppTextStyles.scale.map((s) => s.fontSize), isNot(contains(12.0)));
    });
  });

  group('Weight — Pretendard 는 w700 에서 충분히 무겁다', () {
    test('w800 / w900 을 쓰지 않는다', () {
      for (final s in AppTextStyles.scale) {
        expect(s.fontWeight!.value, lessThanOrEqualTo(FontWeight.w700.value),
            reason: '${s.fontSize}px 가 ${s.fontWeight} 다');
      }
    });

    test('제목은 w600 이상, 본문은 w500 이다', () {
      expect(AppTextStyles.display.fontWeight, FontWeight.w700);
      expect(AppTextStyles.h1.fontWeight, FontWeight.w700);
      expect(AppTextStyles.h2.fontWeight, FontWeight.w700);
      expect(AppTextStyles.h3.fontWeight, FontWeight.w600);
      expect(AppTextStyles.body.fontWeight, FontWeight.w500);
      expect(AppTextStyles.bodySm.fontWeight, FontWeight.w500);
    });
  });

  group('letter-spacing — 큰 글자는 좁히고 마이크로 라벨은 넓힌다', () {
    test('28px 이상은 음수 트래킹', () {
      expect(AppTextStyles.display.letterSpacing, lessThan(0));
      expect(AppTextStyles.h1.letterSpacing, lessThan(0));
    });

    test('label(10px) 은 양수 트래킹 — 대문자 마이크로 라벨', () {
      expect(AppTextStyles.label.letterSpacing, greaterThan(0));
      expect(AppTextStyles.label.fontWeight, FontWeight.w700);
    });
  });

  group('색을 담지 않는다 — 색은 Theme 또는 호출부가 정한다', () {
    test('scale 의 모든 스타일에 color 가 없다', () {
      for (final s in AppTextStyles.scale) {
        expect(s.color, isNull, reason: '${s.fontSize}px 에 색이 박혀 있다');
      }
    });
  });

  group('폐기 토큰 — 이름은 남기고 새 스케일을 가리킨다', () {
    test('제목 토큰이 w800 을 벗어난다', () {
      for (final s in [
        AppTextStyles.heading1,
        AppTextStyles.heading2,
        AppTextStyles.heading3,
        AppTextStyles.heading4,
      ]) {
        expect(s.fontWeight!.value, lessThanOrEqualTo(FontWeight.w700.value));
      }
    });

    test('body 가 15px 로 상향됐다 — spec 4.2 의 14→15', () {
      expect(AppTextStyles.body.fontSize, 15.0);
    });

    test('bodySmall 이 bodySm 을 가리킨다', () {
      expect(AppTextStyles.bodySmall, AppTextStyles.bodySm);
    });

    test('badge 가 label 을 가리킨다', () {
      expect(AppTextStyles.badge, AppTextStyles.label);
    });

    test('caption 이 bodySm(13) 을 가리킨다 — 12px 폐기에 따른 상향', () {
      expect(AppTextStyles.caption, AppTextStyles.bodySm);
      expect(AppTextStyles.caption.fontSize, 13.0);
    });

    test('captionSmall 이 label(10) 을 가리킨다 — 기존 11px', () {
      expect(AppTextStyles.captionSmall, AppTextStyles.label);
    });

    test('폐기 토큰에도 12px 이 없다', () {
      for (final s in [
        AppTextStyles.caption,
        AppTextStyles.captionBold,
        AppTextStyles.captionSmall,
        AppTextStyles.badge,
      ]) {
        expect(s.fontSize, isNot(12.0));
      }
    });
  });

  group('fontFamily', () {
    test('Pretendard 다', () {
      expect(AppTextStyles.fontFamily, 'Pretendard');
    });
  });
}
```

- [ ] **Step 3: 테스트가 실패하는지 확인**

Run: `flutter test test/core/theme/app_text_styles_test.dart`
Expected: FAIL — `AppTextStyles.display` 등이 없어 컴파일 에러

- [ ] **Step 4: `app_text_styles.dart` 전체 교체**

```dart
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

  /// 대문자 마이크로 라벨.
  static const TextStyle label = TextStyle(
    fontSize: 10,
    fontWeight: FontWeight.w700,
    letterSpacing: 0.9, // +0.09em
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

  @Deprecated('AppTextStyles.h2 를 쓸 것. 화면 제목이면 h1. Phase 6에서 제거된다.')
  static const TextStyle heading1 = h2;

  @Deprecated('AppTextStyles.h3 를 쓸 것. Phase 6에서 제거된다.')
  static const TextStyle heading2 = h3;

  @Deprecated('AppTextStyles.h3 를 쓸 것. Phase 6에서 제거된다.')
  static const TextStyle heading3 = h3;

  @Deprecated('AppTextStyles.body 를 쓸 것. Phase 6에서 제거된다.')
  static const TextStyle heading4 = body;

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
```

- [ ] **Step 5: `pubspec.yaml` 폰트 선언 활성화**

`pubspec.yaml:112-119`의 주석 블록을 아래로 교체한다 (`assets:` 블록과 같은 들여쓰기 수준).

```yaml
  fonts:
    - family: Pretendard
      fonts:
        - asset: assets/fonts/Pretendard-Regular.ttf
          weight: 400
        - asset: assets/fonts/Pretendard-Medium.ttf
          weight: 500
        - asset: assets/fonts/Pretendard-SemiBold.ttf
          weight: 600
        - asset: assets/fonts/Pretendard-Bold.ttf
          weight: 700
```

Run: `flutter pub get`
Expected: 에러 없음. 폰트 파일 경로가 틀리면 여기서 잡힌다.

- [ ] **Step 6: 테스트 통과 확인**

Run: `flutter test test/core/theme/app_text_styles_test.dart`
Expected: PASS (6 group, 18 test)

- [ ] **Step 7: 전체 회귀 확인**

Run: `flutter test && flutter analyze`
Expected: 테스트 전부 PASS, analyze 에러 0

`Theme`에 `fontFamily`를 아직 연결하지 않았으므로 앱 화면은 여전히 시스템 폰트다. 연결은 Task 5(`app_theme.dart`)에서 한다.

- [ ] **Step 8: 커밋**

```bash
git add pubspec.yaml assets/fonts/ lib/core/theme/app_text_styles.dart test/core/theme/app_text_styles_test.dart
git commit -m "$(cat <<'MSG'
feat(theme): 타이포 7단 스케일 + Pretendard 탑재

fontSize 18종이 쓰이고 그중 80%(410건)가 11~14px 에 뭉쳐 있어 크기로
위계가 생기지 않았다. 그 보상으로 w900 과 10px 이하 라벨을 쓰고 있었다.

40/28/20/17/15/13/10 7단으로 줄이고, 인접 쌍의 최소 2px 간격을
테스트로 보장한다. 12px(87건)은 13px 과 1px 차이라 폐기했다. w700 을 상한으로 두고 w800/w900 을 폐기한다.
letter-spacing 을 큰 글자는 음수, 10px 라벨은 양수로 넣는다.

폰트를 시스템 기본에서 Pretendard(OFL) 4 weight 로 바꾼다. 한글을
SF Pro/Roboto 폴백으로 w800 렌더하던 뭉개짐이 사라진다.

구 토큰은 @Deprecated 별칭으로 남긴다. body 는 이름이 겹쳐 별칭을
만들 수 없으므로 값만 14→15 로 올려 전 화면에 상향이 적용된다.

Co-Authored-By: Claude Opus 5 <noreply@anthropic.com>
MSG
)"
```

---

## Task 4: Radius 5종 + 아이콘 크기 3종

radius 19종, 아이콘 크기 16종이 쓰이고 있다. 토큰으로 수렴시킨다.

**Files:**
- Modify: `lib/core/theme/app_radius.dart` (전체 교체)
- Create: `lib/core/theme/app_icon_size.dart`
- Test: `test/core/theme/app_radius_test.dart` (신규)

**Interfaces:**
- Consumes: 없음
- Produces: `AppRadius.sm`(10) `md`(14) `lg`(18) `xl`(28) `pill`(9999), `AppRadius.brSm` `brMd` `brLg` `brXl` `brPill` (`BorderRadius`), `AppRadius.brTopXl`, `AppRadius.all → List<double>`. 기존 `xs`(4) `xxl`(24)은 `@Deprecated`. `AppIconSize.sm`(16) `md`(20) `lg`(24) `hero`(48) `stroke`(1.6), `AppIconSize.all → List<double>`.

- [ ] **Step 1: 실패하는 테스트 작성**

`test/core/theme/app_radius_test.dart`:

```dart
import 'package:flutter_test/flutter_test.dart';
import 'package:fishing_competition/core/theme/app_radius.dart';
import 'package:fishing_competition/core/theme/app_icon_size.dart';

void main() {
  group('Radius — 19종을 5종으로', () {
    test('all 은 5개다', () {
      expect(AppRadius.all.length, 5);
    });

    test('허용된 값만 쓴다', () {
      expect(AppRadius.all, [10.0, 14.0, 18.0, 28.0, 9999.0]);
    });

    test('작은 것부터 커진다', () {
      for (var i = 1; i < AppRadius.all.length; i++) {
        expect(AppRadius.all[i], greaterThan(AppRadius.all[i - 1]));
      }
    });

    test('BorderRadius 헬퍼가 토큰 값과 일치한다', () {
      expect(AppRadius.brSm.topLeft.x, AppRadius.sm);
      expect(AppRadius.brMd.topLeft.x, AppRadius.md);
      expect(AppRadius.brLg.topLeft.x, AppRadius.lg);
      expect(AppRadius.brXl.topLeft.x, AppRadius.xl);
      expect(AppRadius.brPill.topLeft.x, AppRadius.pill);
    });

    test('brTopXl 은 위만 둥글다 — 바텀시트', () {
      expect(AppRadius.brTopXl.topLeft.x, AppRadius.xl);
      expect(AppRadius.brTopXl.bottomLeft.x, 0);
    });

    test('버튼 3사이즈가 쓸 radius 가 모두 토큰에 있다', () {
      // lg 48 / md 40 → md(14), sm 32 → sm(10)
      expect(AppRadius.all, contains(14.0));
      expect(AppRadius.all, contains(10.0));
    });
  });

  group('아이콘 크기 — 16종을 3종(+hero)으로', () {
    test('all 은 3개다 — hero 는 EmptyState 전용이라 제외', () {
      expect(AppIconSize.all.length, 3);
      expect(AppIconSize.all, [16.0, 20.0, 24.0]);
    });

    test('4px 간격 — 광학 크기가 구분된다', () {
      expect(AppIconSize.md - AppIconSize.sm, 4.0);
      expect(AppIconSize.lg - AppIconSize.md, 4.0);
    });

    test('hero 는 all 에 없다', () {
      expect(AppIconSize.all, isNot(contains(AppIconSize.hero)));
      expect(AppIconSize.hero, 48.0);
    });

    test('stroke 가 1.6 으로 통일됐다', () {
      expect(AppIconSize.stroke, 1.6);
    });

    test('아이콘이 최소 히트영역 44 를 넘지 않는다 — 버튼이 아이콘을 감싼다', () {
      for (final s in AppIconSize.all) {
        expect(s, lessThan(44.0));
      }
    });
  });
}
```

- [ ] **Step 2: 테스트가 실패하는지 확인**

Run: `flutter test test/core/theme/app_radius_test.dart`
Expected: FAIL — `app_icon_size.dart`가 없어 컴파일 에러

- [ ] **Step 3: `app_radius.dart` 전체 교체**

```dart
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

  /// 작은 것부터 5개. 테스트와 카탈로그에서 쓴다.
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
```

> 기존 `brSm`/`brMd`/`brLg`/`brXl`는 `static final`이었다. `const`로 바꿔도 호출부 타입은 그대로 `BorderRadius`라 깨지지 않는다.

- [ ] **Step 4: `app_icon_size.dart` 생성**

```dart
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
```

- [ ] **Step 5: 테스트 통과 확인**

Run: `flutter test test/core/theme/app_radius_test.dart`
Expected: PASS (2 group, 11 test)

- [ ] **Step 6: 전체 회귀 확인**

Run: `flutter test && flutter analyze`
Expected: 테스트 전부 PASS, analyze 에러 0

- [ ] **Step 7: 커밋**

```bash
git add lib/core/theme/app_radius.dart lib/core/theme/app_icon_size.dart test/core/theme/app_radius_test.dart
git commit -m "$(cat <<'MSG'
feat(theme): radius 19종→5종, 아이콘 크기 16종→3종

radius 가 2부터 999 까지 19가지 값으로 쓰이고 아이콘 size 가 10부터
60까지 16가지로 쓰여, 같은 역할의 요소가 화면마다 다른 모양이었다.

radius 10/14/18/28/pill 5종, 아이콘 16/20/24 3종(+EmptyState 전용 48)
으로 수렴시키고 종류 수를 테스트로 고정한다. 아이콘 선 두께 1.6 도
토큰으로 뺀다.

구 토큰(xs, xxl)은 @Deprecated 별칭으로 남긴다.

Co-Authored-By: Claude Opus 5 <noreply@anthropic.com>
MSG
)"
```

---

## Task 5: Spacing · Elevation · Theme 연결

토큰을 `ThemeData`에 연결해 45개 화면에 실제로 적용한다. **Phase 1에서 외형 변화가 눈에 보이는 지점이다.**

**Files:**
- Modify: `lib/core/theme/app_spacing.dart` (값 추가·조정)
- Modify: `lib/core/theme/app_elevation.dart` (2종으로 축소)
- Modify: `lib/core/theme/app_theme.dart` (darkTheme/lightTheme 새 토큰 반영)
- Test: `test/core/theme/app_theme_test.dart` (신규)

**Interfaces:**
- Consumes: Task 1 `AppColors`, Task 3 `AppTextStyles`, Task 4 `AppRadius`
- Produces: `AppSpacing.section`(32) `block`(48) `listRow`(EdgeInsets), `AppSpacing.card`가 16으로 변경. `AppElevation.modal(Color) → List<BoxShadow>`, `AppElevation.banner(Color) → List<BoxShadow>`; 기존 `sm`/`md`/`lg`는 `@Deprecated`. `AppTheme.darkTheme` / `AppTheme.lightTheme`은 시그니처 불변.

- [ ] **Step 1: 실패하는 테스트 작성**

`test/core/theme/app_theme_test.dart`:

```dart
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fishing_competition/core/theme/app_theme.dart';
import 'package:fishing_competition/core/theme/app_colors.dart';
import 'package:fishing_competition/core/theme/app_radius.dart';
import 'package:fishing_competition/core/theme/app_text_styles.dart';
import 'package:fishing_competition/core/theme/app_spacing.dart';

void main() {
  group('darkTheme — 새 토큰이 연결됐다', () {
    final t = AppTheme.darkTheme;

    test('Pretendard 가 전 앱 기본 폰트다', () {
      expect(t.textTheme.bodyLarge?.fontFamily, AppTextStyles.fontFamily);
      expect(t.appBarTheme.titleTextStyle?.fontFamily, AppTextStyles.fontFamily);
    });

    test('scaffold 배경이 새 bg 다', () {
      expect(t.scaffoldBackgroundColor, AppColors.bg);
    });

    test('colorScheme 이 새 토큰을 쓴다', () {
      expect(t.colorScheme.primary, AppColors.accent);
      expect(t.colorScheme.onPrimary, AppColors.onAccent);
      expect(t.colorScheme.surface, AppColors.surface1);
      expect(t.colorScheme.error, AppColors.danger);
    });

    test('카드에 테두리가 없다 — spec 3.2 테두리 금지', () {
      final shape = t.cardTheme.shape as RoundedRectangleBorder;
      expect(shape.side, BorderSide.none);
      expect(shape.borderRadius, AppRadius.brLg);
    });

    test('입력 필드가 surface3 를 채우고 테두리가 없다', () {
      final d = t.inputDecorationTheme;
      expect(d.fillColor, AppColors.surface3);
      final enabled = d.enabledBorder as OutlineInputBorder;
      expect(enabled.borderSide, BorderSide.none);
      expect(enabled.borderRadius, AppRadius.brMd);
    });

    test('포커스 테두리만 accent 로 남는다 — 접근성상 필요하다', () {
      final focused = t.inputDecorationTheme.focusedBorder as OutlineInputBorder;
      expect(focused.borderSide.color, AppColors.accent);
    });

    test('AppBar 타이틀이 h2 다', () {
      expect(t.appBarTheme.titleTextStyle?.fontSize, AppTextStyles.h2.fontSize);
      expect(t.appBarTheme.titleTextStyle?.fontWeight, AppTextStyles.h2.fontWeight);
    });

    test('바텀시트·다이얼로그가 xl(28) 이다', () {
      final sheet = t.bottomSheetTheme.shape as RoundedRectangleBorder;
      expect(sheet.borderRadius, AppRadius.brTopXl);
      final dialog = t.dialogTheme.shape as RoundedRectangleBorder;
      expect(dialog.borderRadius, AppRadius.brXl);
    });

    test('dividerTheme 두께가 0 에 가깝다 — 구분선 대신 간격을 쓴다', () {
      expect(t.dividerTheme.color, AppColors.surface3);
      expect(t.dividerTheme.thickness, lessThanOrEqualTo(1.0));
    });

    test('textTheme 에 w800 이상이 없다', () {
      final styles = [
        t.textTheme.displayLarge,
        t.textTheme.headlineLarge,
        t.textTheme.headlineMedium,
        t.textTheme.titleLarge,
        t.textTheme.titleMedium,
        t.textTheme.bodyLarge,
        t.textTheme.bodyMedium,
        t.textTheme.labelLarge,
      ].whereType<TextStyle>();
      for (final s in styles) {
        expect(s.fontWeight!.value, lessThanOrEqualTo(FontWeight.w700.value));
      }
    });
  });

  group('lightTheme — Phase 7까지 보류하되 컴파일·구성은 유지한다', () {
    test('생성된다', () {
      expect(AppTheme.lightTheme.brightness, Brightness.light);
    });

    test('Pretendard 를 쓴다', () {
      expect(AppTheme.lightTheme.textTheme.bodyLarge?.fontFamily,
          AppTextStyles.fontFamily);
    });
  });

  group('Spacing', () {
    test('섹션·블록 간격이 추가됐다', () {
      expect(AppSpacing.section, 32.0);
      expect(AppSpacing.block, 48.0);
    });

    test('카드 패딩이 14 에서 16 으로 올랐다', () {
      expect(AppSpacing.card, const EdgeInsets.all(16));
    });

    test('리스트 로우 패딩이 있다', () {
      expect(AppSpacing.listRow,
          const EdgeInsets.symmetric(horizontal: 16, vertical: 13));
    });
  });
}
```

- [ ] **Step 2: 테스트가 실패하는지 확인**

Run: `flutter test test/core/theme/app_theme_test.dart`
Expected: FAIL — `AppSpacing.section` 없음, 카드 테두리 존재, 폰트 미연결

- [ ] **Step 3: `app_spacing.dart` 수정**

`AppSpacing.card`를 `EdgeInsets.all(14)` → `EdgeInsets.all(16)`으로 바꾸고, 클래스 끝에 추가한다.

```dart
  // ── 섹션 간격 ─────────────────────────────────────
  /// 섹션 사이 세로 간격.
  static const double section = 32;

  /// 위험 구역 등 블록을 떼어낼 때.
  static const double block = 48;

  /// 리스트 로우 내부 패딩.
  static const EdgeInsets listRow =
      EdgeInsets.symmetric(horizontal: xl, vertical: lg + 1);

  static const SizedBox gapH32 = SizedBox(height: section);
  static const SizedBox gapH48 = SizedBox(height: block);
```

`listRow`의 `vertical: lg + 1`은 13이다 (`lg` = 12).

- [ ] **Step 4: `app_elevation.dart` 2종으로 축소**

spec §4.6에 따라 섀도우는 모달과 상단 배너 2곳만 쓴다.

```dart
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
```

- [ ] **Step 5: `app_theme.dart` 수정 — darkTheme**

`darkTheme`에서 아래를 변경한다. 나머지는 그대로 둔다.

```dart
  static ThemeData get darkTheme => ThemeData(
        useMaterial3: true,
        brightness: Brightness.dark,
        fontFamily: AppTextStyles.fontFamily,
        scaffoldBackgroundColor: AppColors.bg,
        colorScheme: const ColorScheme.dark(
          primary: AppColors.accent,
          secondary: AppColors.accentDim,
          surface: AppColors.surface1,
          error: AppColors.danger,
          onPrimary: AppColors.onAccent,
          onSurface: AppColors.textPrimary,
        ),
        appBarTheme: AppBarTheme(
          backgroundColor: AppColors.bg,
          foregroundColor: AppColors.textPrimary,
          elevation: 0,
          scrolledUnderElevation: 0,
          centerTitle: false,
          systemOverlayStyle: SystemUiOverlayStyle.light,
          // fontSize 리터럴을 쓰지 않는다 — 토큰에서 파생시킨다.
          titleTextStyle: AppTextStyles.h2.copyWith(
            fontFamily: AppTextStyles.fontFamily,
            color: AppColors.textPrimary,
          ),
        ),
        cardTheme: const CardThemeData(
          color: AppColors.surface1,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: AppRadius.brLg,
            side: BorderSide.none,
          ),
        ),
        inputDecorationTheme: const InputDecorationTheme(
          filled: true,
          fillColor: AppColors.surface3,
          border: OutlineInputBorder(
            borderRadius: AppRadius.brMd,
            borderSide: BorderSide.none,
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: AppRadius.brMd,
            borderSide: BorderSide.none,
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: AppRadius.brMd,
            borderSide: BorderSide(color: AppColors.accent, width: 1.5),
          ),
          errorBorder: OutlineInputBorder(
            borderRadius: AppRadius.brMd,
            borderSide: BorderSide(color: AppColors.danger),
          ),
          focusedErrorBorder: OutlineInputBorder(
            borderRadius: AppRadius.brMd,
            borderSide: BorderSide(color: AppColors.danger, width: 1.5),
          ),
          hintStyle: TextStyle(color: AppColors.textSecondary),
          contentPadding: EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        ),
        dividerTheme: const DividerThemeData(
          color: AppColors.surface3,
          thickness: 1,
          space: 1,
        ),
        bottomNavigationBarTheme: const BottomNavigationBarThemeData(
          backgroundColor: AppColors.surface1,
          selectedItemColor: AppColors.accent,
          unselectedItemColor: AppColors.textSecondary,
          type: BottomNavigationBarType.fixed,
          elevation: 0,
        ),
        tabBarTheme: const TabBarThemeData(
          labelColor: AppColors.accent,
          unselectedLabelColor: AppColors.textSecondary,
          indicatorColor: AppColors.accent,
          indicatorSize: TabBarIndicatorSize.tab,
          dividerColor: Colors.transparent,
        ),
        chipTheme: ChipThemeData(
          backgroundColor: AppColors.surface2,
          selectedColor: AppColors.accent.withValues(alpha: 0.2),
          labelStyle: AppTextStyles.bodySm.copyWith(
            fontFamily: AppTextStyles.fontFamily,
            color: AppColors.textPrimary,
          ),
          side: BorderSide.none,
          shape: const RoundedRectangleBorder(borderRadius: AppRadius.brSm),
        ),
        dialogTheme: DialogThemeData(
          backgroundColor: AppColors.surface1,
          surfaceTintColor: Colors.transparent,
          shape: const RoundedRectangleBorder(borderRadius: AppRadius.brXl),
          titleTextStyle: AppTextStyles.h3.copyWith(
            fontFamily: AppTextStyles.fontFamily,
            color: AppColors.textPrimary,
          ),
          contentTextStyle: AppTextStyles.bodySm.copyWith(
            fontFamily: AppTextStyles.fontFamily,
            color: AppColors.textSecondary,
          ),
        ),
        bottomSheetTheme: const BottomSheetThemeData(
          backgroundColor: AppColors.surface1,
          surfaceTintColor: Colors.transparent,
          shape: RoundedRectangleBorder(borderRadius: AppRadius.brTopXl),
        ),
        snackBarTheme: SnackBarThemeData(
          backgroundColor: AppColors.surface2,
          contentTextStyle: AppTextStyles.body.copyWith(
            fontFamily: AppTextStyles.fontFamily,
            color: AppColors.textPrimary,
          ),
          shape: const RoundedRectangleBorder(borderRadius: AppRadius.brMd),
          behavior: SnackBarBehavior.floating,
        ),
        textTheme: _textTheme(AppColors.textPrimary, AppColors.textSecondary),
      );

  /// 토큰 스케일을 Material `TextTheme` 슬롯에 매핑한다.
  static TextTheme _textTheme(Color primary, Color secondary) {
    TextStyle s(TextStyle base, Color c) => base.copyWith(
          fontFamily: AppTextStyles.fontFamily,
          color: c,
        );
    return TextTheme(
      displayLarge: s(AppTextStyles.display, primary),
      headlineLarge: s(AppTextStyles.h1, primary),
      headlineMedium: s(AppTextStyles.h2, primary),
      titleLarge: s(AppTextStyles.h2, primary),
      titleMedium: s(AppTextStyles.h3, primary),
      bodyLarge: s(AppTextStyles.body, primary),
      bodyMedium: s(AppTextStyles.bodySm, secondary),
      // labelLarge 는 TextButton / OutlinedButton / FilledButton 이 읽는
      // 슬롯이다. lib/features 에 49곳(TextButton 37 · OutlinedButton 10 ·
      // FilledButton 2)이 있으므로 AppButton 의 라벨 스타일(body w700)과
      // 맞춰야 한다. bodySm 으로 두면 49개 버튼이 전보다 작고 가벼워진다.
      labelLarge: s(
        AppTextStyles.body.copyWith(fontWeight: FontWeight.w700),
        primary,
      ),
      labelSmall: s(AppTextStyles.label, secondary),
    );
  }
```

`elevatedButtonTheme`도 토큰 기반으로 바꾼다. 기존 값에 `fontSize: 16` 리터럴이 있어 Task 14 가드(`lib/core/theme/` 의 `fontSize:\s*[0-9]` 금지)를 위반한다. `AppTextStyles.body` 에서 w700 으로 파생시키고 radius 를 `AppRadius.md`, 색을 `accent`/`onAccent` 로 맞춘다.

영향 범위는 작다 — `lib/features` 의 `ElevatedButton` 7곳 중 3곳은 인라인 `ElevatedButton.styleFrom(...)` 으로 테마를 덮어쓰므로, 테마 변경이 실제로 닿는 곳은 `league_create_screen.dart:459` 한 곳이다. 테마 자체는 Phase 6 에서 `ElevatedButton` 사용처와 함께 제거한다.

- [ ] **Step 6: `app_theme.dart` 수정 — lightTheme**

`lightTheme`에도 같은 변경을 적용한다. Phase 7까지 쓰이지 않지만 컴파일과 구조를 맞춰둔다.

```dart
        fontFamily: AppTextStyles.fontFamily,
```
를 `brightness` 다음에 추가하고, `cardTheme`의 `side`를 `BorderSide.none`으로, `inputDecorationTheme`의 `enabledBorder` 테두리를 `BorderSide.none`으로, `error`를 `AppColors.danger`로, `textTheme`을 `_textTheme(AppColors.lightText, AppColors.lightTextSub)`로 바꾼다.

- [ ] **Step 7: 테스트 통과 확인**

Run: `flutter test test/core/theme/app_theme_test.dart`
Expected: PASS (3 group, 15 test)

- [ ] **Step 8: 전체 회귀 + 실기기 확인**

```bash
flutter test && flutter analyze
```
Expected: 테스트 전부 PASS, analyze 에러 0

그다음 앱을 띄워 Phase 1의 효과를 눈으로 확인한다.

```bash
flutter run
```

확인 항목 — 45개 화면이 토큰만으로 바뀌었는지:
- 폰트가 Pretendard로 바뀌었다 (한글 자모가 선명하다)
- 본문 글자가 14→15px로 커졌다
- 카드 테두리가 사라지고 배경 밝기로 구분된다
- 입력 필드 테두리가 사라졌다
- 빨간 요소가 진동하지 않는다 (`#EF4444` → `#FF8A8A`)
- 티어 배지 색이 Material 무지개가 아니다
- 제목이 w800 → w700으로 완화됐다

- [ ] **Step 9: 커밋**

```bash
git add lib/core/theme/ test/core/theme/app_theme_test.dart
git commit -m "$(cat <<'MSG'
feat(theme): 토큰을 ThemeData 에 연결 — 45개 화면 일괄 적용

Pretendard 를 전 앱 기본 폰트로 걸고, 새 surface/text/radius 토큰을
ThemeData 에 반영한다. 카드와 입력 필드의 테두리를 제거하고 배경
밝기로 구분하게 바꾼다. 포커스 테두리는 접근성상 남긴다.

textTheme 을 7단 스케일에 매핑해 Material 슬롯을 쓰는 화면도 새
위계를 따르게 한다.

AppSpacing 에 section(32)/block(48)/listRow 를 추가하고 카드 패딩을
14→16 으로 올린다. AppElevation 은 모달·배너 2종으로 줄인다.

이 커밋으로 Phase 1 이 끝나며, 화면 코드를 건드리지 않고도 45개
화면의 폰트·타이포 위계·색·테두리가 동시에 바뀐다.

Co-Authored-By: Claude Opus 5 <noreply@anthropic.com>
MSG
)"
```

---

# Phase 2 — 공용 위젯

## Task 6: AppTappable — 탭 피드백의 단일 소스

`lib/features`에 직접 만든 탭 요소가 266건 있다. 이들을 흡수할 기반 위젯이다. **이 위젯 하나를 고치면 앱 전체의 눌림 반응이 바뀐다** — 사용자가 요청한 "한 번에 수정 가능하게"의 실체.

Material 리플 대신 scale + 오버레이를 쓴다. 리플은 "Flutter 기본 앱" 신호다.

**Files:**
- Create: `lib/core/widgets/app_tappable.dart`
- Test: `test/core/widgets/app_tappable_test.dart` (신규)

**Interfaces:**
- Consumes: Task 1 `AppColors.surface2`, `AppDurations.instant` (기존)
- Produces:

```dart
class AppTappable extends StatefulWidget {
  const AppTappable({
    super.key,
    required this.child,
    this.onTap,
    this.onLongPress,
    this.radius,
    this.enabled = true,
    this.minHitSize = 44.0,
    this.pressedScale = 0.98,
    this.disabledOpacity = 0.45,
  });

  final Widget child;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final BorderRadius? radius;
  final bool enabled;
  final double minHitSize;
  final double pressedScale;
  final double disabledOpacity;
}
```

`enabled == false` 또는 `onTap == null && onLongPress == null`이면 비활성이다. 비활성일 때 `disabledOpacity`를 적용하고 탭 콜백을 호출하지 않는다.

- [ ] **Step 1: 실패하는 테스트 작성**

`test/core/widgets/app_tappable_test.dart`:

```dart
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fishing_competition/core/theme/app_theme.dart';
import 'package:fishing_competition/core/widgets/app_tappable.dart';

/// 위젯 테스트 공용 래퍼. 앱 테마를 씌워 실제 렌더 조건과 맞춘다.
Widget wrap(Widget child, {Size? size}) => MaterialApp(
      theme: AppTheme.darkTheme,
      home: Scaffold(
        body: Center(
          child: size == null
              ? child
              : SizedBox(width: size.width, height: size.height, child: child),
        ),
      ),
    );

void main() {
  group('탭', () {
    testWidgets('탭하면 onTap 이 호출된다', (tester) async {
      var taps = 0;
      await tester.pumpWidget(wrap(AppTappable(
        onTap: () => taps++,
        child: const Text('눌러'),
      )));

      await tester.tap(find.text('눌러'));
      await tester.pumpAndSettle();

      expect(taps, 1);
    });

    testWidgets('길게 누르면 onLongPress 가 호출된다', (tester) async {
      var longs = 0;
      await tester.pumpWidget(wrap(AppTappable(
        onLongPress: () => longs++,
        child: const Text('눌러'),
      )));

      await tester.longPress(find.text('눌러'));
      await tester.pumpAndSettle();

      expect(longs, 1);
    });
  });

  group('비활성 — 한 곳에서 정의해 앱 전체에 적용된다', () {
    testWidgets('enabled false 면 탭해도 onTap 이 호출되지 않는다', (tester) async {
      var taps = 0;
      await tester.pumpWidget(wrap(AppTappable(
        enabled: false,
        onTap: () => taps++,
        child: const Text('눌러'),
      )));

      await tester.tap(find.text('눌러'));
      await tester.pumpAndSettle();

      expect(taps, 0);
    });

    testWidgets('onTap 이 null 이면 비활성이다', (tester) async {
      await tester.pumpWidget(wrap(const AppTappable(
        onTap: null,
        child: Text('눌러'),
      )));

      final opacity = tester.widget<Opacity>(
        find.ancestor(of: find.text('눌러'), matching: find.byType(Opacity)).first,
      );
      expect(opacity.opacity, 0.45);
    });

    testWidgets('활성이면 불투명도가 1.0 이다', (tester) async {
      await tester.pumpWidget(wrap(AppTappable(
        onTap: () {},
        child: const Text('눌러'),
      )));

      final opacity = tester.widget<Opacity>(
        find.ancestor(of: find.text('눌러'), matching: find.byType(Opacity)).first,
      );
      expect(opacity.opacity, 1.0);
    });
  });

  group('눌림 — Material 리플 대신 scale + 오버레이', () {
    testWidgets('Material InkWell 을 쓰지 않는다 — 리플은 기본 앱 신호다', (tester) async {
      await tester.pumpWidget(wrap(AppTappable(
        onTap: () {},
        child: const Text('눌러'),
      )));

      expect(find.byType(InkWell), findsNothing);
      expect(find.byType(InkResponse), findsNothing);
    });

    testWidgets('누르는 동안 scale 이 1.0 미만으로 줄어든다', (tester) async {
      await tester.pumpWidget(wrap(AppTappable(
        onTap: () {},
        child: const Text('눌러'),
      )));

      final gesture = await tester.startGesture(tester.getCenter(find.text('눌러')));
      await tester.pump(const Duration(milliseconds: 120));
      await tester.pump(const Duration(milliseconds: 60));

      final t = tester.widget<Transform>(
        find.ancestor(of: find.text('눌러'), matching: find.byType(Transform)).first,
      );
      // getMaxScaleOnAxis() 를 쓰면 안 된다 — Transform.scale 은 z 배율을 1.0 으로
      // 두므로 x·y 가 0.98 로 줄어도 최대값은 1.0 이라 축소를 영원히 감지하지
      // 못한다. x 축 배율인 storage[0] 으로 비교한다.
      expect(t.transform.storage[0], lessThan(1.0));

      await gesture.up();
      await tester.pumpAndSettle();
    });

    testWidgets('떼면 scale 이 1.0 으로 돌아온다', (tester) async {
      await tester.pumpWidget(wrap(AppTappable(
        onTap: () {},
        child: const Text('눌러'),
      )));

      final gesture = await tester.startGesture(tester.getCenter(find.text('눌러')));
      await tester.pump(const Duration(milliseconds: 120));
      await gesture.up();
      await tester.pumpAndSettle();

      final t = tester.widget<Transform>(
        find.ancestor(of: find.text('눌러'), matching: find.byType(Transform)).first,
      );
      expect(t.transform.storage[0], closeTo(1.0, 0.001));
    });

    testWidgets('비활성이면 눌러도 scale 이 변하지 않는다', (tester) async {
      await tester.pumpWidget(wrap(const AppTappable(
        onTap: null,
        child: Text('눌러'),
      )));

      final gesture = await tester.startGesture(tester.getCenter(find.text('눌러')));
      await tester.pump(const Duration(milliseconds: 120));

      final t = tester.widget<Transform>(
        find.ancestor(of: find.text('눌러'), matching: find.byType(Transform)).first,
      );
      expect(t.transform.storage[0], closeTo(1.0, 0.001));

      await gesture.up();
      await tester.pumpAndSettle();
    });
  });

  group('최소 히트영역 44×44 — 작은 아이콘도 누를 수 있어야 한다', () {
    testWidgets('12×12 자식도 탭 영역이 44×44 이상이다', (tester) async {
      await tester.pumpWidget(wrap(AppTappable(
        onTap: () {},
        child: const SizedBox(width: 12, height: 12),
      )));

      final size = tester.getSize(find.byType(AppTappable));
      expect(size.width, greaterThanOrEqualTo(44.0));
      expect(size.height, greaterThanOrEqualTo(44.0));
    });

    testWidgets('44 보다 큰 자식은 그대로 둔다 — 레이아웃을 왜곡하지 않는다', (tester) async {
      await tester.pumpWidget(wrap(AppTappable(
        onTap: () {},
        child: const SizedBox(width: 200, height: 60),
      )));

      final size = tester.getSize(find.byType(AppTappable));
      expect(size.width, 200.0);
      expect(size.height, 60.0);
    });

    testWidgets('minHitSize 0 이면 확장하지 않는다 — 리스트 로우처럼 전체폭인 경우', (tester) async {
      await tester.pumpWidget(wrap(AppTappable(
        onTap: () {},
        minHitSize: 0,
        child: const SizedBox(width: 12, height: 12),
      )));

      final size = tester.getSize(find.byType(AppTappable));
      expect(size.width, 12.0);
      expect(size.height, 12.0);
    });

    testWidgets('자식 영역 밖(히트영역 안)을 눌러도 onTap 이 호출된다', (tester) async {
      var taps = 0;
      await tester.pumpWidget(wrap(AppTappable(
        onTap: () => taps++,
        child: const SizedBox(width: 12, height: 12),
      )));

      // 중심에서 18px 벗어난 지점 — 자식(12px) 밖, 히트영역(44px) 안
      final center = tester.getCenter(find.byType(AppTappable));
      await tester.tapAt(center + const Offset(18, 18));
      await tester.pumpAndSettle();

      expect(taps, 1);
    });
  });
}
```

- [ ] **Step 2: 테스트가 실패하는지 확인**

Run: `flutter test test/core/widgets/app_tappable_test.dart`
Expected: FAIL — `app_tappable.dart`가 없어 컴파일 에러

- [ ] **Step 3: `app_tappable.dart` 작성**

```dart
import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_durations.dart';

/// 탭 가능한 모든 요소의 기반 위젯.
///
/// 눌림 반응, 비활성 처리, 최소 히트영역을 **한 곳에서** 정의한다.
/// 이 위젯을 고치면 앱 전체의 탭 반응이 바뀐다.
///
/// `lib/features`에서 `GestureDetector` / `InkWell`을 직접 쓰지 말고
/// 이 위젯이나 이를 기반으로 한 [AppButton] / [AppIconButton] /
/// [AppListRow]를 쓴다. 예외는 실제 제스처(드래그·핀치줌·스와이프)를
/// 처리하는 경우뿐이다 (spec 5.1.1 C).
///
/// Material 리플을 쓰지 않는다 — 리플은 "Flutter 기본 앱"의 신호다.
/// 대신 scale 축소 + surface2 오버레이로 눌림을 표현한다.
class AppTappable extends StatefulWidget {
  const AppTappable({
    super.key,
    required this.child,
    this.onTap,
    this.onLongPress,
    this.radius,
    this.enabled = true,
    this.minHitSize = 44.0,
    this.pressedScale = 0.98,
    this.disabledOpacity = 0.45,
  });

  final Widget child;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;

  /// 눌림 오버레이를 깎을 모서리. 자식의 radius와 맞춘다.
  final BorderRadius? radius;

  /// false면 비활성. [onTap]과 [onLongPress]가 모두 null인 경우도 비활성이다.
  final bool enabled;

  /// 최소 터치 영역 한 변. 자식이 이보다 작으면 영역을 넓힌다.
  /// 전체폭 로우처럼 확장이 필요 없으면 0을 준다.
  final double minHitSize;

  final double pressedScale;
  final double disabledOpacity;

  @override
  State<AppTappable> createState() => _AppTappableState();
}

class _AppTappableState extends State<AppTappable> {
  bool _pressed = false;

  bool get _enabled =>
      widget.enabled && (widget.onTap != null || widget.onLongPress != null);

  DateTime? _pressedAt;

  void _setPressed(bool v) {
    // 해제는 비활성 상태에서도 통과시켜야 한다. 누른 채로 enabled 가 false 가
    // 되면 눌림 상태에 영원히 갇힌다.
    if (_pressed == v || (v && !_enabled)) return;
    setState(() {
      _pressed = v;
      if (v) _pressedAt = DateTime.now();
    });
  }

  /// 짧은 탭에서도 눌림이 한 프레임 이상 보이게 한다.
  ///
  /// `TapGestureRecognizer` 는 `kPressTimeout`(100ms) 이 지나야 `onTapDown` 을
  /// 보내고, 그보다 짧은 탭에서는 `onTapUp` 직전에 동기적으로 보낸다. 그대로
  /// 두면 한 이벤트 안에서 눌림이 켜졌다 꺼져 프레임이 그려지지 않는다 —
  /// 실측: 실제 탭 8프레임 내내 scale 1.000.
  Future<void> _releasePressed() async {
    final held = _pressedAt == null
        ? Duration.zero
        : DateTime.now().difference(_pressedAt!);
    final remain = _minPressVisible - held;
    if (remain > Duration.zero) await Future<void>.delayed(remain);
    if (mounted) _setPressed(false);
  }

  static const Duration _minPressVisible = Duration(milliseconds: 90);

  @override
  Widget build(BuildContext context) {
    final radius = widget.radius ?? BorderRadius.zero;

    Widget result = widget.child;

    // 눌림 오버레이. 자식 위에 얇게 덮는다.
    result = Stack(
      // passthrough 가 필수다. 기본 StackFit.loose 는 부모의 타이트 제약을
      // 느슨하게 바꿔 버리므로, 내용에 맞춰 줄어드는 자식(AppCard·AppListRow)이
      // 전체폭을 채우지 못하고 좌상단으로 쪼그라든다. 실측: 폭 800 기대 → 58.5.
      fit: StackFit.passthrough,
      // 기본 Clip.hardEdge 는 자식이 경계 밖에 그리는 것(아이콘 버튼 배지,
      // 그림자)을 잘라낸다.
      clipBehavior: Clip.none,
      children: [
        result,
        if (_pressed)
          Positioned.fill(
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: AppColors.surface2.withValues(alpha: 0.5),
                  borderRadius: radius,
                ),
              ),
            ),
          ),
      ],
    );

    result = AnimatedScale(
      scale: _pressed ? widget.pressedScale : 1.0,
      duration: AppDurations.instant,
      curve: Curves.easeOut,
      child: result,
    );

    result = Opacity(
      opacity: _enabled ? 1.0 : widget.disabledOpacity,
      child: result,
    );

    if (widget.minHitSize > 0) {
      // `Center`를 쓰지 않는다 — `Center`는 가용 폭을 모두 차지해
      // 200×60 자식도 화면 폭으로 늘어난다. 단일 자식 `Stack`은 자식
      // 크기로 줄어들면서 `ConstrainedBox`의 최소값만 적용받는다.
      result = ConstrainedBox(
        constraints: BoxConstraints(
          minWidth: widget.minHitSize,
          minHeight: widget.minHitSize,
        ),
        // 여기는 loose 를 유지해야 한다 — passthrough 로 바꾸면 44 최소값이
        // 자식에게 강제돼 12px 아이콘이 늘어난다.
        child: Stack(
          alignment: Alignment.center,
          clipBehavior: Clip.none,
          children: [result],
        ),
      );
    }

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: _enabled ? widget.onTap : null,
      onLongPress: _enabled ? widget.onLongPress : null,
      // 비활성일 때 콜백을 등록하지 않는다. 등록하면 TapGestureRecognizer 가
      // 생겨 semantics 에 tap 액션이 남고, 보조기기가 "비활성"으로 표시된
      // 노드에 "두 번 탭하여 실행"을 제안한다. 실측: hasTapAction=true,
      // isEnabled=false 가 동시에 보고됐다.
      // HitTestBehavior.opaque 는 콜백 유무와 무관하므로 의도된 "탭 삼킴"은
      // 그대로 유지된다.
      onTapDown: _enabled ? (_) => _setPressed(true) : null,
      onTapUp: _enabled ? (_) => _releasePressed() : null,
      onTapCancel: _enabled ? () => _releasePressed() : null,
      child: result,
    );
  }
}
```

> `AnimatedScale`은 내부적으로 `Transform`을 만들기 때문에 테스트의 `find.byType(Transform)`이 찾아낸다. `Opacity`를 가장 바깥에 두어 `find.ancestor(...).first`가 `Opacity`를 집는다.

- [ ] **Step 4: 테스트 통과 확인**

Run: `flutter test test/core/widgets/app_tappable_test.dart`
Expected: PASS (4 group, 13 test)

실패하면 `find.ancestor(...).first`가 집는 위젯 순서를 확인한다. `Opacity` → `AnimatedScale`(→`Transform`) → `Stack` → 자식 순서여야 한다.

- [ ] **Step 5: 전체 회귀 확인**

Run: `flutter test && flutter analyze`
Expected: 테스트 전부 PASS, analyze 에러 0

- [ ] **Step 6: 커밋**

```bash
git add lib/core/widgets/app_tappable.dart test/core/widgets/app_tappable_test.dart
git commit -m "$(cat <<'MSG'
feat(widgets): AppTappable 신설 — 탭 피드백의 단일 소스

lib/features 에 직접 만든 탭 요소가 266건 있어 눌림 반응·히트영역·
비활성 처리가 전부 달랐고 한 곳을 고쳐도 반영되지 않았다.

AppTappable 이 그 세 가지를 한 곳에서 정의한다. 이후 AppButton /
AppIconButton / AppListRow 가 이를 기반으로 만들어지므로, 이 위젯을
고치면 앱 전체의 탭 반응이 바뀐다.

Material 리플 대신 scale 0.98 + surface2 오버레이를 쓴다. 리플은
Flutter 기본 앱의 신호다. 자식이 44px 미만이면 히트영역을 44×44 로
넓혀 작은 아이콘도 누를 수 있게 한다.

Co-Authored-By: Claude Opus 5 <noreply@anthropic.com>
MSG
)"
```

---

## Task 7: AppButton 개편

64개 중 59개가 전체폭, 51개가 52px였다. 높이를 48/40/32로 낮추고 `fullWidth` 기본값을 `false`로 뒤집는다. 빨간 채움 `destructive`를 폐기하고 텍스트만 빨간 `danger`로 바꾼다.

**Review Focus 1·2·3의 테스트가 이 Task에 있다.**

**Files:**
- Modify: `lib/core/widgets/app_button.dart` (전체 교체)
- Test: `test/core/widgets/app_button_test.dart` (신규)

**Interfaces:**
- Consumes: Task 6 `AppTappable`, Task 1 `AppColors`, Task 3 `AppTextStyles`, Task 4 `AppRadius` `AppIconSize`
- Produces:

```dart
enum AppButtonVariant { primary, secondary, quiet, danger, dangerSolid }
enum AppButtonSize { sm, md, lg }

class AppButton extends StatelessWidget {
  const AppButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.variant = AppButtonVariant.primary,
    this.size = AppButtonSize.lg,
    this.icon,
    this.loading = false,
    this.fullWidth = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final AppButtonVariant variant;
  final AppButtonSize size;
  final IconData? icon;
  final bool loading;
  final bool fullWidth;

  /// 테스트와 카탈로그에서 쓰는 높이 조회.
  static double heightOf(AppButtonSize size);
}
```

**폐기:** `AppButtonVariant.destructive` `outline` `ghost`, `AppButtonTone` 전체, `disabledColor` `disabledLabelColor` `elevation` 파라미터.

기존 호출부(`lib/features` 41건)가 `variant: AppButtonVariant.ghost` 등을 쓰고 있으므로 **`@Deprecated` 열거값을 남겨야 컴파일이 유지된다.** `ghost` → `quiet`, `outline` → `secondary`, `destructive` → `danger`로 동작한다.

- [ ] **Step 1: 실패하는 테스트 작성**

`test/core/widgets/app_button_test.dart`:

```dart
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fishing_competition/core/theme/app_colors.dart';
import 'package:fishing_competition/core/theme/app_theme.dart';
import 'package:fishing_competition/core/widgets/app_button.dart';
import 'package:fishing_competition/core/widgets/app_tappable.dart';

// `SizedBox(width:)` 를 쓰면 안 된다 — 자식에게 **타이트한** 폭을 주므로
// 버튼이 fullWidth 와 무관하게 그 폭을 채우고, "기본값은 전체폭이 아니다"
// 테스트가 통과할 수 없다. 느슨한 상한을 주려면 ConstrainedBox 를 쓴다.
// 타이트 제약 동작은 별도 테스트로 따로 검증한다.
Widget wrap(Widget child, {double? maxWidth, double textScale = 1.0}) => MaterialApp(
      theme: AppTheme.darkTheme,
      home: MediaQuery(
        data: MediaQueryData(textScaler: TextScaler.linear(textScale)),
        child: Scaffold(
          body: Center(
            child: maxWidth == null
                ? child
                : ConstrainedBox(
                    constraints: BoxConstraints(maxWidth: maxWidth),
                    child: child,
                  ),
          ),
        ),
      ),
    );

/// 버튼 배경을 그리는 DecoratedBox 의 색.
Color? bgOf(WidgetTester tester) {
  final box = tester.widget<DecoratedBox>(
    find.descendant(of: find.byType(AppButton), matching: find.byType(DecoratedBox)).first,
  );
  return (box.decoration as BoxDecoration).color;
}

void main() {
  group('높이 — 52/44/36 에서 48/40/32 로', () {
    test('heightOf 가 새 값을 돌려준다', () {
      expect(AppButton.heightOf(AppButtonSize.lg), 48.0);
      expect(AppButton.heightOf(AppButtonSize.md), 40.0);
      expect(AppButton.heightOf(AppButtonSize.sm), 32.0);
    });

    testWidgets('렌더된 높이가 토큰과 일치한다', (tester) async {
      for (final (s, h) in [
        (AppButtonSize.lg, 48.0),
        (AppButtonSize.md, 40.0),
        (AppButtonSize.sm, 32.0),
      ]) {
        await tester.pumpWidget(wrap(AppButton(
          label: '저장',
          size: s,
          onPressed: () {},
        )));
        expect(tester.getSize(find.byType(AppButton)).height, h,
            reason: '$s 의 높이가 $h 가 아니다');
      }
    });
  });

  group('fullWidth — 기본값을 true 에서 false 로 뒤집는다', () {
    testWidgets('기본값은 false 다 — 전체폭이 아니다', (tester) async {
      await tester.pumpWidget(wrap(
        AppButton(label: '저장', onPressed: () {}),
        maxWidth: 300,
      ));
      expect(tester.getSize(find.byType(AppButton)).width, lessThan(300.0));
    });

    testWidgets('fullWidth true 면 부모 폭을 채운다', (tester) async {
      await tester.pumpWidget(wrap(
        AppButton(label: '저장', fullWidth: true, onPressed: () {}),
        maxWidth: 300,
      ));
      expect(tester.getSize(find.byType(AppButton)).width, 300.0);
    });
  });

  group('variant — 빨간 채움을 폐기한다', () {
    testWidgets('primary 는 accent 채움이다', (tester) async {
      await tester.pumpWidget(wrap(AppButton(
        label: '저장',
        onPressed: () {},
      )));
      expect(bgOf(tester), AppColors.accent);
    });

    testWidgets('secondary 는 surface2 채움이고 테두리가 없다', (tester) async {
      await tester.pumpWidget(wrap(AppButton(
        label: '취소',
        variant: AppButtonVariant.secondary,
        onPressed: () {},
      )));
      expect(bgOf(tester), AppColors.surface2);

      final box = tester.widget<DecoratedBox>(
        find.descendant(of: find.byType(AppButton), matching: find.byType(DecoratedBox)).first,
      );
      expect((box.decoration as BoxDecoration).border, isNull);
    });

    testWidgets('quiet 는 배경이 투명하다', (tester) async {
      await tester.pumpWidget(wrap(AppButton(
        label: '취소',
        variant: AppButtonVariant.quiet,
        onPressed: () {},
      )));
      expect(bgOf(tester), Colors.transparent);
    });

    testWidgets('danger 는 배경이 투명하고 라벨만 빨강이다 — 빨강 1겹', (tester) async {
      await tester.pumpWidget(wrap(AppButton(
        label: '삭제',
        variant: AppButtonVariant.danger,
        onPressed: () {},
      )));

      expect(bgOf(tester), Colors.transparent);
      final text = tester.widget<Text>(find.text('삭제'));
      expect(text.style?.color, AppColors.danger);
    });

    testWidgets('dangerSolid 만 면 채움이다 — 최종 확인 다이얼로그 전용', (tester) async {
      await tester.pumpWidget(wrap(AppButton(
        label: '삭제',
        variant: AppButtonVariant.dangerSolid,
        onPressed: () {},
      )));
      expect(bgOf(tester), AppColors.dangerSolid);
    });
  });

  group('폐기 variant — 이름은 남기고 새 동작을 한다', () {
    testWidgets('ghost 는 quiet 처럼 투명 배경이다', (tester) async {
      await tester.pumpWidget(wrap(AppButton(
        label: '취소',
        // ignore: deprecated_member_use_from_same_package
        variant: AppButtonVariant.ghost,
        onPressed: () {},
      )));
      expect(bgOf(tester), Colors.transparent);
    });

    testWidgets('outline 은 secondary 처럼 면 채움이고 테두리가 없다', (tester) async {
      await tester.pumpWidget(wrap(AppButton(
        label: '확인',
        // ignore: deprecated_member_use_from_same_package
        variant: AppButtonVariant.outline,
        onPressed: () {},
      )));
      expect(bgOf(tester), AppColors.surface2);
    });

    testWidgets('destructive 는 빨간 채움이 아니라 danger 처럼 텍스트만 빨강이다', (tester) async {
      await tester.pumpWidget(wrap(AppButton(
        label: '삭제',
        // ignore: deprecated_member_use_from_same_package
        variant: AppButtonVariant.destructive,
        onPressed: () {},
      )));

      expect(bgOf(tester), Colors.transparent);
      expect(tester.widget<Text>(find.text('삭제')).style?.color, AppColors.danger);
    });
  });

  group('상태', () {
    testWidgets('탭하면 onPressed 가 호출된다', (tester) async {
      var taps = 0;
      await tester.pumpWidget(wrap(AppButton(
        label: '저장',
        onPressed: () => taps++,
      )));

      await tester.tap(find.byType(AppButton));
      await tester.pumpAndSettle();

      expect(taps, 1);
    });

    testWidgets('onPressed null 이면 탭이 무시된다', (tester) async {
      await tester.pumpWidget(wrap(const AppButton(
        label: '저장',
        onPressed: null,
      )));

      await tester.tap(find.byType(AppButton));
      await tester.pumpAndSettle();
      // 예외 없이 통과하면 성공. AppTappable 이 비활성 처리한다.
      expect(find.byType(AppTappable), findsOneWidget);
    });

    testWidgets('AppTappable 을 경유한다 — 눌림 반응이 단일 소스를 따른다', (tester) async {
      await tester.pumpWidget(wrap(AppButton(label: '저장', onPressed: () {})));
      expect(find.byType(AppTappable), findsOneWidget);
      expect(find.byType(InkWell), findsNothing);
    });

    testWidgets('loading 이면 라벨 대신 스피너가 나온다', (tester) async {
      await tester.pumpWidget(wrap(AppButton(
        label: '저장',
        loading: true,
        onPressed: () {},
      )));

      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(find.text('저장'), findsNothing);
    });

    testWidgets('loading 이면 탭이 무시된다', (tester) async {
      var taps = 0;
      await tester.pumpWidget(wrap(AppButton(
        label: '저장',
        loading: true,
        onPressed: () => taps++,
      )));

      await tester.tap(find.byType(AppButton));
      await tester.pumpAndSettle();

      expect(taps, 0);
    });

    // Review Focus 3
    testWidgets('loading 과 onPressed null 이 동시면 loading 이 이긴다', (tester) async {
      await tester.pumpWidget(wrap(const AppButton(
        label: '저장',
        loading: true,
        onPressed: null,
      )));

      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(find.text('저장'), findsNothing);
    });
  });

  group('아이콘 — 예외 3가지만 허용하되 기능은 유지한다', () {
    testWidgets('icon 을 주면 라벨 왼쪽에 나온다', (tester) async {
      await tester.pumpWidget(wrap(AppButton(
        label: '복사',
        icon: Icons.copy,
        onPressed: () {},
      )));

      expect(find.byIcon(Icons.copy), findsOneWidget);
      expect(tester.getCenter(find.byIcon(Icons.copy)).dx,
          lessThan(tester.getCenter(find.text('복사')).dx));
    });

    testWidgets('icon 크기가 AppIconSize 토큰을 따른다', (tester) async {
      await tester.pumpWidget(wrap(AppButton(
        label: '복사',
        icon: Icons.copy,
        onPressed: () {},
      )));

      final icon = tester.widget<Icon>(find.byIcon(Icons.copy));
      expect([16.0, 20.0, 24.0], contains(icon.size));
    });

    testWidgets('icon 이 없으면 라벨만 나온다', (tester) async {
      await tester.pumpWidget(wrap(AppButton(label: '저장', onPressed: () {})));
      expect(find.byType(Icon), findsNothing);
    });
  });

  group('radius — 토큰 5종만 쓴다', () {
    testWidgets('lg/md 는 14, sm 은 10 이다', (tester) async {
      for (final (s, r) in [
        (AppButtonSize.lg, 14.0),
        (AppButtonSize.md, 14.0),
        (AppButtonSize.sm, 10.0),
      ]) {
        await tester.pumpWidget(wrap(AppButton(
          label: '저장',
          size: s,
          onPressed: () {},
        )));

        final box = tester.widget<DecoratedBox>(
          find.descendant(of: find.byType(AppButton), matching: find.byType(DecoratedBox)).first,
        );
        final br = (box.decoration as BoxDecoration).borderRadius as BorderRadius;
        expect(br.topLeft.x, r, reason: '$s 의 radius 가 $r 이 아니다');
      }
    });
  });

  group('긴 라벨 / 글자 확대 — 실제 사용자 입력 조건', () {
    // Review Focus 1
    testWidgets('긴 한글 라벨이 좁은 폭에서 오버플로우하지 않고 한 줄 ellipsis 된다',
        (tester) async {
      await tester.pumpWidget(wrap(
        AppButton(
          label: '참가 신청을 취소하고 리그에서 완전히 나가기',
          fullWidth: true,
          onPressed: () {},
        ),
        maxWidth: 140,
      ));

      expect(tester.takeException(), isNull);

      final text = tester.widget<Text>(
        find.text('참가 신청을 취소하고 리그에서 완전히 나가기'),
      );
      expect(text.maxLines, 1);
      expect(text.overflow, TextOverflow.ellipsis);
    });

    // Review Focus 2
    testWidgets('글자 크기 2.0배에서도 라벨이 잘리지 않는다 — 높이가 늘어난다',
        (tester) async {
      await tester.pumpWidget(wrap(
        AppButton(label: '저장', fullWidth: true, onPressed: () {}),
        maxWidth: 300,
        textScale: 2.0,
      ));

      expect(tester.takeException(), isNull);
      // 48px 고정이면 30px 글자가 잘린다. 높이가 늘어나야 한다.
      expect(tester.getSize(find.byType(AppButton)).height,
          greaterThan(AppButton.heightOf(AppButtonSize.lg)));
    });

    testWidgets('글자 크기 1.0배에서는 높이가 토큰 그대로다', (tester) async {
      await tester.pumpWidget(wrap(
        AppButton(label: '저장', onPressed: () {}),
        textScale: 1.0,
      ));
      expect(tester.getSize(find.byType(AppButton)).height, 48.0);
    });
  });
}
```

- [ ] **Step 2: 테스트가 실패하는지 확인**

Run: `flutter test test/core/widgets/app_button_test.dart`
Expected: FAIL — `AppButtonVariant.quiet` 없음, `AppButton.heightOf` 없음

- [ ] **Step 3: `app_button.dart` 전체 교체**

```dart
import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_icon_size.dart';
import '../theme/app_radius.dart';
import '../theme/app_spacing.dart';
import '../theme/app_text_styles.dart';
import 'app_tappable.dart';

/// 버튼 변형.
enum AppButtonVariant {
  /// 주 액션. accent 채움. **화면당 1개**로 제한한다.
  primary,

  /// 보조 액션. surface2 면. 테두리 없음.
  secondary,

  /// 3차 액션. 배경 없음, 중성 텍스트. (취소 등)
  quiet,

  /// 파괴적 액션. 배경 없음, 빨간 텍스트만 — 빨강 1겹.
  danger,

  /// 면 채움 빨강. **최종 확인 다이얼로그 전용.**
  dangerSolid,

  @Deprecated('AppButtonVariant.quiet 를 쓸 것. Phase 6에서 제거된다.')
  ghost,

  @Deprecated('AppButtonVariant.secondary 를 쓸 것. Phase 6에서 제거된다.')
  outline,

  @Deprecated('AppButtonVariant.danger 를 쓸 것. 빨간 채움은 폐기했다. Phase 6에서 제거된다.')
  destructive,
}

/// 버튼 높이. lg 48 / md 40 / sm 32.
enum AppButtonSize { sm, md, lg }

/// 폐기 예정. variant 로 색을 표현한다.
@Deprecated('variant 로 표현할 것. Phase 6에서 제거된다.')
enum AppButtonTone { accent, error, neutral }

/// 디자인 시스템 표준 버튼.
///
/// [AppTappable]을 경유하므로 눌림·비활성 반응이 앱 전체와 같다.
///
/// **규칙**
/// - 전체폭([fullWidth])은 화면의 주 액션 1개만. 기본값은 `false`다.
/// - 보조 액션은 `md`(40) 인라인, 3차는 `quiet`.
/// - 파괴적 액션은 [AppButtonVariant.danger] — 빨간 채움을 쓰지 않는다.
/// - [icon]은 예외 3가지만 (의미 추가 / 로딩 전환 / 아이콘 전용 버튼은
///   [AppIconButton]). 라벨을 중복하는 장식 아이콘은 넣지 않는다.
class AppButton extends StatelessWidget {
  const AppButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.variant = AppButtonVariant.primary,
    this.size = AppButtonSize.lg,
    this.icon,
    this.loading = false,
    this.fullWidth = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final AppButtonVariant variant;
  final AppButtonSize size;

  /// 의미를 추가하는 아이콘만 넣는다 (복사, 외부링크 등).
  final IconData? icon;

  /// true면 라벨 대신 스피너를 보이고 탭을 막는다.
  /// [onPressed]가 null인 경우보다 우선한다.
  final bool loading;

  /// 기본값 `false`. 화면의 주 액션에만 `true`를 준다.
  final bool fullWidth;

  static double heightOf(AppButtonSize size) => switch (size) {
        AppButtonSize.lg => 48,
        AppButtonSize.md => 40,
        AppButtonSize.sm => 32,
      };

  static double _radiusOf(AppButtonSize size) =>
      size == AppButtonSize.sm ? AppRadius.sm : AppRadius.md;

  static TextStyle _textStyleOf(AppButtonSize size) => switch (size) {
        AppButtonSize.lg ||
        AppButtonSize.md =>
          AppTextStyles.body.copyWith(fontWeight: FontWeight.w700),
        AppButtonSize.sm =>
          AppTextStyles.bodySm.copyWith(fontWeight: FontWeight.w700),
      };

  static double _iconSizeOf(AppButtonSize size) =>
      size == AppButtonSize.sm ? AppIconSize.sm : AppIconSize.md;

  static double _padXOf(AppButtonSize size) => switch (size) {
        AppButtonSize.lg => AppSpacing.xxl,
        AppButtonSize.md => AppSpacing.xl,
        AppButtonSize.sm => AppSpacing.lg,
      };

  _Colors _colors() {
    switch (variant) {
      case AppButtonVariant.primary:
        return const _Colors(bg: AppColors.accent, fg: AppColors.onAccent);
      case AppButtonVariant.secondary:
      // ignore: deprecated_member_use_from_same_package
      case AppButtonVariant.outline:
        return const _Colors(bg: AppColors.surface2, fg: AppColors.textPrimary);
      case AppButtonVariant.quiet:
      // ignore: deprecated_member_use_from_same_package
      case AppButtonVariant.ghost:
        return const _Colors(bg: Colors.transparent, fg: AppColors.textSecondary);
      case AppButtonVariant.danger:
      // ignore: deprecated_member_use_from_same_package
      case AppButtonVariant.destructive:
        return const _Colors(bg: Colors.transparent, fg: AppColors.danger);
      case AppButtonVariant.dangerSolid:
        return const _Colors(bg: AppColors.dangerSolid, fg: Color(0xFFFFFFFF));
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = _colors();
    final h = heightOf(size);
    final br = BorderRadius.circular(_radiusOf(size));
    final style = _textStyleOf(size).copyWith(color: c.fg);
    final iconSize = _iconSizeOf(size);

    final Widget content = loading
        ? Row(
            // 라벨과 같은 정렬 규칙을 쓴다. 그러지 않으면 fullWidth에서
            // 스피너가 왼쪽에 붙는다.
            mainAxisSize: fullWidth ? MainAxisSize.max : MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              SizedBox(
                width: iconSize,
                height: iconSize,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  valueColor: AlwaysStoppedAnimation(c.fg),
                ),
              ),
            ],
          )
        : Row(
            // fullWidth가 아니면 내용 폭에 맞춘다. max로 두면 부모 폭을
            // 다 먹어 fullWidth: false가 무의미해진다.
            mainAxisSize: fullWidth ? MainAxisSize.max : MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              if (icon != null) ...[
                Icon(icon, size: iconSize, color: c.fg),
                const SizedBox(width: AppSpacing.sm),
              ],
              Flexible(
                child: Text(
                  label,
                  style: style,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                ),
              ),
            ],
          );

    // 글자 크기 확대 시 48px 고정이면 라벨이 잘린다. 최소 높이로 두고
    // 내용이 더 크면 늘어나게 한다 (Review Focus 2).
    //
    // `Center`로 감싸지 않는다 — `Center`는 가용 폭을 모두 차지해
    // `fullWidth: false`를 무력화한다. 세로 정렬은 `ConstrainedBox`의
    // minHeight + Row의 `CrossAxisAlignment.center`가 처리한다.
    Widget body = ConstrainedBox(
      constraints: BoxConstraints(minHeight: h),
      child: Padding(
        padding: EdgeInsets.symmetric(
          horizontal: _padXOf(size),
          // sm 은 4 여야 한다. 균일하게 8 을 주면 내용 높이(bodySm 13 × 1.45
          // ≈ 18.8) + 16 = 34.8 이 되어 minHeight 32 를 넘어버린다.
          vertical: size == AppButtonSize.sm ? AppSpacing.xs : AppSpacing.md,
        ),
        child: content,
      ),
    );

    body = DecoratedBox(
      decoration: BoxDecoration(color: c.bg, borderRadius: br),
      child: body,
    );

    final tappable = AppTappable(
      onTap: onPressed,
      enabled: !loading,
      radius: br,
      minHitSize: 0,
      // 로딩은 "비활성"이 아니라 "작업 중"이다. AppTappable 의 기본 비활성
      // 페이드(0.45)를 그대로 받으면 로딩 버튼이 꺼진 것처럼 보인다.
      // 탭은 막되 불투명도는 유지한다.
      disabledOpacity: loading ? 1.0 : 0.45,
      child: body,
    );

    return fullWidth
        ? SizedBox(width: double.infinity, child: tappable)
        : tappable;
  }
}

class _Colors {
  const _Colors({required this.bg, required this.fg});
  final Color bg;
  final Color fg;
}
```

> `AppTappable(minHitSize: 0)`을 쓰는 이유: 버튼은 이미 32px 이상 높이를 보장하고, 44px 확장을 켜면 `sm`(32) 버튼의 렌더 높이가 44가 되어 테스트와 레이아웃이 깨진다. `sm` 버튼은 호출부에서 주변 여백으로 터치 영역을 확보한다.

- [ ] **Step 4: 테스트 통과 확인**

Run: `flutter test test/core/widgets/app_button_test.dart`
Expected: PASS (8 group, 24 test)

`vertical: AppSpacing.md`(8) 때문에 `textScale 1.0`에서 높이가 48을 넘으면 `_padXOf`/`vertical` 값을 조정한다. `body`(15px, height 1.45) → 약 22px + 패딩 16 = 38 < 48이므로 `minHeight` 48이 이긴다.

- [ ] **Step 5: 기존 호출부 컴파일 확인**

`lib/features`의 41개 호출부가 폐기 열거값과 제거된 파라미터를 쓰고 있을 수 있다.

Run: `flutter analyze 2>&1 | grep -E "error" | head -30`
Expected: 에러 0

에러가 나면 원인별로 처리한다 — `tone:` / `disabledColor:` / `disabledLabelColor:` / `elevation:` 파라미터를 쓰는 호출부는 **해당 인자만 삭제**한다 (Phase 1~2는 `lib/features`를 안 건드리는 원칙이지만, 컴파일을 깨뜨리지 않기 위한 최소 수정은 허용한다). 삭제한 파일 목록을 커밋 메시지에 남긴다.

- [ ] **Step 6: 전체 회귀 확인**

Run: `flutter test && flutter analyze`
Expected: 테스트 전부 PASS, analyze 에러 0

- [ ] **Step 7: 커밋**

```bash
git add lib/core/widgets/app_button.dart test/core/widgets/app_button_test.dart lib/features
git commit -m "$(cat <<'MSG'
feat(widgets): AppButton 개편 — 48/40/32, fullWidth 기본 false

64개 버튼 중 59개가 전체폭이고 51개가 52px 였다. 모든 화면이 거대한
블록 버튼으로 끝나 무엇이 주 액션인지 구분되지 않았다.

높이를 48/40/32 로 낮추고 fullWidth 기본값을 true→false 로 뒤집어,
전체폭을 쓰려면 명시해야 하게 만든다. AppTappable 을 경유해 눌림·
비활성 반응이 앱 전체와 같아진다.

빨간 채움 destructive 를 폐기하고 텍스트만 빨간 danger 로 바꾼다.
면 채움은 dangerSolid 로 분리해 최종 확인 다이얼로그에만 쓴다.
outline 은 secondary 로 흡수하고 테두리를 없앤다. tone 파라미터 폐기.

실사용 조건을 테스트로 고정한다 — 긴 한글 라벨 한 줄 ellipsis,
글자 크기 2.0배에서 높이 확장, loading 과 onPressed null 동시 지정 시
loading 우선.

Co-Authored-By: Claude Opus 5 <noreply@anthropic.com>
MSG
)"
```

---

## Task 8: AppIconButton

`IconButton` 61건을 흡수한다. 아이콘 전용 버튼의 단일 소스.

**Files:**
- Create: `lib/core/widgets/app_icon_button.dart`
- Test: `test/core/widgets/app_icon_button_test.dart` (신규)

**Interfaces:**
- Consumes: Task 6 `AppTappable`, Task 1 `AppColors`, Task 4 `AppRadius` `AppIconSize`
- Produces:

```dart
enum AppIconButtonSize { sm, md }

class AppIconButton extends StatelessWidget {
  const AppIconButton({
    super.key,
    required this.icon,
    required this.onTap,
    required this.semanticLabel,
    this.size = AppIconButtonSize.md,
    this.color,
    this.filled = false,
    this.badge = false,
  });

  final IconData icon;
  final VoidCallback? onTap;
  final String semanticLabel;
  final AppIconButtonSize size;
  final Color? color;
  final bool filled;
  final bool badge;

  static double boxOf(AppIconButtonSize size);
}
```

`badge: true`면 우상단에 6px `AppColors.live` 점을 찍는다 — 피드·DM·알림의 안읽음 표시(현재 `Colors.red` 9px 직접 사용 4곳)를 흡수한다.

- [ ] **Step 1: 실패하는 테스트 작성**

`test/core/widgets/app_icon_button_test.dart`:

```dart
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fishing_competition/core/theme/app_colors.dart';
import 'package:fishing_competition/core/theme/app_icon_size.dart';
import 'package:fishing_competition/core/theme/app_theme.dart';
import 'package:fishing_competition/core/widgets/app_icon_button.dart';
import 'package:fishing_competition/core/widgets/app_tappable.dart';

Widget wrap(Widget child) => MaterialApp(
      theme: AppTheme.darkTheme,
      home: Scaffold(body: Center(child: child)),
    );

void main() {
  group('크기 — sm 32 / md 40', () {
    test('boxOf 가 토큰 값을 돌려준다', () {
      expect(AppIconButton.boxOf(AppIconButtonSize.md), 40.0);
      expect(AppIconButton.boxOf(AppIconButtonSize.sm), 32.0);
    });

    testWidgets('렌더 크기가 정사각이다', (tester) async {
      for (final (s, box) in [
        (AppIconButtonSize.md, 40.0),
        (AppIconButtonSize.sm, 32.0),
      ]) {
        await tester.pumpWidget(wrap(AppIconButton(
          icon: Icons.share,
          semanticLabel: '공유',
          size: s,
          onTap: () {},
        )));

        final size = tester.getSize(find.byType(AppIconButton));
        expect(size.width, box);
        expect(size.height, box);
      }
    });

    testWidgets('아이콘 크기가 AppIconSize 토큰을 따른다', (tester) async {
      await tester.pumpWidget(wrap(AppIconButton(
        icon: Icons.share,
        semanticLabel: '공유',
        onTap: () {},
      )));

      expect(tester.widget<Icon>(find.byType(Icon)).size, AppIconSize.md);
    });

    testWidgets('sm 은 작은 아이콘을 쓴다', (tester) async {
      await tester.pumpWidget(wrap(AppIconButton(
        icon: Icons.share,
        semanticLabel: '공유',
        size: AppIconButtonSize.sm,
        onTap: () {},
      )));

      expect(tester.widget<Icon>(find.byType(Icon)).size, AppIconSize.sm);
    });
  });

  group('모양', () {
    testWidgets('기본은 배경이 없다', (tester) async {
      await tester.pumpWidget(wrap(AppIconButton(
        icon: Icons.share,
        semanticLabel: '공유',
        onTap: () {},
      )));

      final box = tester.widget<DecoratedBox>(
        find.descendant(of: find.byType(AppIconButton), matching: find.byType(DecoratedBox)).first,
      );
      expect((box.decoration as BoxDecoration).color, Colors.transparent);
    });

    testWidgets('filled 면 surface2 배경이다', (tester) async {
      await tester.pumpWidget(wrap(AppIconButton(
        icon: Icons.share,
        semanticLabel: '공유',
        filled: true,
        onTap: () {},
      )));

      final box = tester.widget<DecoratedBox>(
        find.descendant(of: find.byType(AppIconButton), matching: find.byType(DecoratedBox)).first,
      );
      expect((box.decoration as BoxDecoration).color, AppColors.surface2);
    });

    testWidgets('테두리가 없다', (tester) async {
      await tester.pumpWidget(wrap(AppIconButton(
        icon: Icons.share,
        semanticLabel: '공유',
        filled: true,
        onTap: () {},
      )));

      final box = tester.widget<DecoratedBox>(
        find.descendant(of: find.byType(AppIconButton), matching: find.byType(DecoratedBox)).first,
      );
      expect((box.decoration as BoxDecoration).border, isNull);
    });

    testWidgets('기본 아이콘 색이 textSecondary 다', (tester) async {
      await tester.pumpWidget(wrap(AppIconButton(
        icon: Icons.share,
        semanticLabel: '공유',
        onTap: () {},
      )));

      expect(tester.widget<Icon>(find.byType(Icon)).color, AppColors.textSecondary);
    });

    testWidgets('color 를 주면 그 색을 쓴다', (tester) async {
      await tester.pumpWidget(wrap(AppIconButton(
        icon: Icons.share,
        semanticLabel: '공유',
        color: AppColors.accent,
        onTap: () {},
      )));

      expect(tester.widget<Icon>(find.byType(Icon)).color, AppColors.accent);
    });
  });

  group('안읽음 배지 — Colors.red 9px 직접 사용 4곳을 흡수한다', () {
    testWidgets('badge false 면 점이 없다', (tester) async {
      await tester.pumpWidget(wrap(AppIconButton(
        icon: Icons.notifications,
        semanticLabel: '알림',
        onTap: () {},
      )));

      expect(find.byKey(const Key('app-icon-button-badge')), findsNothing);
    });

    testWidgets('badge true 면 live 색 6px 점이 나온다', (tester) async {
      await tester.pumpWidget(wrap(AppIconButton(
        icon: Icons.notifications,
        semanticLabel: '알림',
        badge: true,
        onTap: () {},
      )));

      final dot = find.byKey(const Key('app-icon-button-badge'));
      expect(dot, findsOneWidget);
      expect(tester.getSize(dot), const Size(6, 6));

      final box = tester.widget<DecoratedBox>(
        find.descendant(of: dot, matching: find.byType(DecoratedBox)).first,
      );
      expect((box.decoration as BoxDecoration).color, AppColors.live);
    });
  });

  group('탭 / 접근성', () {
    testWidgets('탭하면 onTap 이 호출된다', (tester) async {
      var taps = 0;
      await tester.pumpWidget(wrap(AppIconButton(
        icon: Icons.share,
        semanticLabel: '공유',
        onTap: () => taps++,
      )));

      await tester.tap(find.byType(AppIconButton));
      await tester.pumpAndSettle();

      expect(taps, 1);
    });

    testWidgets('AppTappable 을 경유한다', (tester) async {
      await tester.pumpWidget(wrap(AppIconButton(
        icon: Icons.share,
        semanticLabel: '공유',
        onTap: () {},
      )));

      expect(find.byType(AppTappable), findsOneWidget);
      expect(find.byType(IconButton), findsNothing);
    });

    testWidgets('semanticLabel 이 접근성 트리에 들어간다', (tester) async {
      await tester.pumpWidget(wrap(AppIconButton(
        icon: Icons.share,
        semanticLabel: '공유',
        onTap: () {},
      )));

      expect(find.bySemanticsLabel('공유'), findsOneWidget);
    });
  });
}
```

- [ ] **Step 2: 테스트가 실패하는지 확인**

Run: `flutter test test/core/widgets/app_icon_button_test.dart`
Expected: FAIL — `app_icon_button.dart`가 없어 컴파일 에러

- [ ] **Step 3: `app_icon_button.dart` 작성**

```dart
import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_icon_size.dart';
import '../theme/app_radius.dart';
import 'app_tappable.dart';

/// 아이콘 버튼 크기. md 40 / sm 32.
enum AppIconButtonSize { sm, md }

/// 아이콘 전용 버튼.
///
/// Material `IconButton`을 대체한다. 라벨이 있는 버튼은 [AppButton]을
/// 쓴다.
///
/// 아이콘은 `LucideIcons.*`만 쓴다 (spec 4.4).
class AppIconButton extends StatelessWidget {
  const AppIconButton({
    super.key,
    required this.icon,
    required this.onTap,
    required this.semanticLabel,
    this.size = AppIconButtonSize.md,
    this.color,
    this.filled = false,
    this.badge = false,
  });

  final IconData icon;
  final VoidCallback? onTap;

  /// 스크린리더가 읽을 이름. 아이콘만 있는 버튼은 필수다.
  final String semanticLabel;

  final AppIconButtonSize size;

  /// 기본 [AppColors.textSecondary].
  final Color? color;

  /// true면 surface2 배경을 넣는다.
  final bool filled;

  /// 우상단 안읽음 점.
  final bool badge;

  static double boxOf(AppIconButtonSize size) =>
      size == AppIconButtonSize.md ? 40 : 32;

  static double _iconOf(AppIconButtonSize size) =>
      size == AppIconButtonSize.md ? AppIconSize.md : AppIconSize.sm;

  @override
  Widget build(BuildContext context) {
    final box = boxOf(size);
    final br = size == AppIconButtonSize.md ? AppRadius.brMd : AppRadius.brSm;

    Widget content = Center(
      child: Icon(
        icon,
        size: _iconOf(size),
        color: color ?? AppColors.textSecondary,
      ),
    );

    if (badge) {
      content = Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned.fill(child: content),
          Positioned(
            right: box * 0.2,
            top: box * 0.2,
            child: SizedBox(
              key: const Key('app-icon-button-badge'),
              width: 6,
              height: 6,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: AppColors.live,
                  borderRadius: AppRadius.brPill,
                ),
              ),
            ),
          ),
        ],
      );
    }

    // `Align(widthFactor: 1, heightFactor: 1)` 이 필요하다. 없으면 타이트한
    // 부모(예: 100×100) 가 버튼 면을 그대로 늘려 40×40 정사각이 깨진다.
    // Align 이 타이트 제약을 흡수하고 자식은 제 크기를 유지한 채 중앙에 놓인다.
    return Semantics(
      label: semanticLabel,
      button: true,
      enabled: onTap != null,
      child: Align(
        widthFactor: 1,
        heightFactor: 1,
        child: AppTappable(
        onTap: onTap,
        radius: br,
        minHitSize: 0,
        child: SizedBox(
          width: box,
          height: box,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: filled ? AppColors.surface2 : Colors.transparent,
              borderRadius: br,
            ),
            child: content,
          ),
        ),
      ),
    );
  }
}
```

> `sm`(32)이 44px 권장 터치 영역보다 작다. `minHitSize: 0`으로 둔 이유는 AppBar 액션처럼 밀집 배치에서 44px 확장이 레이아웃을 깨기 때문이다. `sm`은 리스트 로우 안쪽처럼 주변 여백이 있는 곳에만 쓰고, 단독 배치에는 `md`(40)를 쓴다.

- [ ] **Step 4: 테스트 통과 확인**

Run: `flutter test test/core/widgets/app_icon_button_test.dart`
Expected: PASS (4 group, 13 test)

- [ ] **Step 5: 전체 회귀 확인**

Run: `flutter test && flutter analyze`
Expected: 테스트 전부 PASS, analyze 에러 0

- [ ] **Step 6: 커밋**

```bash
git add lib/core/widgets/app_icon_button.dart test/core/widgets/app_icon_button_test.dart
git commit -m "$(cat <<'MSG'
feat(widgets): AppIconButton 신설 — IconButton 61건을 흡수할 단일 소스

아이콘 전용 버튼이 IconButton 61건과 GestureDetector 로 흩어져 있어
크기·색·히트영역이 전부 달랐다.

AppTappable 을 경유하는 정사각 버튼으로 통일한다. md 40 / sm 32,
아이콘은 AppIconSize 토큰, 테두리 없음, 기본 배경 투명.

안읽음 배지를 badge 파라미터로 흡수한다. 피드·DM·알림 4곳에서
Colors.red 9px 원을 직접 그리던 것을 live 토큰 6px 로 통일한다.

semanticLabel 을 필수로 둬서 아이콘만 있는 버튼의 접근성을 보장한다.

Co-Authored-By: Claude Opus 5 <noreply@anthropic.com>
MSG
)"
```

---

## Task 9: AppCard 개편

`borderColor` 37건과 라이트모드 기본 테두리를 제거한다. 틴트 배경을 좌측 3px 선으로 바꿔 "빨강 4겹" 패턴의 해법을 만든다.

**Files:**
- Modify: `lib/core/widgets/app_card.dart` (전체 교체)
- Test: `test/core/widgets/app_card_test.dart` (신규)

**Interfaces:**
- Consumes: Task 6 `AppTappable`, Task 1 `AppColors`, Task 4 `AppRadius`, `AppSpacing`
- Produces:

```dart
enum AppCardVariant { plain, inset, accentEdge, dangerEdge }

class AppCard extends StatelessWidget {
  const AppCard({
    super.key,
    required this.child,
    this.variant = AppCardVariant.plain,
    this.padding = AppSpacing.card,
    this.margin,
    this.radius,
    this.edgeColor,
    this.onTap,
  });
}
```

**폐기:** `AppCardVariant.surface` `tinted` `outlined`(기존 3종은 `@Deprecated` 열거값으로 남김), `borderColor` `borderWidth` `tintColor` `tintAlpha` `boxShadow` 파라미터.

기존 호출부 45건이 `borderColor:`를 37번 쓰므로 **파라미터를 즉시 제거하면 컴파일이 깨진다.** `borderColor`를 `@Deprecated`로 남기되 **무시**한다(테두리를 그리지 않는다).

- [ ] **Step 1: 실패하는 테스트 작성**

`test/core/widgets/app_card_test.dart`:

```dart
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fishing_competition/core/theme/app_colors.dart';
import 'package:fishing_competition/core/theme/app_radius.dart';
import 'package:fishing_competition/core/theme/app_theme.dart';
import 'package:fishing_competition/core/widgets/app_card.dart';
import 'package:fishing_competition/core/widgets/app_tappable.dart';

Widget wrap(Widget child) => MaterialApp(
      theme: AppTheme.darkTheme,
      home: Scaffold(body: Center(child: child)),
    );

BoxDecoration decoOf(WidgetTester tester) {
  final box = tester.widget<DecoratedBox>(
    find.descendant(of: find.byType(AppCard), matching: find.byType(DecoratedBox)).first,
  );
  return box.decoration as BoxDecoration;
}

void main() {
  group('테두리 금지 — spec 3.2. 와이어프레임처럼 보이던 원인', () {
    testWidgets('plain 에 테두리가 없다', (tester) async {
      await tester.pumpWidget(wrap(const AppCard(child: Text('카드'))));
      expect(decoOf(tester).border, isNull);
    });

    testWidgets('4개 variant 모두 테두리가 없다', (tester) async {
      for (final v in AppCardVariant.values) {
        await tester.pumpWidget(wrap(AppCard(variant: v, child: const Text('카드'))));
        expect(decoOf(tester).border, isNull, reason: '$v 에 테두리가 있다');
      }
    });

    testWidgets('폐기된 borderColor 를 줘도 테두리를 그리지 않는다', (tester) async {
      await tester.pumpWidget(wrap(const AppCard(
        // ignore: deprecated_member_use_from_same_package
        borderColor: AppColors.accent,
        child: Text('카드'),
      )));
      expect(decoOf(tester).border, isNull);
    });

    testWidgets('그림자가 없다 — 깊이는 surface 단계로 표현한다', (tester) async {
      await tester.pumpWidget(wrap(const AppCard(child: Text('카드'))));
      expect(decoOf(tester).boxShadow, anyOf(isNull, isEmpty));
    });
  });

  group('variant — 면으로 구분한다', () {
    testWidgets('plain 은 surface1 이다', (tester) async {
      await tester.pumpWidget(wrap(const AppCard(child: Text('카드'))));
      expect(decoOf(tester).color, AppColors.surface1);
    });

    testWidgets('inset 은 surface2 다 — 카드 안의 박스', (tester) async {
      await tester.pumpWidget(wrap(const AppCard(
        variant: AppCardVariant.inset,
        child: Text('카드'),
      )));
      expect(decoOf(tester).color, AppColors.surface2);
    });

    testWidgets('accentEdge 는 surface1 배경에 좌측 accent 선이 있다', (tester) async {
      await tester.pumpWidget(wrap(const AppCard(
        variant: AppCardVariant.accentEdge,
        child: Text('카드'),
      )));

      expect(decoOf(tester).color, AppColors.surface1);

      final edge = find.byKey(const Key('app-card-edge'));
      expect(edge, findsOneWidget);
      expect(tester.getSize(edge).width, 3.0);

      final edgeBox = tester.widget<DecoratedBox>(
        find.descendant(of: edge, matching: find.byType(DecoratedBox)).first,
      );
      expect((edgeBox.decoration as BoxDecoration).color, AppColors.accent);
    });

    testWidgets('dangerEdge 는 좌측 danger 선이다 — 빨강 1겹', (tester) async {
      await tester.pumpWidget(wrap(const AppCard(
        variant: AppCardVariant.dangerEdge,
        child: Text('거부되었습니다'),
      )));

      // 배경은 중성이어야 한다. 틴트 배경 + 테두리 조합이 과장의 원인이었다.
      expect(decoOf(tester).color, AppColors.surface1);

      final edgeBox = tester.widget<DecoratedBox>(
        find.descendant(
          of: find.byKey(const Key('app-card-edge')),
          matching: find.byType(DecoratedBox),
        ).first,
      );
      expect((edgeBox.decoration as BoxDecoration).color, AppColors.danger);
    });

    testWidgets('plain/inset 에는 좌측 선이 없다', (tester) async {
      for (final v in [AppCardVariant.plain, AppCardVariant.inset]) {
        await tester.pumpWidget(wrap(AppCard(variant: v, child: const Text('카드'))));
        expect(find.byKey(const Key('app-card-edge')), findsNothing, reason: '$v');
      }
    });

    testWidgets('edgeColor 로 선 색을 바꿀 수 있다', (tester) async {
      await tester.pumpWidget(wrap(const AppCard(
        variant: AppCardVariant.accentEdge,
        edgeColor: AppColors.warning,
        child: Text('카드'),
      )));

      final edgeBox = tester.widget<DecoratedBox>(
        find.descendant(
          of: find.byKey(const Key('app-card-edge')),
          matching: find.byType(DecoratedBox),
        ).first,
      );
      expect((edgeBox.decoration as BoxDecoration).color, AppColors.warning);
    });
  });

  group('폐기 variant — 이름은 남기고 새 동작을 한다', () {
    testWidgets('surface 는 plain 처럼 surface1 이다', (tester) async {
      await tester.pumpWidget(wrap(const AppCard(
        // ignore: deprecated_member_use_from_same_package
        variant: AppCardVariant.surface,
        child: Text('카드'),
      )));
      expect(decoOf(tester).color, AppColors.surface1);
      expect(decoOf(tester).border, isNull);
    });

    testWidgets('outlined 는 테두리 대신 surface1 면이 된다', (tester) async {
      await tester.pumpWidget(wrap(const AppCard(
        // ignore: deprecated_member_use_from_same_package
        variant: AppCardVariant.outlined,
        child: Text('카드'),
      )));
      expect(decoOf(tester).color, AppColors.surface1);
      expect(decoOf(tester).border, isNull);
    });

    testWidgets('tinted 는 틴트 배경 대신 accentEdge 가 된다', (tester) async {
      await tester.pumpWidget(wrap(const AppCard(
        // ignore: deprecated_member_use_from_same_package
        variant: AppCardVariant.tinted,
        child: Text('카드'),
      )));
      expect(decoOf(tester).color, AppColors.surface1);
      expect(find.byKey(const Key('app-card-edge')), findsOneWidget);
    });
  });

  group('모양 / 탭', () {
    testWidgets('기본 radius 가 lg(18) 이다', (tester) async {
      await tester.pumpWidget(wrap(const AppCard(child: Text('카드'))));
      final br = decoOf(tester).borderRadius as BorderRadius;
      expect(br.topLeft.x, AppRadius.lg);
    });

    testWidgets('기본 패딩이 16 이다', (tester) async {
      await tester.pumpWidget(wrap(const AppCard(child: Text('카드'))));
      final pad = tester.widget<Padding>(
        find.descendant(of: find.byType(AppCard), matching: find.byType(Padding)).first,
      );
      expect(pad.padding, const EdgeInsets.all(16));
    });

    testWidgets('onTap 이 있으면 AppTappable 을 경유한다', (tester) async {
      var taps = 0;
      await tester.pumpWidget(wrap(AppCard(
        onTap: () => taps++,
        child: const Text('카드'),
      )));

      expect(find.byType(AppTappable), findsOneWidget);
      await tester.tap(find.text('카드'));
      await tester.pumpAndSettle();
      expect(taps, 1);
    });

    testWidgets('onTap 이 없으면 AppTappable 을 만들지 않는다', (tester) async {
      await tester.pumpWidget(wrap(const AppCard(child: Text('카드'))));
      expect(find.byType(AppTappable), findsNothing);
    });

    testWidgets('InkWell 을 쓰지 않는다', (tester) async {
      await tester.pumpWidget(wrap(AppCard(onTap: () {}, child: const Text('카드'))));
      expect(find.byType(InkWell), findsNothing);
    });
  });
}
```

- [ ] **Step 2: 테스트가 실패하는지 확인**

Run: `flutter test test/core/widgets/app_card_test.dart`
Expected: FAIL — `AppCardVariant.plain` 없음

- [ ] **Step 3: `app_card.dart` 전체 교체**

```dart
import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_radius.dart';
import '../theme/app_spacing.dart';
import 'app_tappable.dart';

/// 카드 변형.
enum AppCardVariant {
  /// 기본. surface1 면.
  plain,

  /// 카드 안의 박스. surface2 면.
  inset,

  /// 좌측 3px accent 선. 진행 중 리그 등 강조.
  accentEdge,

  /// 좌측 3px danger 선. 거부·경고 배너.
  dangerEdge,

  @Deprecated('AppCardVariant.plain 을 쓸 것. Phase 6에서 제거된다.')
  surface,

  @Deprecated('AppCardVariant.accentEdge 를 쓸 것. 틴트 배경은 폐기했다. Phase 6에서 제거된다.')
  tinted,

  @Deprecated('AppCardVariant.plain 을 쓸 것. 테두리는 폐기했다. Phase 6에서 제거된다.')
  outlined,
}

/// 디자인 시스템 표준 카드.
///
/// **테두리를 그리지 않는다** (spec 3.2). 구역은 surface 밝기 차이로
/// 나누고, 강조는 좌측 3px 선으로 한다. 틴트 배경 + 테두리 조합은
/// 폐기했다 — 그 조합이 "빨강 4겹" 과장의 원인이었다.
class AppCard extends StatelessWidget {
  const AppCard({
    super.key,
    required this.child,
    this.variant = AppCardVariant.plain,
    this.padding = AppSpacing.card,
    this.margin,
    this.radius,
    this.edgeColor,
    this.onTap,
    @Deprecated('테두리는 폐기했다. 값을 줘도 무시된다. Phase 6에서 제거된다.')
    this.borderColor,
  });

  final Widget child;
  final AppCardVariant variant;
  final EdgeInsetsGeometry padding;

  /// 카드 바깥 여백. 탭 영역 밖에 적용된다.
  final EdgeInsetsGeometry? margin;

  final double? radius;

  /// `accentEdge` / `dangerEdge`의 선 색 오버라이드.
  final Color? edgeColor;

  final VoidCallback? onTap;

  /// 무시된다. 호출부 37건의 컴파일을 유지하기 위해 남겨둔 파라미터.
  @Deprecated('테두리는 폐기했다. 값을 줘도 무시된다. Phase 6에서 제거된다.')
  final Color? borderColor;

  Color get _bg => switch (variant) {
        AppCardVariant.inset => AppColors.surface2,
        _ => AppColors.surface1,
      };

  /// 좌측 선 색. 선이 없는 variant면 null.
  Color? get _edge {
    switch (variant) {
      case AppCardVariant.accentEdge:
        return edgeColor ?? AppColors.accent;
      // ignore: deprecated_member_use_from_same_package
      case AppCardVariant.tinted:
        // 구 `tinted` 호출부는 강조색을 `tintColor` 로 넘겼다(실측: gold 4곳,
        // accent 2곳, warning 1곳). 이를 그대로 선 색으로 받는다 — 무시하면
        // 1위 강조 카드 4곳이 금색에서 초록으로 바뀐다. `tintAlpha` 는 배경
        // 불투명도용이었으므로 단색 선과 무관하고 계속 무시한다.
        // ignore: deprecated_member_use_from_same_package
        return edgeColor ?? tintColor ?? AppColors.accent;
      case AppCardVariant.dangerEdge:
        return edgeColor ?? AppColors.danger;
      // `default:` 를 쓰지 않는다 — 전체 열거를 나열하면 variant 를 추가할 때
      // 컴파일러가 누락을 잡아준다.
      case AppCardVariant.plain:
      case AppCardVariant.inset:
      // ignore: deprecated_member_use_from_same_package
      case AppCardVariant.surface:
      // ignore: deprecated_member_use_from_same_package
      case AppCardVariant.outlined:
        return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final br = BorderRadius.circular(radius ?? AppRadius.lg);
    final edge = _edge;

    Widget body = Padding(padding: padding, child: child);

    if (edge != null) {
      // `Row` + `Expanded` 를 쓰면 안 된다 — 느슨한 폭에서도 가용 폭을 전부
      // 차지해, `Center` 안의 카드가 내용에 맞춰 줄어들지 못한다.
      // `Stack(fit: passthrough)` 는 타이트 제약을 그대로 넘기고(스트레치
      // 컬럼) 느슨하면 본문 크기를 따른다. 선은 본문이 정한 높이에 맞춰
      // 좌측에 붙는다.
      body = Stack(
        fit: StackFit.passthrough,
        children: [
          Padding(
            padding: const EdgeInsets.only(left: _edgeWidth),
            child: body,
          ),
          Positioned(
            left: 0,
            top: 0,
            bottom: 0,
            width: _edgeWidth,
            child: SizedBox(
              key: const Key('app-card-edge'),
              child: DecoratedBox(decoration: BoxDecoration(color: edge)),
            ),
          ),
        ],
      );
    }

    Widget result = ClipRRect(
      borderRadius: br,
      child: DecoratedBox(
        decoration: BoxDecoration(color: _bg, borderRadius: br),
        child: body,
      ),
    );

    if (onTap != null) {
      result = AppTappable(
        onTap: onTap,
        radius: br,
        minHitSize: 0,
        child: result,
      );
    }

    if (margin != null) {
      result = Padding(padding: margin!, child: result);
    }

    return result;
  }
}
```

> 테스트의 `find.byType(DecoratedBox).first`가 카드 배경을 집어야 한다. `ClipRRect` 안의 `DecoratedBox`가 먼저 오고, 좌측 선의 `DecoratedBox`는 그 자식이므로 순서가 맞다.

- [ ] **Step 4: 테스트 통과 확인**

Run: `flutter test test/core/widgets/app_card_test.dart`
Expected: PASS (4 group, 17 test)

`find.byType(Padding).first`가 `padding` 대신 `margin`을 집으면 `margin` 적용 순서를 확인한다 — `margin`은 가장 바깥이므로 `.first`가 `padding`을 집는다.

- [ ] **Step 5: 기존 호출부 컴파일 확인**

Run: `flutter analyze 2>&1 | grep -E "error" | head -30`
Expected: 에러 0

`borderWidth:` / `tintColor:` / `tintAlpha:` / `boxShadow:`를 쓰는 호출부가 있으면 **해당 인자만 삭제**한다.

- [ ] **Step 6: 전체 회귀 확인**

Run: `flutter test && flutter analyze`
Expected: 테스트 전부 PASS, analyze 에러 0

- [ ] **Step 7: 커밋**

```bash
git add lib/core/widgets/app_card.dart test/core/widgets/app_card_test.dart lib/features
git commit -m "$(cat <<'MSG'
feat(widgets): AppCard 개편 — 테두리 제거, 틴트를 좌측 선으로

borderColor 를 37곳에서 주고 라이트모드는 기본 테두리를 그려, 모든
박스가 1px 회색 선에 둘러싸여 와이어프레임처럼 보였다.

테두리를 전부 없애고 surface1/surface2 면으로 구역을 나눈다. 강조는
좌측 3px 선(accentEdge/dangerEdge)으로 바꾼다. 틴트 배경 + 테두리
조합이 "빨강 4겹" 과장의 원인이었으므로 폐기한다.

기본 radius 16→18, 패딩 14→16. 그림자 파라미터 제거 — 깊이는 surface
단계로 표현한다. onTap 은 AppTappable 을 경유해 리플이 사라진다.

호출부 45건의 컴파일을 유지하려고 구 variant 3종과 borderColor 를
남겼으나, borderColor 는 값을 줘도 무시된다(테스트로 고정).

Co-Authored-By: Claude Opus 5 <noreply@anthropic.com>
MSG
)"
```

---

## Task 10: AppListRow + AppListGroup

관리형 화면 재구성(Phase 5)의 기본 단위. `ListTile` 7건과 관리 화면의 버튼·카드를 흡수한다.

**Review Focus 4의 테스트가 이 Task에 있다.**

**Files:**
- Create: `lib/core/widgets/app_list_row.dart`
- Test: `test/core/widgets/app_list_row_test.dart` (신규)

**Interfaces:**
- Consumes: Task 6 `AppTappable`, Task 1 `AppColors`, Task 3 `AppTextStyles`, Task 4 `AppRadius` `AppIconSize`, `AppSpacing`
- Produces:

```dart
class AppListRow extends StatelessWidget {
  const AppListRow({
    super.key,
    required this.label,
    this.subtitle,
    this.value,
    this.trailing,
    this.onTap,
    this.danger = false,
    this.showChevron = true,
  });

  final String label;
  final String? subtitle;
  final String? value;
  final Widget? trailing;
  final VoidCallback? onTap;
  final bool danger;
  final bool showChevron;
}

class AppListGroup extends StatelessWidget {
  const AppListGroup({super.key, required this.children, this.margin});

  final List<Widget> children;
  final EdgeInsetsGeometry? margin;
}
```

**우측 요소 우선순위 (Review Focus 4):** `trailing` > `value` > chevron. `trailing`을 주면 `value`는 무시된다.

**chevron 표시 규칙:** `onTap != null && showChevron && trailing == null && value == null`일 때만 그린다.

- [ ] **Step 1: 실패하는 테스트 작성**

`test/core/widgets/app_list_row_test.dart`:

```dart
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fishing_competition/core/theme/app_colors.dart';
import 'package:fishing_competition/core/theme/app_radius.dart';
import 'package:fishing_competition/core/theme/app_text_styles.dart';
import 'package:fishing_competition/core/theme/app_theme.dart';
import 'package:fishing_competition/core/widgets/app_list_row.dart';
import 'package:fishing_competition/core/widgets/app_tappable.dart';

Widget wrap(Widget child, {double width = 360}) => MaterialApp(
      theme: AppTheme.darkTheme,
      home: Scaffold(
        body: Center(child: SizedBox(width: width, child: child)),
      ),
    );

void main() {
  group('AppListRow — 렌더', () {
    testWidgets('label 이 h3 로 나온다', (tester) async {
      await tester.pumpWidget(wrap(const AppListRow(label: '팀 관리')));

      final t = tester.widget<Text>(find.text('팀 관리'));
      expect(t.style?.fontSize, AppTextStyles.h3.fontSize);
      expect(t.style?.fontWeight, AppTextStyles.h3.fontWeight);
      expect(t.style?.color, AppColors.textPrimary);
    });

    testWidgets('subtitle 이 bodySm + textSecondary 로 나온다', (tester) async {
      await tester.pumpWidget(wrap(const AppListRow(
        label: '팀 관리',
        subtitle: '4개 팀 · 12명',
      )));

      final t = tester.widget<Text>(find.text('4개 팀 · 12명'));
      expect(t.style?.fontSize, AppTextStyles.bodySm.fontSize);
      expect(t.style?.color, AppColors.textSecondary);
    });

    testWidgets('subtitle 이 없으면 렌더하지 않는다', (tester) async {
      await tester.pumpWidget(wrap(const AppListRow(label: '팀 관리')));
      expect(find.byType(Text), findsOneWidget);
    });

    testWidgets('value 가 우측에 나온다', (tester) async {
      await tester.pumpWidget(wrap(const AppListRow(
        label: '참가자',
        value: '12명',
      )));

      expect(find.text('12명'), findsOneWidget);
      expect(tester.getCenter(find.text('12명')).dx,
          greaterThan(tester.getCenter(find.text('참가자')).dx));
    });

    testWidgets('패딩이 AppSpacing.listRow 다', (tester) async {
      await tester.pumpWidget(wrap(const AppListRow(label: '팀 관리')));

      final pad = tester.widget<Padding>(
        find.descendant(of: find.byType(AppListRow), matching: find.byType(Padding)).first,
      );
      expect(pad.padding,
          const EdgeInsets.symmetric(horizontal: 16, vertical: 13));
    });
  });

  group('우측 요소 우선순위 — trailing > value > chevron', () {
    testWidgets('onTap 만 있으면 chevron 이 나온다', (tester) async {
      await tester.pumpWidget(wrap(AppListRow(label: '팀 관리', onTap: () {})));
      expect(find.byKey(const Key('app-list-row-chevron')), findsOneWidget);
    });

    testWidgets('onTap 이 없으면 chevron 이 없다 — 누를 수 없는 행', (tester) async {
      await tester.pumpWidget(wrap(const AppListRow(label: '팀 관리')));
      expect(find.byKey(const Key('app-list-row-chevron')), findsNothing);
    });

    testWidgets('showChevron false 면 chevron 이 없다', (tester) async {
      await tester.pumpWidget(wrap(AppListRow(
        label: '팀 관리',
        showChevron: false,
        onTap: () {},
      )));
      expect(find.byKey(const Key('app-list-row-chevron')), findsNothing);
    });

    testWidgets('value 가 있으면 chevron 을 대신한다', (tester) async {
      await tester.pumpWidget(wrap(AppListRow(
        label: '참가자',
        value: '12명',
        onTap: () {},
      )));

      expect(find.text('12명'), findsOneWidget);
      expect(find.byKey(const Key('app-list-row-chevron')), findsNothing);
    });

    // Review Focus 4
    testWidgets('trailing 과 value 를 동시에 주면 trailing 이 이기고 value 는 무시된다',
        (tester) async {
      await tester.pumpWidget(wrap(AppListRow(
        label: '알림',
        value: '켜짐',
        trailing: const Icon(Icons.check, key: Key('my-trailing')),
        onTap: () {},
      )));

      expect(tester.takeException(), isNull);
      expect(find.byKey(const Key('my-trailing')), findsOneWidget);
      expect(find.text('켜짐'), findsNothing);
      expect(find.byKey(const Key('app-list-row-chevron')), findsNothing);
    });

    testWidgets('trailing 만 주면 그것만 나온다', (tester) async {
      await tester.pumpWidget(wrap(AppListRow(
        label: '알림',
        trailing: const Icon(Icons.check, key: Key('my-trailing')),
        onTap: () {},
      )));

      expect(find.byKey(const Key('my-trailing')), findsOneWidget);
      expect(find.byKey(const Key('app-list-row-chevron')), findsNothing);
    });
  });

  group('danger — 빨강 1겹', () {
    testWidgets('danger 면 label 만 빨강이다', (tester) async {
      await tester.pumpWidget(wrap(AppListRow(
        label: '리그 삭제',
        subtitle: '연결된 게시물이 모두 삭제됩니다',
        danger: true,
        onTap: () {},
      )));

      expect(tester.widget<Text>(find.text('리그 삭제')).style?.color,
          AppColors.danger);
      // subtitle 은 중성색이어야 한다 — 빨강 2겹 금지
      expect(
          tester.widget<Text>(find.text('연결된 게시물이 모두 삭제됩니다')).style?.color,
          AppColors.textSecondary);
    });

    testWidgets('danger 면 배경이 중성이다 — 틴트 금지', (tester) async {
      await tester.pumpWidget(wrap(AppListRow(
        label: '리그 삭제',
        danger: true,
        onTap: () {},
      )));

      final boxes = find.descendant(
        of: find.byType(AppListRow),
        matching: find.byType(DecoratedBox),
      );
      for (var i = 0; i < tester.widgetList(boxes).length; i++) {
        final d = tester.widget<DecoratedBox>(boxes.at(i)).decoration as BoxDecoration;
        expect(d.color, isNot(AppColors.danger));
      }
    });

    testWidgets('danger 면 chevron 을 그리지 않는다 — 이동이 아니라 실행이다',
        (tester) async {
      await tester.pumpWidget(wrap(AppListRow(
        label: '리그 삭제',
        danger: true,
        onTap: () {},
      )));
      expect(find.byKey(const Key('app-list-row-chevron')), findsNothing);
    });
  });

  group('탭', () {
    testWidgets('onTap 이 있으면 AppTappable 을 경유한다', (tester) async {
      var taps = 0;
      await tester.pumpWidget(wrap(AppListRow(
        label: '팀 관리',
        onTap: () => taps++,
      )));

      expect(find.byType(AppTappable), findsOneWidget);
      await tester.tap(find.byType(AppListRow));
      await tester.pumpAndSettle();
      expect(taps, 1);
    });

    testWidgets('전체폭이 탭 영역이다 — 라벨 밖을 눌러도 동작한다', (tester) async {
      var taps = 0;
      await tester.pumpWidget(wrap(AppListRow(
        label: '팀',
        onTap: () => taps++,
      )));

      // 행의 가운데 — 짧은 라벨 밖
      await tester.tapAt(tester.getCenter(find.byType(AppListRow)));
      await tester.pumpAndSettle();
      expect(taps, 1);
    });

    testWidgets('onTap 이 없으면 AppTappable 을 만들지 않는다', (tester) async {
      await tester.pumpWidget(wrap(const AppListRow(label: '팀 관리')));
      expect(find.byType(AppTappable), findsNothing);
    });

    testWidgets('ListTile 을 쓰지 않는다', (tester) async {
      await tester.pumpWidget(wrap(AppListRow(label: '팀', onTap: () {})));
      expect(find.byType(ListTile), findsNothing);
    });
  });

  group('AppListGroup — 로우를 묶는 컨테이너', () {
    testWidgets('surface1 배경, md(14) radius, 테두리 없음', (tester) async {
      await tester.pumpWidget(wrap(const AppListGroup(children: [
        AppListRow(label: 'A'),
        AppListRow(label: 'B'),
      ])));

      final box = tester.widget<DecoratedBox>(
        find.descendant(of: find.byType(AppListGroup), matching: find.byType(DecoratedBox)).first,
      );
      final d = box.decoration as BoxDecoration;
      expect(d.color, AppColors.surface1);
      expect((d.borderRadius as BorderRadius).topLeft.x, AppRadius.md);
      expect(d.border, isNull);
    });

    testWidgets('로우 사이에만 hairline 이 들어간다 — n개면 n-1개', (tester) async {
      await tester.pumpWidget(wrap(const AppListGroup(children: [
        AppListRow(label: 'A'),
        AppListRow(label: 'B'),
        AppListRow(label: 'C'),
      ])));

      expect(find.byKey(const Key('app-list-group-hairline')), findsNWidgets(2));
    });

    testWidgets('로우가 1개면 hairline 이 없다', (tester) async {
      await tester.pumpWidget(wrap(const AppListGroup(children: [
        AppListRow(label: 'A'),
      ])));
      expect(find.byKey(const Key('app-list-group-hairline')), findsNothing);
    });

    testWidgets('hairline 이 surface3 1px 이다', (tester) async {
      await tester.pumpWidget(wrap(const AppListGroup(children: [
        AppListRow(label: 'A'),
        AppListRow(label: 'B'),
      ])));

      final line = find.byKey(const Key('app-list-group-hairline')).first;
      expect(tester.getSize(line).height, 1.0);

      final box = tester.widget<DecoratedBox>(
        find.descendant(of: line, matching: find.byType(DecoratedBox)).first,
      );
      expect((box.decoration as BoxDecoration).color, AppColors.surface3);
    });

    testWidgets('Divider 위젯을 쓰지 않는다 — spec 3.2', (tester) async {
      await tester.pumpWidget(wrap(const AppListGroup(children: [
        AppListRow(label: 'A'),
        AppListRow(label: 'B'),
      ])));
      expect(find.byType(Divider), findsNothing);
    });

    testWidgets('children 이 비면 빈 컨테이너다', (tester) async {
      await tester.pumpWidget(wrap(const AppListGroup(children: [])));
      expect(tester.takeException(), isNull);
      expect(find.byKey(const Key('app-list-group-hairline')), findsNothing);
    });
  });
}
```

- [ ] **Step 2: 테스트가 실패하는지 확인**

Run: `flutter test test/core/widgets/app_list_row_test.dart`
Expected: FAIL — `app_list_row.dart`가 없어 컴파일 에러

- [ ] **Step 3: `app_list_row.dart` 작성**

```dart
import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../theme/app_colors.dart';
import '../theme/app_icon_size.dart';
import '../theme/app_radius.dart';
import '../theme/app_spacing.dart';
import '../theme/app_text_styles.dart';
import 'app_tappable.dart';

/// 리스트 행. 관리·설정 성격 화면의 기본 단위.
///
/// Material `ListTile`을 대체한다. 좌측에 라벨(+서브텍스트), 우측에
/// 값 또는 화살표를 둔다.
///
/// 우측 요소 우선순위: [trailing] > [value] > chevron.
/// [trailing]을 주면 [value]는 무시된다.
class AppListRow extends StatelessWidget {
  const AppListRow({
    super.key,
    required this.label,
    this.subtitle,
    this.value,
    this.trailing,
    this.onTap,
    this.danger = false,
    this.showChevron = true,
  });

  final String label;

  /// 현재 상태 또는 액션의 결과를 한 줄로 설명한다.
  final String? subtitle;

  /// 우측 값. [trailing]이 있으면 무시된다.
  final String? value;

  /// 우측 커스텀 위젯. [value]와 chevron을 모두 대체한다.
  final Widget? trailing;

  final VoidCallback? onTap;

  /// 파괴적 액션. **라벨만** 빨강이 된다 (빨강 1겹).
  /// 배경을 틴트하지 않고 chevron도 그리지 않는다 — 이동이 아니라 실행이다.
  final bool danger;

  final bool showChevron;

  @override
  Widget build(BuildContext context) {
    final labelColor = danger ? AppColors.danger : AppColors.textPrimary;

    // 우측 요소 결정. 우선순위: trailing > value > chevron.
    Widget? right;
    if (trailing != null) {
      right = trailing;
    } else if (value != null) {
      right = Text(
        value!,
        style: AppTextStyles.body.copyWith(color: AppColors.textSecondary),
      );
    } else if (onTap != null && showChevron && !danger) {
      right = Icon(
        LucideIcons.chevronRight,
        key: const Key('app-list-row-chevron'),
        size: AppIconSize.sm,
        color: AppColors.textTertiary,
      );
    }

    Widget body = Padding(
      padding: AppSpacing.listRow,
      // `Expanded` 를 쓰면 안 된다 — 느슨한 폭에서도 가용 폭을 전부 차지해
      // 행이 내용에 맞춰 줄어들지 못한다. `mainAxisSize.min` + `spaceBetween`
      // + `Flexible` 조합은 타이트 제약에서 전체 폭을 채우고(그때 spaceBetween
      // 이 값을 오른쪽으로 민다) 느슨하면 내용 크기를 따른다.
      child: Row(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Flexible(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  label,
                  style: AppTextStyles.h3.copyWith(color: labelColor),
                ),
                if (subtitle != null) ...[
                  const SizedBox(height: AppSpacing.xxs),
                  Text(
                    subtitle!,
                    style: AppTextStyles.bodySm
                        .copyWith(color: AppColors.textSecondary),
                  ),
                ],
              ],
            ),
          ),
          if (right != null) ...[
            const SizedBox(width: AppSpacing.lg),
            right,
          ],
        ],
      ),
    );

    if (onTap != null) {
      body = AppTappable(
        onTap: onTap,
        minHitSize: 0,
        child: body,
      );
    }

    return body;
  }
}

/// [AppListRow]들을 묶는 컨테이너.
///
/// surface1 면 + md(14) radius. **외곽 테두리는 없다.** 로우 사이에만
/// surface3 1px hairline을 넣는다. `Divider` 위젯을 쓰지 않는다.
class AppListGroup extends StatelessWidget {
  const AppListGroup({super.key, required this.children, this.margin});

  final List<Widget> children;
  final EdgeInsetsGeometry? margin;

  @override
  Widget build(BuildContext context) {
    final rows = <Widget>[];
    for (var i = 0; i < children.length; i++) {
      if (i > 0) {
        // 같은 부모의 형제에 같은 Key 를 줄 수 없다 — 3행 이상이면
        // "Duplicate keys found" 로 **런타임 예외**가 난다. Key 는 한 겹
        // 안쪽에 둔다.
        rows.add(const SizedBox(
          height: 1,
          child: SizedBox(
            key: Key('app-list-group-hairline'),
            child: DecoratedBox(
              decoration: BoxDecoration(color: AppColors.surface3),
            ),
          ),
        ));
      }
      rows.add(children[i]);
    }

    Widget result = ClipRRect(
      borderRadius: AppRadius.brMd,
      child: DecoratedBox(
        decoration: const BoxDecoration(
          color: AppColors.surface1,
          borderRadius: AppRadius.brMd,
        ),
        // `IntrinsicWidth` 가 필요하다. stretch 만 쓰면 느슨한 폭에서
        // hairline 이 화면 전체로 펼쳐진다. IntrinsicWidth 가 먼저 "가장 넓은
        // 행" 폭을 정하고 stretch 가 행과 hairline 을 그 폭에 맞춘다. 타이트
        // 제약에서는 그 폭이 그대로 쓰인다.
        // 비용: 레이아웃 패스가 한 번 더 돈다. 설정 그룹(행 10개 안팎)에는
        // 무해하나 긴 리스트를 감싸지 말 것.
        child: IntrinsicWidth(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: rows,
          ),
        ),
      ),
    );

    if (margin != null) {
      result = Padding(padding: margin!, child: result);
    }

    return result;
  }
}
```

- [ ] **Step 4: 테스트 통과 확인**

Run: `flutter test test/core/widgets/app_list_row_test.dart`
Expected: PASS (5 group, 22 test)

- [ ] **Step 5: 전체 회귀 확인**

Run: `flutter test && flutter analyze`
Expected: 테스트 전부 PASS, analyze 에러 0

- [ ] **Step 6: 커밋**

```bash
git add lib/core/widgets/app_list_row.dart test/core/widgets/app_list_row_test.dart
git commit -m "$(cat <<'MSG'
feat(widgets): AppListRow + AppListGroup 신설

관리 화면(league_manage 1,311줄 / league_create 1,780줄)이 카드 안에
칩, 칩 옆에 버튼, 사이사이 구분선 구조라 설정 화면인데 피드처럼
생겼다. Phase 5 에서 이를 리스트로 재구성할 기본 단위를 만든다.

AppListRow 는 좌측 라벨(+결과 설명), 우측 값 또는 화살표 구조다.
우측 요소 우선순위를 trailing > value > chevron 으로 정하고 테스트로
고정한다 — 둘을 동시에 줘도 겹치지 않는다.

danger 는 라벨만 빨강으로 만든다. 배경을 틴트하지 않고 서브텍스트도
중성색으로 둬서 빨강 1겹을 지킨다. chevron 도 그리지 않는다 — 이동이
아니라 실행이기 때문이다.

AppListGroup 은 외곽 테두리 없이 surface1 면으로 묶고, 로우 사이에만
surface3 1px hairline 을 넣는다. Divider 위젯을 쓰지 않는다.

Co-Authored-By: Claude Opus 5 <noreply@anthropic.com>
MSG
)"
```

---

## Task 11: StatusDot + StatBlock

`InfoChip`/`InfoChipFilled`의 색 틴트 칩을 `StatusDot`으로, 균등분할 스탯 블록을 `StatBlock`으로 대체한다.

**Review Focus 5의 테스트가 이 Task에 있다.**

**Files:**
- Create: `lib/core/widgets/status_dot.dart`
- Create: `lib/core/widgets/stat_block.dart`
- Test: `test/core/widgets/stat_widgets_test.dart` (신규)

**Interfaces:**
- Consumes: Task 1 `AppColors`, Task 3 `AppTextStyles`, Task 4 `AppRadius`, `AppSpacing`
- Produces:

```dart
enum StatusKind { neutral, success, warning, danger }

class StatusDot extends StatelessWidget {
  const StatusDot({
    super.key,
    required this.label,
    this.status = StatusKind.neutral,
    this.dotSize = 6.0,
  });

  final String label;
  final StatusKind status;
  final double dotSize;

  static Color colorOf(StatusKind status);
}

enum StatEmphasis { primary, secondary, tertiary }

class StatBlock extends StatelessWidget {
  const StatBlock({
    super.key,
    required this.value,
    required this.label,
    this.unit,
    this.emphasis = StatEmphasis.secondary,
    this.valueColor,
    this.crossAxisAlignment = CrossAxisAlignment.start,
  });

  final String value;
  final String label;
  final String? unit;
  final StatEmphasis emphasis;
  final Color? valueColor;
  final CrossAxisAlignment crossAxisAlignment;

  static TextStyle valueStyleOf(StatEmphasis emphasis);
}
```

`StatBlock`은 **단일 스탯만 렌더한다.** 균등분할을 구조적으로 불가능하게 하려고 여러 스탯을 받는 API를 제공하지 않는다 — 호출부가 `Row`로 배치하되 `Expanded`를 쓰지 않고 간격으로 분리한다.

- [ ] **Step 1: 실패하는 테스트 작성**

`test/core/widgets/stat_widgets_test.dart`:

```dart
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fishing_competition/core/theme/app_colors.dart';
import 'package:fishing_competition/core/theme/app_text_styles.dart';
import 'package:fishing_competition/core/theme/app_theme.dart';
import 'package:fishing_competition/core/widgets/stat_block.dart';
import 'package:fishing_competition/core/widgets/status_dot.dart';

Widget wrap(Widget child, {double? width}) => MaterialApp(
      theme: AppTheme.darkTheme,
      home: Scaffold(
        body: Center(
          child: width == null ? child : SizedBox(width: width, child: child),
        ),
      ),
    );

void main() {
  group('StatusDot — 색 틴트 칩을 대체한다 (빨강 1겹)', () {
    testWidgets('6px 점 + 텍스트 구조다', (tester) async {
      await tester.pumpWidget(wrap(const StatusDot(label: '거부')));

      final dot = find.byKey(const Key('status-dot'));
      expect(dot, findsOneWidget);
      expect(tester.getSize(dot), const Size(6, 6));
      expect(find.text('거부'), findsOneWidget);
    });

    testWidgets('점만 색을 갖고 텍스트는 중성색이다 — 과장 방지', (tester) async {
      await tester.pumpWidget(wrap(const StatusDot(
        label: '거부',
        status: StatusKind.danger,
      )));

      final box = tester.widget<DecoratedBox>(
        find.descendant(
          of: find.byKey(const Key('status-dot')),
          matching: find.byType(DecoratedBox),
        ).first,
      );
      expect((box.decoration as BoxDecoration).color, AppColors.danger);

      // 텍스트는 절대 빨강이 아니다
      final t = tester.widget<Text>(find.text('거부'));
      expect(t.style?.color, AppColors.textSecondary);
      expect(t.style?.color, isNot(AppColors.danger));
    });

    testWidgets('배경 틴트와 테두리가 없다 — 칩이 아니다', (tester) async {
      await tester.pumpWidget(wrap(const StatusDot(
        label: '거부',
        status: StatusKind.danger,
      )));

      final boxes = find.descendant(
        of: find.byType(StatusDot),
        matching: find.byType(DecoratedBox),
      );
      // 점 하나만 DecoratedBox 다. 칩 배경이 추가로 있으면 2개가 된다.
      expect(tester.widgetList(boxes).length, 1);
    });

    testWidgets('4가지 status 가 각각 다른 색이다', (tester) async {
      expect(StatusDot.colorOf(StatusKind.danger), AppColors.danger);
      expect(StatusDot.colorOf(StatusKind.warning), AppColors.warning);
      expect(StatusDot.colorOf(StatusKind.success), AppColors.success);
      expect(StatusDot.colorOf(StatusKind.neutral), AppColors.textSecondary);

      final colors = StatusKind.values.map(StatusDot.colorOf).toSet();
      expect(colors.length, 4);
    });

    testWidgets('모든 status 에서 텍스트 색이 같다 — 색은 점만 전달한다', (tester) async {
      for (final s in StatusKind.values) {
        await tester.pumpWidget(wrap(StatusDot(label: '상태', status: s)));
        expect(tester.widget<Text>(find.text('상태')).style?.color,
            AppColors.textSecondary,
            reason: '$s 에서 텍스트 색이 달라졌다');
      }
    });

    testWidgets('텍스트가 bodySm w600 이다', (tester) async {
      await tester.pumpWidget(wrap(const StatusDot(label: '거부')));

      final t = tester.widget<Text>(find.text('거부'));
      expect(t.style?.fontSize, AppTextStyles.bodySm.fontSize);
      expect(t.style?.fontWeight, FontWeight.w600);
    });
  });

  group('StatBlock — 균등분할 스탯을 대체한다', () {
    testWidgets('값 / 단위 / 라벨이 렌더된다', (tester) async {
      await tester.pumpWidget(wrap(const StatBlock(
        value: '47',
        unit: '마리',
        label: '총 마리수',
      )));

      expect(find.text('47'), findsOneWidget);
      expect(find.text('마리'), findsOneWidget);
      expect(find.text('총 마리수'), findsOneWidget);
    });

    testWidgets('unit 이 없으면 렌더하지 않는다', (tester) async {
      await tester.pumpWidget(wrap(const StatBlock(value: '47', label: '마리수')));
      expect(find.byType(Text), findsNWidgets(2));
    });

    test('emphasis 별 값 스타일이 토큰을 따른다', () {
      expect(StatBlock.valueStyleOf(StatEmphasis.primary).fontSize,
          AppTextStyles.display.fontSize);
      expect(StatBlock.valueStyleOf(StatEmphasis.secondary).fontSize,
          AppTextStyles.h2.fontSize);
      expect(StatBlock.valueStyleOf(StatEmphasis.tertiary).fontSize,
          AppTextStyles.body.fontSize);
    });

    testWidgets('primary 는 40px 이다 — 숫자가 주인공이 된다', (tester) async {
      await tester.pumpWidget(wrap(const StatBlock(
        value: '47',
        label: '마리수',
        emphasis: StatEmphasis.primary,
      )));

      expect(tester.widget<Text>(find.text('47')).style?.fontSize, 40.0);
    });

    testWidgets('값과 라벨의 크기 차이가 최소 3px 이다 — 16/10 처럼 붙으면 위계가 없다',
        (tester) async {
      for (final e in StatEmphasis.values) {
        await tester.pumpWidget(wrap(StatBlock(
          value: '47',
          label: '마리수',
          emphasis: e,
        )));

        final v = tester.widget<Text>(find.text('47')).style!.fontSize!;
        final l = tester.widget<Text>(find.text('마리수')).style!.fontSize!;
        expect(v - l, greaterThanOrEqualTo(3.0), reason: '$e 에서 $v vs $l');
      }
    });

    testWidgets('라벨이 값보다 아래에 온다', (tester) async {
      await tester.pumpWidget(wrap(const StatBlock(value: '47', label: '마리수')));
      expect(tester.getCenter(find.text('마리수')).dy,
          greaterThan(tester.getCenter(find.text('47')).dy));
    });

    testWidgets('값 색이 기본 textPrimary 다 — accent 를 남용하지 않는다',
        (tester) async {
      await tester.pumpWidget(wrap(const StatBlock(value: '47', label: '마리수')));
      expect(tester.widget<Text>(find.text('47')).style?.color,
          AppColors.textPrimary);
    });

    testWidgets('valueColor 로 강조할 수 있다 — 에디토리얼 화면의 핵심 숫자',
        (tester) async {
      await tester.pumpWidget(wrap(const StatBlock(
        value: '4',
        label: '내 순위',
        emphasis: StatEmphasis.primary,
        valueColor: AppColors.accent,
      )));
      expect(tester.widget<Text>(find.text('4')).style?.color, AppColors.accent);
    });

    testWidgets('세로 구분선을 그리지 않는다 — AI 대시보드 패턴 제거', (tester) async {
      await tester.pumpWidget(wrap(const StatBlock(value: '47', label: '마리수')));
      expect(find.byType(VerticalDivider), findsNothing);
      expect(find.byType(Divider), findsNothing);
    });

    testWidgets('Expanded 를 만들지 않는다 — 균등분할이 구조적으로 불가능하다',
        (tester) async {
      await tester.pumpWidget(wrap(const StatBlock(value: '47', label: '마리수')));
      expect(find.descendant(
        of: find.byType(StatBlock),
        matching: find.byType(Expanded),
      ), findsNothing);
    });

    // Review Focus 5
    testWidgets('375pt 좁은 화면에서 긴 값 + 단위가 오버플로우하지 않는다',
        (tester) async {
      tester.view.physicalSize = const Size(375, 812);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(wrap(
        const StatBlock(
          value: '1,240,000',
          unit: 'pt',
          label: '누적 점수',
          emphasis: StatEmphasis.primary,
        ),
        maxWidth: 120,
      ));

      expect(tester.takeException(), isNull);
    });

    testWidgets('값은 축소되어 살아남고 라벨만 ellipsis 된다', (tester) async {
      await tester.pumpWidget(wrap(
        const StatBlock(
          value: '1,240,000',
          unit: 'pt',
          label: '누적 점수',
          emphasis: StatEmphasis.primary,
        ),
        maxWidth: 120,
      ));

      // 값은 FittedBox 로 축소한다 — 자르지 않는다. 숫자는 정보다.
      expect(find.descendant(
        of: find.byType(StatBlock),
        matching: find.byType(FittedBox),
      ), findsOneWidget);

      final label = tester.widget<Text>(find.text('누적 점수'));
      expect(label.maxLines, 1);
      expect(label.overflow, TextOverflow.ellipsis);
    });
  });
}
```

- [ ] **Step 2: 테스트가 실패하는지 확인**

Run: `flutter test test/core/widgets/stat_widgets_test.dart`
Expected: FAIL — `status_dot.dart` / `stat_block.dart`가 없어 컴파일 에러

- [ ] **Step 3: `status_dot.dart` 작성**

```dart
import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_radius.dart';
import '../theme/app_spacing.dart';
import '../theme/app_text_styles.dart';

/// 상태 종류.
enum StatusKind { neutral, success, warning, danger }

/// 상태 표시. **점만 색을 갖고 텍스트는 중성색이다.**
///
/// 기존 `InfoChip` / `InfoChipFilled`의 "틴트 배경 + 같은 색 테두리 +
/// 같은 색 아이콘 + 같은 색 텍스트" 조합을 대체한다. 그 조합은 상태
/// 3개가 색만 다른 신호등처럼 보이게 만들었다 (spec 2.5).
class StatusDot extends StatelessWidget {
  const StatusDot({
    super.key,
    required this.label,
    this.status = StatusKind.neutral,
    this.dotSize = 6.0,
  });

  final String label;
  final StatusKind status;
  final double dotSize;

  static Color colorOf(StatusKind status) => switch (status) {
        StatusKind.danger => AppColors.danger,
        StatusKind.warning => AppColors.warning,
        StatusKind.success => AppColors.success,
        StatusKind.neutral => AppColors.textSecondary,
      };

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          key: const Key('status-dot'),
          width: dotSize,
          height: dotSize,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: colorOf(status),
              borderRadius: AppRadius.brPill,
            ),
          ),
        ),
        const SizedBox(width: AppSpacing.sm),
        Text(
          label,
          style: AppTextStyles.bodySm.copyWith(
            fontWeight: FontWeight.w600,
            color: AppColors.textSecondary,
          ),
        ),
      ],
    );
  }
}
```

- [ ] **Step 4: `stat_block.dart` 작성**

```dart
import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_text_styles.dart';

/// 스탯 강조도.
enum StatEmphasis {
  /// 40px. 화면의 주인공 숫자. 화면당 1개.
  primary,

  /// 20px. 보조 스탯.
  secondary,

  /// 15px. 부수 정보.
  tertiary,
}

/// 단일 스탯 블록.
///
/// **스탯 하나만 렌더한다.** 여러 스탯을 받는 API를 제공하지 않음으로써
/// 균등분할을 구조적으로 막는다 — "아이콘+회색라벨 헤더 / 4등분 /
/// 세로 구분선 / 작은 강조숫자" 조합이 12개 파일에 반복되던 AI
/// 대시보드 패턴의 원인이었다 (spec 2.6).
///
/// 호출부는 `Row`로 배치하되 `Expanded`를 쓰지 않고 `emphasis`를 다르게
/// 줘서 비대칭으로 구성한다. 세로 구분선을 넣지 않는다.
class StatBlock extends StatelessWidget {
  const StatBlock({
    super.key,
    required this.value,
    required this.label,
    this.unit,
    this.emphasis = StatEmphasis.secondary,
    this.valueColor,
    this.crossAxisAlignment = CrossAxisAlignment.start,
  });

  final String value;
  final String label;
  final String? unit;
  final StatEmphasis emphasis;

  /// 기본 [AppColors.textPrimary]. 에디토리얼 화면의 핵심 숫자에만
  /// accent를 준다 (화면당 2곳 이하).
  final Color? valueColor;

  final CrossAxisAlignment crossAxisAlignment;

  static TextStyle valueStyleOf(StatEmphasis emphasis) => switch (emphasis) {
        StatEmphasis.primary => AppTextStyles.display,
        StatEmphasis.secondary => AppTextStyles.h2,
        StatEmphasis.tertiary => AppTextStyles.body,
      };

  static TextStyle _unitStyleOf(StatEmphasis emphasis) => switch (emphasis) {
        StatEmphasis.primary => AppTextStyles.h3,
        StatEmphasis.secondary => AppTextStyles.bodySm,
        StatEmphasis.tertiary => AppTextStyles.label,
      };

  /// 라벨은 값보다 최소 3px 작다.
  static TextStyle _labelStyleOf(StatEmphasis emphasis) => switch (emphasis) {
        StatEmphasis.primary => AppTextStyles.bodySm,
        StatEmphasis.secondary => AppTextStyles.label,
        StatEmphasis.tertiary => AppTextStyles.label,
      };

  @override
  Widget build(BuildContext context) {
    final vStyle = valueStyleOf(emphasis)
        .copyWith(color: valueColor ?? AppColors.textPrimary);

    // 값 + 단위를 한 줄로 두고, 좁으면 전체를 축소한다.
    // 숫자는 정보이므로 자르지 않는다 (Review Focus 5).
    final valueRow = Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.baseline,
      textBaseline: TextBaseline.alphabetic,
      children: [
        Text(value, style: vStyle, maxLines: 1),
        if (unit != null) ...[
          const SizedBox(width: AppSpacing.xxs),
          Text(
            unit!,
            style: _unitStyleOf(emphasis)
                .copyWith(color: AppColors.textSecondary),
            maxLines: 1,
          ),
        ],
      ],
    );

    return Column(
      crossAxisAlignment: crossAxisAlignment,
      mainAxisSize: MainAxisSize.min,
      children: [
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: crossAxisAlignment == CrossAxisAlignment.end
              ? Alignment.centerRight
              : Alignment.centerLeft,
          child: valueRow,
        ),
        const SizedBox(height: AppSpacing.xs),
        Text(
          label,
          style: _labelStyleOf(emphasis)
              .copyWith(color: AppColors.textSecondary),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
      ],
    );
  }
}
```

크기 차이 검증 — 테스트의 "최소 3px" 조건을 만족하는지:
- `primary`: 값 40 / 라벨 13 → 27 ✓
- `secondary`: 값 20 / 라벨 10 → 10 ✓  (12px 토큰은 Task 3 에서 폐기됐다)
- `tertiary`: 값 15 / 라벨 10 → 5 ✓

- [ ] **Step 5: 테스트 통과 확인**

Run: `flutter test test/core/widgets/stat_widgets_test.dart`
Expected: PASS (2 group, 18 test)

- [ ] **Step 6: 전체 회귀 확인**

Run: `flutter test && flutter analyze`
Expected: 테스트 전부 PASS, analyze 에러 0

`InfoChip` / `StatBox` / `StatNumber`는 아직 삭제하지 않는다 (호출부가 `lib/features`에 있다). Phase 6에서 제거한다.

- [ ] **Step 7: 커밋**

```bash
git add lib/core/widgets/status_dot.dart lib/core/widgets/stat_block.dart test/core/widgets/stat_widgets_test.dart
git commit -m "$(cat <<'MSG'
feat(widgets): StatusDot + StatBlock 신설

StatusDot — InfoChip/InfoChipFilled 의 "틴트 배경 + 같은 색 테두리 +
같은 색 아이콘 + 같은 색 텍스트" 4겹 조합을 대체한다. 점만 색을 갖고
텍스트는 중성색으로 고정해, 거부/대기/승인 3개가 색만 다른 신호등처럼
보이던 문제를 없앤다. 텍스트 색이 status 와 무관함을 테스트로 박는다.

StatBlock — "아이콘+회색라벨 헤더 / 4등분 / 세로 구분선 / 16px w900
숫자" 조합이 12개 파일에 반복되던 AI 대시보드 패턴을 제거한다. 스탯
하나만 받는 API 로 균등분할을 구조적으로 막고, Expanded 와 구분선을
만들지 않음을 테스트로 고정한다.

값과 라벨의 크기 차이를 최소 3px 로 보장한다 — 기존 16/10 은 6px
차이라 스탯인데도 작아 보였다. primary 는 40px 로 숫자를 주인공으로
만든다. 긴 값은 FittedBox 로 축소하고 자르지 않는다.

Co-Authored-By: Claude Opus 5 <noreply@anthropic.com>
MSG
)"
```

---

## Task 12: AppSectionHeader + DangerZone

`SectionLabel`을 대체하고, 위험 액션을 본문에서 격리하는 컨테이너를 만든다. 사용자가 지적한 "리그·대회 관리의 빨간 테두리 버튼" 문제의 구조적 해법이다.

**Files:**
- Create: `lib/core/widgets/app_section_header.dart`
- Create: `lib/core/widgets/danger_zone.dart`
- Test: `test/core/widgets/danger_zone_test.dart` (신규)

**Interfaces:**
- Consumes: Task 10 `AppListRow` `AppListGroup`, Task 1 `AppColors`, Task 3 `AppTextStyles`, `AppSpacing`
- Produces:

```dart
class AppSectionHeader extends StatelessWidget {
  const AppSectionHeader({
    super.key,
    required this.title,
    this.value,
    this.micro = false,
  });

  final String title;
  final String? value;
  final bool micro;
}

/// 위험 구역의 한 항목.
class DangerAction {
  const DangerAction({
    required this.label,
    required this.description,
    required this.onTap,
  });

  final String label;
  final String description;
  final VoidCallback onTap;
}

class DangerZone extends StatelessWidget {
  const DangerZone({
    super.key,
    required this.actions,
    this.title = '위험 구역',
    this.topSpacing,
  });

  final List<DangerAction> actions;
  final String title;
  final double? topSpacing;
}
```

`DangerZone`은 `AppSpacing.block`(48) 상단 간격을 스스로 넣는다 — 호출부가 간격을 잊어 본문에 붙는 일을 막는다. 각 항목은 `description`이 **필수**다. 결과를 설명하지 않는 위험 액션을 못 만들게 한다.

- [ ] **Step 1: 실패하는 테스트 작성**

`test/core/widgets/danger_zone_test.dart`:

```dart
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fishing_competition/core/theme/app_colors.dart';
import 'package:fishing_competition/core/theme/app_text_styles.dart';
import 'package:fishing_competition/core/theme/app_theme.dart';
import 'package:fishing_competition/core/widgets/app_list_row.dart';
import 'package:fishing_competition/core/widgets/app_section_header.dart';
import 'package:fishing_competition/core/widgets/danger_zone.dart';

Widget wrap(Widget child, {double width = 360}) => MaterialApp(
      theme: AppTheme.darkTheme,
      home: Scaffold(
        body: SingleChildScrollView(
          child: SizedBox(width: width, child: child),
        ),
      ),
    );

void main() {
  group('AppSectionHeader — SectionLabel 을 대체한다', () {
    testWidgets('title 이 h3 로 나온다', (tester) async {
      await tester.pumpWidget(wrap(const AppSectionHeader(title: '참여 중인 리그')));

      final t = tester.widget<Text>(find.text('참여 중인 리그'));
      expect(t.style?.fontSize, AppTextStyles.h3.fontSize);
      expect(t.style?.color, AppColors.textPrimary);
    });

    testWidgets('value 가 우측에 중성색으로 나온다', (tester) async {
      await tester.pumpWidget(wrap(const AppSectionHeader(
        title: '참여 중인 리그',
        value: '3',
      )));

      expect(tester.widget<Text>(find.text('3')).style?.color,
          AppColors.textSecondary);
      expect(tester.getCenter(find.text('3')).dx,
          greaterThan(tester.getCenter(find.text('참여 중인 리그')).dx));
    });

    testWidgets('micro 면 10px 대문자 라벨 스타일이다 — 에디토리얼 전용',
        (tester) async {
      await tester.pumpWidget(wrap(const AppSectionHeader(
        title: '내 순위',
        micro: true,
      )));

      final t = tester.widget<Text>(find.text('내 순위'));
      expect(t.style?.fontSize, AppTextStyles.label.fontSize);
      expect(t.style?.letterSpacing, AppTextStyles.label.letterSpacing);
      expect(t.style?.fontWeight, FontWeight.w700);
    });

    testWidgets('micro 는 bg 위에서 쓰므로 textTertiary 다', (tester) async {
      await tester.pumpWidget(wrap(const AppSectionHeader(
        title: '내 순위',
        micro: true,
      )));
      expect(tester.widget<Text>(find.text('내 순위')).style?.color,
          AppColors.textTertiary);
    });

    testWidgets('테두리와 배경이 없다', (tester) async {
      await tester.pumpWidget(wrap(const AppSectionHeader(title: '섹션')));
      expect(find.descendant(
        of: find.byType(AppSectionHeader),
        matching: find.byType(DecoratedBox),
      ), findsNothing);
    });
  });

  group('DangerZone — 위험 액션을 본문에서 격리한다', () {
    final actions = [
      DangerAction(
        label: '대회 종료',
        description: '순위가 확정되고 조과 등록이 막힙니다',
        onTap: () {},
      ),
      DangerAction(
        label: '리그 삭제',
        description: '연결된 게시물이 모두 삭제됩니다',
        onTap: () {},
      ),
    ];

    testWidgets('기본 제목이 "위험 구역" 이다', (tester) async {
      await tester.pumpWidget(wrap(DangerZone(actions: actions)));
      expect(find.text('위험 구역'), findsOneWidget);
    });

    testWidgets('제목이 micro 라벨 스타일이다', (tester) async {
      await tester.pumpWidget(wrap(DangerZone(actions: actions)));

      final t = tester.widget<Text>(find.text('위험 구역'));
      expect(t.style?.fontSize, AppTextStyles.label.fontSize);
      expect(t.style?.letterSpacing, AppTextStyles.label.letterSpacing);
    });

    testWidgets('상단 간격 48 을 스스로 넣는다 — 본문에 붙지 않는다', (tester) async {
      await tester.pumpWidget(wrap(DangerZone(actions: actions)));

      final gap = tester.widget<SizedBox>(
        find.byKey(const Key('danger-zone-gap')),
      );
      expect(gap.height, 48.0);
    });

    testWidgets('topSpacing 으로 간격을 조절할 수 있다', (tester) async {
      await tester.pumpWidget(wrap(DangerZone(
        actions: actions,
        topSpacing: 0,
      )));

      final gap = tester.widget<SizedBox>(
        find.byKey(const Key('danger-zone-gap')),
      );
      expect(gap.height, 0.0);
    });

    testWidgets('각 액션이 AppListRow 로 나오고 라벨만 빨강이다', (tester) async {
      await tester.pumpWidget(wrap(DangerZone(actions: actions)));

      expect(find.byType(AppListRow), findsNWidgets(2));
      expect(tester.widget<Text>(find.text('대회 종료')).style?.color,
          AppColors.danger);
      expect(tester.widget<Text>(find.text('리그 삭제')).style?.color,
          AppColors.danger);
    });

    testWidgets('description 이 중성색 서브텍스트로 나온다 — 빨강 1겹', (tester) async {
      await tester.pumpWidget(wrap(DangerZone(actions: actions)));

      expect(
          tester
              .widget<Text>(find.text('순위가 확정되고 조과 등록이 막힙니다'))
              .style
              ?.color,
          AppColors.textSecondary);
    });

    testWidgets('AppListGroup 으로 묶여 테두리가 없다', (tester) async {
      await tester.pumpWidget(wrap(DangerZone(actions: actions)));

      expect(find.byType(AppListGroup), findsOneWidget);

      final box = tester.widget<DecoratedBox>(
        find.descendant(of: find.byType(AppListGroup), matching: find.byType(DecoratedBox)).first,
      );
      final d = box.decoration as BoxDecoration;
      expect(d.border, isNull);
      expect(d.color, AppColors.surface1);
      expect(d.color, isNot(AppColors.danger));
    });

    testWidgets('빨간 배경이나 빨간 테두리를 어디에도 쓰지 않는다', (tester) async {
      await tester.pumpWidget(wrap(DangerZone(actions: actions)));

      final boxes = find.descendant(
        of: find.byType(DangerZone),
        matching: find.byType(DecoratedBox),
      );
      for (var i = 0; i < tester.widgetList(boxes).length; i++) {
        final d = tester.widget<DecoratedBox>(boxes.at(i)).decoration as BoxDecoration;
        expect(d.color, isNot(AppColors.danger));
        expect(d.color, isNot(AppColors.dangerSolid));
        expect(d.border, isNull);
      }
    });

    testWidgets('chevron 을 그리지 않는다 — 이동이 아니라 실행이다', (tester) async {
      await tester.pumpWidget(wrap(DangerZone(actions: actions)));
      expect(find.byKey(const Key('app-list-row-chevron')), findsNothing);
    });

    testWidgets('탭하면 해당 액션의 onTap 이 호출된다', (tester) async {
      var ended = 0;
      var deleted = 0;
      await tester.pumpWidget(wrap(DangerZone(actions: [
        DangerAction(
          label: '대회 종료',
          description: '순위가 확정됩니다',
          onTap: () => ended++,
        ),
        DangerAction(
          label: '리그 삭제',
          description: '게시물이 삭제됩니다',
          onTap: () => deleted++,
        ),
      ])));

      await tester.tap(find.text('대회 종료'));
      await tester.pumpAndSettle();
      expect(ended, 1);
      expect(deleted, 0);

      await tester.tap(find.text('리그 삭제'));
      await tester.pumpAndSettle();
      expect(deleted, 1);
    });

    testWidgets('actions 가 비면 아무것도 렌더하지 않는다', (tester) async {
      await tester.pumpWidget(wrap(const DangerZone(actions: [])));
      expect(tester.takeException(), isNull);
      expect(find.text('위험 구역'), findsNothing);
      expect(find.byType(AppListGroup), findsNothing);
    });
  });
}
```

- [ ] **Step 2: 테스트가 실패하는지 확인**

Run: `flutter test test/core/widgets/danger_zone_test.dart`
Expected: FAIL — 두 파일이 없어 컴파일 에러

- [ ] **Step 3: `app_section_header.dart` 작성**

```dart
import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_text_styles.dart';

/// 섹션 헤더.
///
/// 기존 `SectionLabel`을 대체한다. 기본은 h3(17 w600) 제목 + 우측
/// 보조값이다.
///
/// [micro]는 10px 대문자 라벨 스타일로, **에디토리얼 화면 전용**이다
/// (spec 3.1). 관리·리스트 화면에는 쓰지 않는다.
class AppSectionHeader extends StatelessWidget {
  const AppSectionHeader({
    super.key,
    required this.title,
    this.value,
    this.micro = false,
  });

  final String title;

  /// 우측 보조값 (개수 등).
  final String? value;

  /// 10px 대문자 라벨. 에디토리얼 화면 전용.
  final bool micro;

  @override
  Widget build(BuildContext context) {
    // micro는 bg(#09090B) 위에서만 쓰므로 textTertiary가 AA를 통과한다.
    final titleStyle = micro
        ? AppTextStyles.label.copyWith(color: AppColors.textTertiary)
        : AppTextStyles.h3.copyWith(color: AppColors.textPrimary);

    // `Expanded` 를 쓰면 안 된다 — 느슨한 폭에서도 가용 폭을 전부 차지해
    // 인라인 헤더가 내용에 맞춰 줄어들지 못한다(Task 9·10 과 같은 계열).
    return Row(
      mainAxisSize: MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      crossAxisAlignment: CrossAxisAlignment.baseline,
      textBaseline: TextBaseline.alphabetic,
      children: [
        Flexible(
          child: Text(
            micro ? title.toUpperCase() : title,
            style: titleStyle,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
        if (value != null) ...[
          const SizedBox(width: AppSpacing.md),
          Text(
            value!,
            style: AppTextStyles.bodySm.copyWith(color: AppColors.textSecondary),
          ),
        ],
      ],
    );
  }
}
```

> 한글은 `toUpperCase()`가 무의미하지만 영문 라벨("LIVE", "D-3")에는 적용된다. 테스트는 `find.text('내 순위')`로 찾으므로 한글이 그대로 남아 통과한다.

- [ ] **Step 4: `danger_zone.dart` 작성**

```dart
import 'package:flutter/material.dart';

import '../theme/app_spacing.dart';
import 'app_list_row.dart';
import 'app_section_header.dart';

/// 위험 구역의 한 항목.
///
/// [description]이 필수다 — 결과를 설명하지 않는 위험 액션을 만들 수
/// 없게 한다.
class DangerAction {
  const DangerAction({
    required this.label,
    required this.description,
    required this.onTap,
  });

  final String label;

  /// 실행하면 무슨 일이 일어나는지 한 줄로.
  final String description;

  /// 보통 `showDeleteConfirmSheet`(SlideToConfirm)를 띄운다.
  final VoidCallback onTap;
}

/// 위험 액션 격리 컨테이너.
///
/// 화면 **스크롤 맨 아래**에 둔다. 상단 간격 48을 스스로 넣으므로
/// 호출부가 간격을 잊어도 본문에 붙지 않는다.
///
/// 기존에는 "대회 종료"가 본문 중간에 빨강 5겹(foreground + 배경 14% +
/// 테두리 60% + 아이콘 + 텍스트) 버튼으로 떠 있어 시선을 계속 끌었고,
/// "저장"과 같은 무게로 보였다 (spec 2.5).
///
/// 여기서는 빨강이 **라벨 텍스트 1겹**만이다. 배경·테두리에 빨강을
/// 쓰지 않는다.
class DangerZone extends StatelessWidget {
  const DangerZone({
    super.key,
    required this.actions,
    this.title = '위험 구역',
    this.topSpacing,
  });

  final List<DangerAction> actions;
  final String title;

  /// 기본 [AppSpacing.block] (48).
  final double? topSpacing;

  @override
  Widget build(BuildContext context) {
    if (actions.isEmpty) return const SizedBox.shrink();

    // `start` 로 두면 타이트 폭에서 그룹이 쪼그라들고, 그냥 `stretch` 로
    // 바꾸면 느슨한 폭에서 화면 전체로 펼쳐진다. `IntrinsicWidth` 가 먼저
    // "가장 넓은 행" 폭을 정하고 `stretch` 가 그 폭에 맞춘다
    // (AppListGroup 과 같은 해법).
    return IntrinsicWidth(
      child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          key: const Key('danger-zone-gap'),
          height: topSpacing ?? AppSpacing.block,
        ),
        // 좌우 여백은 호출부가 정한다. 여기서 들여쓰면 헤더만 16px
        // 밀려 아래 그룹과 어긋난다.
        AppSectionHeader(title: title, micro: true),
        const SizedBox(height: AppSpacing.md),
        AppListGroup(
          children: [
            for (final a in actions)
              AppListRow(
                label: a.label,
                subtitle: a.description,
                danger: true,
                onTap: a.onTap,
              ),
          ],
        ),
      ],
    );
  }
}
```

- [ ] **Step 5: 테스트 통과 확인**

Run: `flutter test test/core/widgets/danger_zone_test.dart`
Expected: PASS (2 group, 17 test)

- [ ] **Step 6: 전체 회귀 확인**

Run: `flutter test && flutter analyze`
Expected: 테스트 전부 PASS, analyze 에러 0

- [ ] **Step 7: 커밋**

```bash
git add lib/core/widgets/app_section_header.dart lib/core/widgets/danger_zone.dart test/core/widgets/danger_zone_test.dart
git commit -m "$(cat <<'MSG'
feat(widgets): AppSectionHeader + DangerZone 신설

DangerZone — 리그·대회 관리 화면의 "빨간 테두리 버튼" 문제를 구조로
해결한다. league_manage_screen:1288 의 "대회 종료" 는 빨강이 5겹
(foreground + 배경 14% + 테두리 60% + 아이콘 + 텍스트)이고 본문
중간에 있어 "저장" 과 같은 무게로 보였다. 관리 화면 하나에 빨간
요소가 7개였다.

위험 액션을 화면 맨 아래로 격리하고 빨강을 라벨 텍스트 1겹으로
줄인다. 배경·테두리에 빨강을 쓰지 않음을 테스트로 고정한다. 상단
간격 48 을 위젯이 스스로 넣어 호출부가 잊어도 본문에 붙지 않는다.
DangerAction 은 description 을 필수로 둬서 결과를 설명하지 않는 위험
액션을 만들 수 없게 한다. chevron 도 그리지 않는다 — 실행이기 때문이다.

AppSectionHeader — SectionLabel 을 대체한다. 기본은 h3 제목 + 우측
보조값, micro 는 10px 대문자 라벨로 에디토리얼 화면 전용이다.

Co-Authored-By: Claude Opus 5 <noreply@anthropic.com>
MSG
)"
```

---

## Task 13: AppAppBar

AppBar 40곳이 개별 구현되어 타이틀 크기·액션 간격이 화면마다 다르다. Phase 3에서 치환할 공용 AppBar를 만든다.

**Files:**
- Create: `lib/core/widgets/app_app_bar.dart`
- Test: `test/core/widgets/app_app_bar_test.dart` (신규)

**Interfaces:**
- Consumes: Task 8 `AppIconButton`, Task 1 `AppColors`, Task 3 `AppTextStyles`, Task 4 `AppIconSize`, `AppSpacing`
- Produces:

```dart
class AppAppBar extends StatelessWidget implements PreferredSizeWidget {
  const AppAppBar({
    super.key,
    this.title,
    this.titleWidget,
    this.actions = const [],
    this.showBack = true,
    this.onBack,
    this.bottom,
  });

  final String? title;
  final Widget? titleWidget;
  final List<Widget> actions;
  final bool showBack;
  final VoidCallback? onBack;
  final PreferredSizeWidget? bottom;

  static const double toolbarHeight = 52;

  @override
  Size get preferredSize;
}
```

`title`과 `titleWidget`을 동시에 주면 `titleWidget`이 이긴다. `showBack`은 `Navigator.canPop`이 false면 무시된다.

- [ ] **Step 1: 실패하는 테스트 작성**

`test/core/widgets/app_app_bar_test.dart`:

```dart
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fishing_competition/core/theme/app_colors.dart';
import 'package:fishing_competition/core/theme/app_text_styles.dart';
import 'package:fishing_competition/core/theme/app_theme.dart';
import 'package:fishing_competition/core/widgets/app_app_bar.dart';
import 'package:fishing_competition/core/widgets/app_icon_button.dart';

Widget wrap(Widget appBar, {Widget? body}) => MaterialApp(
      theme: AppTheme.darkTheme,
      home: Scaffold(
        appBar: appBar as PreferredSizeWidget,
        body: body ?? const SizedBox(),
      ),
    );

/// 라우트를 하나 더 쌓아 canPop 이 true 인 상태를 만든다.
Widget wrapPushed(Widget appBar) => MaterialApp(
      theme: AppTheme.darkTheme,
      home: Builder(
        builder: (context) => Scaffold(
          body: Builder(
            builder: (inner) {
              WidgetsBinding.instance.addPostFrameCallback((_) {
                Navigator.of(inner).push(MaterialPageRoute(
                  builder: (_) => Scaffold(
                    appBar: appBar as PreferredSizeWidget,
                    body: const SizedBox(),
                  ),
                ));
              });
              return const SizedBox();
            },
          ),
        ),
      ),
    );

void main() {
  group('타이틀', () {
    testWidgets('title 이 h2 스타일로 나온다', (tester) async {
      await tester.pumpWidget(wrap(const AppAppBar(title: '리그 관리')));

      final t = tester.widget<Text>(find.text('리그 관리'));
      expect(t.style?.fontSize, AppTextStyles.h2.fontSize);
      expect(t.style?.fontWeight, AppTextStyles.h2.fontWeight);
      expect(t.style?.color, AppColors.textPrimary);
    });

    testWidgets('왼쪽 정렬이다 — centerTitle false', (tester) async {
      await tester.pumpWidget(wrap(const AppAppBar(title: '리그 관리')));

      final screenWidth = tester.getSize(find.byType(Scaffold)).width;
      expect(tester.getCenter(find.text('리그 관리')).dx,
          lessThan(screenWidth / 2));
    });

    testWidgets('titleWidget 이 title 을 이긴다', (tester) async {
      await tester.pumpWidget(wrap(const AppAppBar(
        title: '리그 관리',
        titleWidget: Text('커스텀', key: Key('custom-title')),
      )));

      expect(find.byKey(const Key('custom-title')), findsOneWidget);
      expect(find.text('리그 관리'), findsNothing);
    });

    testWidgets('둘 다 없으면 타이틀이 없다', (tester) async {
      await tester.pumpWidget(wrap(const AppAppBar()));
      expect(tester.takeException(), isNull);
    });

    testWidgets('긴 타이틀이 한 줄 ellipsis 된다', (tester) async {
      await tester.pumpWidget(wrap(const AppAppBar(
        title: '가을 감성돔 리그 참가자 조과 검수 및 순위 확정 관리',
      )));

      expect(tester.takeException(), isNull);
      final t = tester.widget<Text>(
        find.text('가을 감성돔 리그 참가자 조과 검수 및 순위 확정 관리'),
      );
      expect(t.maxLines, 1);
      expect(t.overflow, TextOverflow.ellipsis);
    });
  });

  group('높이 / 모양', () {
    test('toolbarHeight 가 52 다', () {
      expect(AppAppBar.toolbarHeight, 52.0);
    });

    testWidgets('preferredSize 가 toolbarHeight 다', (tester) async {
      const bar = AppAppBar(title: '리그');
      expect(bar.preferredSize.height, AppAppBar.toolbarHeight);
    });

    testWidgets('bottom 이 있으면 preferredSize 에 더해진다', (tester) async {
      // 두 TabBar 의 preferredSize 를 비교하면 순환 논증이다 — 고정 높이
      // PreferredSize 로 산술을 직접 고정한다. (실측: 빈 TabBar 와 실제
      // 2탭 TabBar 모두 48.0 이라 브리프의 원래 비교는 통과하긴 했다.)
      const bar = AppAppBar(
        title: '리그',
        bottom: PreferredSize(
          preferredSize: Size.fromHeight(40),
          child: SizedBox(height: 40),
        ),
      );
      expect(bar.preferredSize.height, AppAppBar.toolbarHeight + 40);
    });

    testWidgets('배경이 bg 이고 elevation 이 0 이다', (tester) async {
      await tester.pumpWidget(wrap(const AppAppBar(title: '리그')));

      final bar = tester.widget<AppBar>(find.byType(AppBar));
      expect(bar.backgroundColor, AppColors.bg);
      expect(bar.elevation, 0);
      expect(bar.scrolledUnderElevation, 0);
    });
  });

  group('뒤로가기', () {
    testWidgets('pop 할 수 없으면 뒤로가기를 그리지 않는다', (tester) async {
      await tester.pumpWidget(wrap(const AppAppBar(title: '피드')));
      expect(find.byKey(const Key('app-app-bar-back')), findsNothing);
    });

    testWidgets('pop 할 수 있으면 뒤로가기가 나온다', (tester) async {
      await tester.pumpWidget(wrapPushed(const AppAppBar(title: '상세')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('app-app-bar-back')), findsOneWidget);
    });

    testWidgets('showBack false 면 그리지 않는다', (tester) async {
      await tester.pumpWidget(
          wrapPushed(const AppAppBar(title: '상세', showBack: false)));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('app-app-bar-back')), findsNothing);
    });

    testWidgets('AppIconButton 을 쓴다 — IconButton 이 아니다', (tester) async {
      await tester.pumpWidget(wrapPushed(const AppAppBar(title: '상세')));
      await tester.pumpAndSettle();

      expect(find.byType(AppIconButton), findsOneWidget);
      expect(find.byType(IconButton), findsNothing);
      expect(find.byType(BackButton), findsNothing);
    });

    testWidgets('onBack 을 주면 그것이 호출된다', (tester) async {
      var backs = 0;
      await tester.pumpWidget(wrapPushed(AppAppBar(
        title: '상세',
        onBack: () => backs++,
      )));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('app-app-bar-back')));
      await tester.pumpAndSettle();
      expect(backs, 1);
    });

    testWidgets('뒤로가기에 접근성 라벨이 있다', (tester) async {
      await tester.pumpWidget(wrapPushed(const AppAppBar(title: '상세')));
      await tester.pumpAndSettle();
      expect(find.bySemanticsLabel('뒤로'), findsOneWidget);
    });
  });

  group('액션', () {
    testWidgets('actions 가 우측에 순서대로 나온다', (tester) async {
      await tester.pumpWidget(wrap(AppAppBar(
        title: '피드',
        actions: [
          AppIconButton(
            key: const Key('a1'),
            icon: Icons.search,
            semanticLabel: '검색',
            onTap: () {},
          ),
          AppIconButton(
            key: const Key('a2'),
            icon: Icons.add,
            semanticLabel: '추가',
            onTap: () {},
          ),
        ],
      )));

      expect(tester.getCenter(find.byKey(const Key('a1'))).dx,
          lessThan(tester.getCenter(find.byKey(const Key('a2'))).dx));
      expect(tester.getCenter(find.byKey(const Key('a1'))).dx,
          greaterThan(tester.getCenter(find.text('피드')).dx));
    });

    testWidgets('actions 가 비면 빈 영역이 없다', (tester) async {
      await tester.pumpWidget(wrap(const AppAppBar(title: '피드')));
      expect(find.byType(AppIconButton), findsNothing);
    });

    testWidgets('액션 우측 여백이 통일돼 있다', (tester) async {
      await tester.pumpWidget(wrap(AppAppBar(
        title: '피드',
        actions: [
          AppIconButton(
            key: const Key('a1'),
            icon: Icons.add,
            semanticLabel: '추가',
            onTap: () {},
          ),
        ],
      )));

      final screenWidth = tester.getSize(find.byType(Scaffold)).width;
      final right = tester.getTopRight(find.byKey(const Key('a1'))).dx;
      // 화면 우측에서 8~16px 사이
      expect(screenWidth - right, greaterThanOrEqualTo(8.0));
      expect(screenWidth - right, lessThanOrEqualTo(16.0));
    });
  });
}
```

- [ ] **Step 2: 테스트가 실패하는지 확인**

Run: `flutter test test/core/widgets/app_app_bar_test.dart`
Expected: FAIL — `app_app_bar.dart`가 없어 컴파일 에러

- [ ] **Step 3: `app_app_bar.dart` 작성**

```dart
import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_text_styles.dart';
import 'app_icon_button.dart';

/// 공용 AppBar.
///
/// AppBar 40곳이 개별 구현되어 타이틀 크기와 액션 간격이 화면마다
/// 달랐다. 이 위젯으로 통일한다.
///
/// 뒤로가기는 Material `BackButton` 대신 [AppIconButton]을 쓴다 —
/// 아이콘 체계와 탭 반응을 앱 전체와 맞추기 위해서다.
class AppAppBar extends StatelessWidget implements PreferredSizeWidget {
  const AppAppBar({
    super.key,
    this.title,
    this.titleWidget,
    this.actions = const [],
    this.showBack = true,
    this.onBack,
    this.bottom,
  });

  final String? title;

  /// [title]보다 우선한다.
  final Widget? titleWidget;

  final List<Widget> actions;

  /// `Navigator.canPop`이 false면 무시된다.
  final bool showBack;

  /// 기본 동작은 `Navigator.maybePop`.
  final VoidCallback? onBack;

  final PreferredSizeWidget? bottom;

  static const double toolbarHeight = 52;

  @override
  Size get preferredSize => Size.fromHeight(
        toolbarHeight + (bottom?.preferredSize.height ?? 0),
      );

  @override
  Widget build(BuildContext context) {
    final canPop = Navigator.of(context).canPop();
    final showBackButton = showBack && canPop;

    Widget? titleChild = titleWidget;
    if (titleChild == null && title != null) {
      titleChild = Text(
        title!,
        style: AppTextStyles.h2.copyWith(color: AppColors.textPrimary),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      );
    }

    return AppBar(
      toolbarHeight: toolbarHeight,
      backgroundColor: AppColors.bg,
      foregroundColor: AppColors.textPrimary,
      elevation: 0,
      scrolledUnderElevation: 0,
      // Material 3 는 콘텐츠가 바 아래로 스크롤될 때 surface 를 틴트한다.
      // elevation 0 만으로는 막히지 않으므로 명시적으로 끈다.
      surfaceTintColor: Colors.transparent,
      centerTitle: false,
      titleSpacing: showBackButton ? 0 : AppSpacing.xl,
      automaticallyImplyLeading: false,
      leading: showBackButton
          ? Padding(
              padding: const EdgeInsets.only(left: AppSpacing.md),
              child: AppIconButton(
                key: const Key('app-app-bar-back'),
                icon: LucideIcons.chevronLeft,
                semanticLabel: '뒤로',
                color: AppColors.textPrimary,
                onTap: onBack ?? () => Navigator.of(context).maybePop(),
              ),
            )
          : null,
      leadingWidth: showBackButton ? 48 : 0,
      title: titleChild,
      actions: actions.isEmpty
          ? null
          : [
              ...actions,
              const SizedBox(width: AppSpacing.md),
            ],
      bottom: bottom,
    );
  }
}
```

- [ ] **Step 4: 테스트 통과 확인**

Run: `flutter test test/core/widgets/app_app_bar_test.dart`
Expected: PASS (4 group, 17 test)

`bottom` preferredSize 테스트가 `const TabBar(tabs: [])`로 높이를 계산하는데 Flutter 버전에 따라 값이 다를 수 있다. 실패하면 실제 값을 확인해 테스트를 그 값으로 고정한다.

- [ ] **Step 5: 전체 회귀 확인**

Run: `flutter test && flutter analyze`
Expected: 테스트 전부 PASS, analyze 에러 0

- [ ] **Step 6: 커밋**

```bash
git add lib/core/widgets/app_app_bar.dart test/core/widgets/app_app_bar_test.dart
git commit -m "$(cat <<'MSG'
feat(widgets): AppAppBar 신설 — AppBar 40곳 개별 구현을 흡수할 공용 바

AppBar 가 40곳에서 각자 만들어져 타이틀 크기, 액션 간격, 뒤로가기
아이콘이 화면마다 달랐다.

h2(20 w700) 타이틀 왼쪽 정렬, toolbarHeight 52, elevation 0,
액션 우측 여백 8 로 통일한다. 긴 타이틀은 한 줄 ellipsis 된다.

뒤로가기는 Material BackButton 대신 AppIconButton + Lucide
chevronLeft 를 쓴다 — 아이콘 체계와 탭 반응을 앱 전체와 맞춘다.
Navigator.canPop 이 false 면 자동으로 숨긴다. 접근성 라벨 "뒤로" 포함.

Phase 3 에서 40곳을 이 위젯으로 치환한다.

Co-Authored-By: Claude Opus 5 <noreply@anthropic.com>
MSG
)"
```

---

## Task 14: 디자인 시스템 가드 테스트 + 카탈로그 + 문서

spec §1의 수치 목표를 **테스트로 자동 측정**한다. Phase 2 시점의 범위는 `lib/core/`이고, Phase가 진행되며 범위를 넓힌다. 카탈로그와 설계 문서를 갱신해 Phase 1~2를 닫는다.

**Files:**
- Create: `test/core/design_system_guard_test.dart`
- Modify: `lib/dev/widget_catalog_screen.dart`
- Modify: `docs/DESIGN_SYSTEM.md`
- Test: 가드 테스트 자체가 테스트다

**Interfaces:**
- Consumes: Task 1~13의 모든 토큰·위젯
- Produces: 없음 (검증·문서 전용)

- [ ] **Step 1: 가드 테스트 작성**

`test/core/design_system_guard_test.dart`:

```dart
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// 금지 패턴을 소스에서 직접 찾는다.
///
/// spec 1 의 수치 목표를 자동 측정한다. Phase 2 현재 범위는 `lib/core/`
/// 다. Phase 3~6 에서 `lib/features/` 를 정리하면 [scanRoots] 에
/// 추가한다.
const scanRoots = ['lib/core/widgets', 'lib/core/theme'];

/// 토큰 정의 파일과 폐기 별칭 파일은 일부 규칙에서 제외한다.
const colorLiteralAllowlist = {
  'lib/core/theme/app_colors.dart',
};

List<File> dartFiles(List<String> roots) {
  final out = <File>[];
  for (final r in roots) {
    final dir = Directory(r);
    if (!dir.existsSync()) continue;
    out.addAll(dir
        .listSync(recursive: true)
        .whereType<File>()
        .where((f) => f.path.endsWith('.dart')));
  }
  return out;
}

/// 파일별 위반 줄을 모은다. `path:line  내용` 형태.
List<String> violations(
  List<String> roots,
  RegExp pattern, {
  Set<String> allowlist = const {},
}) {
  final out = <String>[];
  for (final f in dartFiles(roots)) {
    final rel = f.path.replaceFirst('${Directory.current.path}/', '');
    if (allowlist.contains(rel)) continue;

    final lines = f.readAsLinesSync();
    for (var i = 0; i < lines.length; i++) {
      final line = lines[i];
      // 주석 줄은 건너뛴다 — 문서에 금지 패턴을 적을 수 있어야 한다.
      final trimmed = line.trimLeft();
      if (trimmed.startsWith('//') || trimmed.startsWith('///')) continue;
      if (pattern.hasMatch(line)) {
        out.add('$rel:${i + 1}  ${line.trim()}');
      }
    }
  }
  return out;
}

void main() {
  group('테두리 금지 — spec 3.2', () {
    test('Border.all 을 쓰지 않는다', () {
      final v = violations(scanRoots, RegExp(r'\bBorder\.all\s*\('));
      expect(v, isEmpty, reason: '테두리 대신 surface 단계로 구분할 것:\n${v.join('\n')}');
    });

    test('BorderSide 를 쓰지 않는다 — 입력 포커스만 예외', () {
      final v = violations(
        scanRoots,
        RegExp(r'\bBorderSide\s*\('),
        // 입력 필드 포커스 테두리는 접근성상 필요하다. ThemeData 한
        // 곳에만 두고 위젯에서는 쓰지 않는다.
        allowlist: {'lib/core/theme/app_theme.dart'},
      );
      expect(v, isEmpty, reason: '다음 줄을 제거할 것:\n${v.join('\n')}');
    });

    test('app_theme 의 BorderSide 는 포커스/에러 테두리뿐이다', () {
      final src = File('lib/core/theme/app_theme.dart').readAsStringSync();
      final sides = RegExp(r'\bBorderSide\s*\(').allMatches(src).length;
      // focusedBorder / errorBorder / focusedErrorBorder × 다크·라이트 = 6
      expect(sides, lessThanOrEqualTo(6),
          reason: 'app_theme 에 테두리가 $sides 개다. 포커스·에러용만 남길 것');
    });

    test('Divider 위젯을 쓰지 않는다 — 간격 또는 AppListGroup hairline 을 쓴다', () {
      final v = violations(scanRoots, RegExp(r'\b(Divider|VerticalDivider)\s*\('));
      expect(v, isEmpty, reason: '다음 줄을 제거할 것:\n${v.join('\n')}');
    });
  });

  group('색 하드코딩 금지 — spec 3.2', () {
    test('Color(0x…) 리터럴은 app_colors.dart 에만 있다', () {
      final v = violations(
        scanRoots,
        RegExp(r'Color\(0x[0-9A-Fa-f]{8}\)'),
        allowlist: colorLiteralAllowlist,
      );
      expect(v, isEmpty, reason: 'AppColors 토큰을 쓸 것:\n${v.join('\n')}');
    });

    test('Colors.red / green / grey 등 Material 색을 쓰지 않는다', () {
      final v = violations(
        scanRoots,
        RegExp(r'\bColors\.(red|green|grey|gray|blue|orange|amber|yellow|purple|pink|cyan|teal|indigo)\b'),
      );
      expect(v, isEmpty, reason: 'AppColors 토큰을 쓸 것:\n${v.join('\n')}');
    });
  });

  group('타이포 — spec 4.2', () {
    test('FontWeight.w800 / w900 을 쓰지 않는다', () {
      final v = violations(scanRoots, RegExp(r'FontWeight\.(w800|w900)\b'));
      expect(v, isEmpty, reason: 'w700 상한. 다음 줄을 고칠 것:\n${v.join('\n')}');
    });

    test('fontSize 리터럴을 쓰지 않는다 — AppTextStyles 토큰을 쓴다', () {
      final v = violations(
        scanRoots,
        RegExp(r'fontSize:\s*[0-9]'),
        allowlist: {'lib/core/theme/app_text_styles.dart'},
      );
      expect(v, isEmpty, reason: 'AppTextStyles 를 쓸 것:\n${v.join('\n')}');
    });
  });

  group('탭 요소 — spec 5.1', () {
    /// `AppTappable` 자신과 실제 제스처를 처리하는 위젯은 제외한다
    /// (spec 5.1.1 C).
    const tapAllowlist = {
      'lib/core/widgets/app_tappable.dart',
      'lib/core/widgets/slide_to_confirm.dart',
    };

    test('GestureDetector 를 직접 쓰지 않는다', () {
      final v = violations(
        scanRoots,
        RegExp(r'\bGestureDetector\s*\('),
        allowlist: tapAllowlist,
      );
      expect(v, isEmpty, reason: 'AppTappable 을 쓸 것:\n${v.join('\n')}');
    });

    test('Material 버튼을 쓰지 않는다', () {
      final v = violations(
        scanRoots,
        RegExp(r'\b(ElevatedButton|OutlinedButton|TextButton|IconButton|ListTile)\s*\('),
      );
      expect(v, isEmpty, reason: 'AppButton/AppIconButton/AppListRow 를 쓸 것:\n${v.join('\n')}');
    });

    test('InkWell 을 직접 쓰지 않는다', () {
      final v = violations(
        scanRoots,
        RegExp(r'\bInkWell\s*\('),
        allowlist: tapAllowlist,
      );
      expect(v, isEmpty, reason: 'AppTappable 을 쓸 것:\n${v.join('\n')}');
    });
  });

  group('아이콘 — spec 4.4', () {
    test('Material Icons(Icons.*) 를 쓰지 않는다', () {
      final v = violations(
        scanRoots,
        RegExp(r'\bIcons\.[a-z_]'),
        // update_dialog / app_snack_bar 는 Phase 6 에서 정리한다.
        allowlist: {
          'lib/core/widgets/update_dialog.dart',
          'lib/core/widgets/app_snack_bar.dart',
          'lib/core/widgets/confirm_dialog.dart',
          'lib/core/widgets/menu_item.dart',
          'lib/core/widgets/tier_avatar.dart',
          'lib/core/widgets/score_card.dart',
          'lib/core/widgets/empty_state.dart',
          'lib/core/widgets/info_chip.dart',
          'lib/core/widgets/stat_widgets.dart',
        },
      );
      expect(v, isEmpty, reason: 'LucideIcons 를 쓸 것:\n${v.join('\n')}');
    });
  });

  group('radius — spec 4.3', () {
    test('BorderRadius.circular 리터럴을 쓰지 않는다 — AppRadius 토큰을 쓴다', () {
      final v = violations(
        scanRoots,
        RegExp(r'BorderRadius\.circular\(\s*[0-9]'),
        allowlist: {'lib/core/theme/app_radius.dart'},
      );
      expect(v, isEmpty, reason: 'AppRadius 를 쓸 것:\n${v.join('\n')}');
    });
  });

  group('진행 상황 측정 — 실패하지 않고 수치만 보고한다', () {
    test('lib/features 의 직접 만든 탭 요소 수를 출력한다', () {
      final v = violations(
        ['lib/features'],
        RegExp(r'\b(GestureDetector|InkWell|IconButton|TextButton|OutlinedButton|ElevatedButton|ListTile)\s*\('),
      );
      // Phase 6 목표는 15 이하. 지금은 측정만 한다.
      // ignore: avoid_print
      print('[guard] lib/features 직접 탭 요소: ${v.length}건 (Phase 6 목표 ≤15)');
      expect(v.length, greaterThanOrEqualTo(0));
    });

    test('lib/features 의 Border.all 수를 출력한다', () {
      final v = violations(['lib/features'], RegExp(r'\bBorder\.all\s*\('));
      // ignore: avoid_print
      print('[guard] lib/features Border.all: ${v.length}건 (Phase 6 목표 0)');
      expect(v.length, greaterThanOrEqualTo(0));
    });

    test('lib/features 의 Color 리터럴 수를 출력한다', () {
      final v = violations(['lib/features'], RegExp(r'Color\(0x[0-9A-Fa-f]{8}\)'));
      // ignore: avoid_print
      print('[guard] lib/features Color 리터럴: ${v.length}건 (Phase 6 목표 0)');
      expect(v.length, greaterThanOrEqualTo(0));
    });
  });
}
```

- [ ] **Step 2: 가드 테스트 실행해 위반을 확인**

Run: `flutter test test/core/design_system_guard_test.dart`
Expected: 일부 FAIL — `lib/core/widgets/`의 기존 위젯(`tier_avatar`, `info_chip`, `empty_state`, `stat_widgets`, `confirm_dialog`, `app_snack_bar`, `update_dialog`, `app_action_sheet`, `user_avatar`, `section_label`, `app_text_field`, `menu_item`, `score_card`)이 `Color(0x…)` 31건, `Border.all`, `fontSize` 리터럴을 쓰고 있다

- [ ] **Step 3: `AppMenuItem`을 `AppTappable` 기반으로 전환** (spec §5.1)

`lib/core/widgets/menu_item.dart`가 `InkWell` 2곳을 직접 쓴다. 액션시트에서 40곳이 쓰는 공용 위젯이므로 탭 반응을 앱 전체와 맞춘다.

`InkWell(onTap: onTap, child: Padding(...))` 두 군데를 아래로 바꾼다.

```dart
AppTappable(
  onTap: onTap,
  minHitSize: 0,
  child: Padding(...),  // 기존 Padding 그대로
)
```

`import 'app_tappable.dart';`를 추가한다. 같은 파일의 `AppColors.error` 2건은 `AppColors.danger`를 가리키므로(Task 1 별칭) 동작이 이미 맞지만, 토큰 이름을 `AppColors.danger`로 직접 바꿔 `@Deprecated` 경고를 없앤다.

`destructive` 항목의 색 적용이 **텍스트 1겹**인지 확인한다 — 배경이나 테두리에 빨강이 있으면 제거한다.

Run: `grep -n 'InkWell\|AppColors.error' lib/core/widgets/menu_item.dart`
Expected: 출력 없음

- [ ] **Step 4: 위반 목록을 보고 나머지 범위를 결정**

실패 메시지의 파일 목록을 확인한다. **두 가지 선택지 중 하나를 고른다.**

**선택지 A (권장):** 위반이 있는 기존 위젯을 지금 정리한다. Phase 2의 범위 안(`lib/core/widgets/`)이고, 이 위젯들은 Phase 3~6에서 계속 쓰이므로 먼저 고치는 게 맞다. 대상:

```bash
grep -rln 'Color(0x\|Border.all\|fontSize: [0-9]\|FontWeight.w800\|FontWeight.w900' lib/core/widgets/
```

각 파일에서 `Color(0x…)` → `AppColors.*`, `fontSize: n` → `AppTextStyles.*`, `Border.all(...)` 제거(배경을 `surface2`로), `w800`/`w900` → `w700`으로 바꾼다. `info_chip.dart` / `stat_widgets.dart` / `section_label.dart`는 Phase 6에서 삭제될 예정이므로 **allowlist에 넣고 건드리지 않는다.**

**선택지 B:** 위반 파일 전부를 allowlist에 넣고 Phase 6으로 미룬다. 가드가 "현재 상태 고정" 역할만 하게 된다.

A를 택한 경우 `tier_avatar.dart`(31건)가 가장 크다. 색을 `AppColors.tierColors`로 바꾸면 Task 2와 일관된다.

- [ ] **Step 5: 가드 테스트 통과 확인**

Run: `flutter test test/core/design_system_guard_test.dart`
Expected: PASS. "진행 상황 측정" 그룹이 `lib/features`의 현재 수치를 출력한다 (탭 요소 약 266건, `Border.all` 85건, Color 리터럴 약 340건)

- [ ] **Step 6: 카탈로그 갱신**

`lib/dev/widget_catalog_screen.dart`에 Phase 1~2의 산출물을 전부 추가한다. 섹션 순서:

1. **토큰** — surface 4단 스와치, text 3단, accent, semantic(danger/dangerSolid/warning/info/live), tier 7색, medal 3색
2. **타이포** — `AppTextStyles.scale` 7개를 각각 라벨과 함께
3. **radius** — 5종 박스
4. **아이콘** — 3종 + hero
5. **AppButton** — 3 size × 5 variant 전부 + loading + disabled + fullWidth + icon
6. **AppIconButton** — 2 size × filled/plain × badge
7. **AppCard** — 4 variant
8. **AppListRow / AppListGroup** — label만 / +subtitle / +value / +trailing / danger / 그룹 3행
9. **StatusDot** — 4 status
10. **StatBlock** — 3 emphasis, 비대칭 배치 예시
11. **AppSectionHeader** — 기본 / micro
12. **DangerZone** — 2개 액션
13. **AppAppBar** — 타이틀만 / 액션 2개 / bottom TabBar

각 섹션은 `AppSectionHeader`로 구분하고 `AppSpacing.section`(32) 간격을 둔다. 카탈로그 자체도 새 위젯만 써서 작성한다 — 카탈로그가 가드 테스트를 통과하는지 확인하는 셈이다.

> `widget_catalog_screen.dart`는 `scanRoots`에 없으므로 가드 테스트 대상이 아니다. 그래도 새 위젯만 쓴다.

- [ ] **Step 7: 카탈로그 시각 확인**

```bash
flutter run
```

앱에서 `/widget-catalog` 라우트로 이동한다 (`AppRoutes.widgetCatalog`).

확인 항목:
- 모든 variant × size가 렌더되고 잘리지 않는다
- 테두리가 하나도 안 보인다
- 빨강이 어느 요소에서도 2겹이 아니다
- 타이포 7단의 크기 차이가 눈에 보인다
- 버튼이 전체폭으로 쌓이지 않는다
- Pretendard가 적용돼 있다

- [ ] **Step 8: `docs/DESIGN_SYSTEM.md` 갱신**

494줄 문서 전체를 Phase 1~2 결과로 갱신한다. 교체할 섹션:

- **§1 Color** — surface 3단+입력, text 3단(textTertiary 제약 명시), accent, semantic(빨강 2토큰 + 1겹 규칙), tier 7색, medal 3색. 폐기 토큰 표
- **§2 Typography** — 7단 표 + 마이그레이션 매핑 + w700 상한 + Pretendard
- **§3 Spacing** — `section`/`block`/`listRow` 추가, `card` 16
- **§4 Radius** — 5종
- **§4.5 Icon (신설)** — 3종 + hero + Lucide 단일화 + stroke 1.6
- **§5 Elevation** — 2종(모달/배너)만
- **§7 Components** — `AppTappable` / `AppButton`(새 스펙) / `AppIconButton` / `AppCard`(새 variant) / `AppListRow` / `AppListGroup` / `StatusDot` / `StatBlock` / `AppSectionHeader` / `DangerZone` / `AppAppBar` 사용 예시. 폐기 위젯 표
- **§9.3 색 사용 금지** — 빨강 1겹 규칙 추가
- **§9.5 (신설) 금지 패턴과 가드 테스트** — `test/core/design_system_guard_test.dart`가 무엇을 막는지, 새 규칙을 추가하려면 어디를 고치는지
- **§11 변경 로그** — 2026-11-25 항목 추가

추가할 §9.6 규칙:

```markdown
### 9.6 탭 가능한 요소

`GestureDetector` / `InkWell`을 직접 쓰지 않는다. 다음 4개 중 하나를 쓴다.

| 쓸 것 | 언제 |
|---|---|
| `AppButton` | 라벨이 있는 버튼 |
| `AppIconButton` | 아이콘만 있는 버튼 |
| `AppListRow` | 리스트 행 |
| `AppTappable` | 위 3개로 안 되는 임의 영역 |

예외는 실제 제스처(드래그·핀치줌·스와이프·더블탭)를 처리하는 경우뿐이다.
현재 허용된 7개 파일은 spec 5.1.1 C 표에 있다.

**전체폭 버튼은 화면당 1개.** `fullWidth`의 기본값은 `false`다.
보조 액션은 `md`(40) 인라인, 3차는 `quiet`.

### 9.7 빨강 사용

한 요소에 빨강은 **한 겹만** 쓴다.

- 허용: 텍스트만 / 좌측 3px 선만 / 6px 점만
- 금지: 틴트 배경 + 테두리 조합, 배경과 텍스트 동시, 아이콘과 텍스트 동시
- 상태 표시는 `StatusDot` (점만 색, 텍스트는 중성)
- 위험 액션은 `DangerZone`에 모으고 `SlideToConfirm`으로 실행
- 면 채움(`dangerSolid`)은 최종 확인 다이얼로그에서만
```

- [ ] **Step 9: 전체 회귀 확인**

```bash
flutter test && flutter analyze
```
Expected: 테스트 전부 PASS, analyze 에러 0

가드 테스트의 수치 출력을 기록해 둔다 — Phase 3~6의 기준선이 된다.

- [ ] **Step 10: 커밋**

```bash
git add test/core/design_system_guard_test.dart lib/dev/widget_catalog_screen.dart lib/core/widgets/ docs/DESIGN_SYSTEM.md
git commit -m "$(cat <<'MSG'
feat(design-system): 가드 테스트 + 카탈로그·문서 갱신 — Phase 2 완료

spec 1 의 수치 목표를 테스트로 자동 측정한다. 테두리, 색 하드코딩,
w800/w900, fontSize 리터럴, GestureDetector 직접 사용, Material 버튼,
Material Icons, radius 리터럴을 소스에서 직접 찾아 막는다. 현재 범위는
lib/core/ 이고 Phase 3~6 에서 lib/features 를 넓힌다.

"진행 상황 측정" 그룹이 lib/features 의 위반 수치를 출력해 Phase 6
목표(탭 요소 ≤15, Border.all 0, Color 리터럴 0) 대비 진척을 보여준다.

widget_catalog_screen 에 토큰 스와치와 신규 위젯 13종의 모든
variant × size × state 를 추가해 시각 검증이 가능하게 한다.

DESIGN_SYSTEM.md 를 Phase 1~2 결과로 갱신한다. 탭 요소 4종 수렴
규칙(9.6)과 빨강 1겹 규칙(9.7)을 새로 넣는다.

Co-Authored-By: Claude Opus 5 <noreply@anthropic.com>
MSG
)"
```

---

## Phase 1~2 완료 기준

전부 통과해야 Phase 3으로 넘어간다.

- [ ] `flutter test` 전부 PASS (기존 13개 + 신규 11개 파일)
- [ ] `flutter analyze` 에러 0
- [ ] `flutter run`으로 앱이 뜨고 5개 탭이 모두 열린다
- [ ] 카탈로그 화면에서 신규 위젯 13종이 전부 렌더된다
- [ ] 45개 화면에 Pretendard가 적용돼 있다
- [ ] 카드·입력 필드에서 테두리가 사라졌다
- [ ] 빨간 요소가 진동하지 않는다
- [ ] 티어 색이 Material 무지개가 아니다
- [ ] 가드 테스트가 `lib/core/`에서 통과한다
- [ ] `docs/DESIGN_SYSTEM.md`가 실제 코드와 일치한다
- [ ] `lib/features`의 기능 변경이 없다 (컴파일 유지용 인자 삭제만)

## 다음 단계

Phase 3(셸: AppBar 40곳 치환 + 바텀네비/FAB)의 구현 계획을 Phase 2 완료 후 별도로 작성한다. 위젯 API가 확정된 뒤여야 치환 작업을 정확히 계획할 수 있다.
