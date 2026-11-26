# UI 리뉴얼 Phase 6 — 잔여 화면 토큰 일괄 정리 Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** `lib/features` 115개 파일에 흩어진 토큰 이탈 1,402곳을 디자인 시스템으로 되돌리고, 그 결과 쓸모없어진 폐기 별칭 10개와 폐기 위젯 4개를 삭제한다.

**Architecture:** 종류별 일괄 치환이다 — 화면 레이아웃은 건드리지 않는다. 판단이 필요 없는 것(폐기 토큰 이름 바꾸기)부터 시작해, 매핑표로 결정이 끝나는 것(아이콘·테두리·Divider), 문맥을 읽어야 하는 것(색·글씨), 동작이 바뀌는 것(탭 요소) 순으로 위험을 키워간다. 마지막에 별칭과 폐기 위젯을 지우고 가드 래칫을 0으로 내린다.

**Tech Stack:** Flutter 3.41.9 / Dart ^3.8.1, `lucide_icons`

**Spec:** `docs/superpowers/specs/2026-11-25-ui-renewal-design.md` (§3 확정된 방향, §4 토큰 설계, §5.1.1 탭 요소 처리, §7 Phase 6, §8 검증)

**선행 Phase 인수인계:** `docs/superpowers/2026-11-26-phase1-2-carryover.md`, `docs/superpowers/2026-11-27-phase3-carryover.md`

---

## 측정된 현재 상태 (2026-11-27, `develop` = `7715a2c`)

```
lib/features   115파일 / 38,034줄
```

| 항목 | 개수 | 종류 |
|---|---|---|
| 폐기 토큰 참조 | 222곳 | 10종 |
| `TextStyle(` 직접 생성 | 504곳 | 크기 18종 |
| `Color(0xFF…)` 하드코딩 | 279곳 | 44종 |
| `GestureDetector`/`InkWell` | 137곳 | — |
| `Icons.*` (Material) | 129곳 | 61종 |
| `Border.all` | 73곳 | — |
| `Divider(` | 58곳 | — |
| **합계** | **1,402곳** | |

영역별 분포 (상위 6개가 84%):

| 영역 | 줄 | 색 | 글씨 | 아이콘 | 테두리 | 탭 | 폐기 | 합 |
|---|---|---|---|---|---|---|---|---|
| `league` | 12,991 | 44 | 171 | 39 | 37 | 37 | 116 | 444 |
| `my_league` | 3,673 | 19 | 95 | 15 | 13 | 14 | 41 | 197 |
| `feed` | 5,800 | 59 | 60 | 25 | 1 | 38 | 7 | 190 |
| `marketplace` | 2,916 | 44 | 29 | 2 | 8 | 13 | 7 | 103 |
| `profile` | 2,496 | 21 | 39 | 12 | 6 | 10 | 20 | 108 |
| `dm` | 1,693 | 44 | 24 | 1 | 2 | 5 | 3 | 79 |
| 나머지 11개 | 8,465 | 48 | 86 | 35 | 6 | 20 | 28 | 223 |

**범위 밖 (Phase 4·5 소유):** `BoxDecoration(` 195곳의 `Container` → `AppCard` 전환은 레이아웃 재구성이므로 화면별 Phase 가 한다. 이 Phase 는 그 `BoxDecoration` 안의 **색과 테두리만** 토큰으로 바꾼다.

---

## Global Constraints

- **색은 `AppColors` 토큰만.** `Color(0xFF…)` 금지, `Colors.white`/`Colors.black`/`Colors.grey` 등 Material 팔레트 직접 사용 금지. 예외는 `Colors.transparent` 하나.
- **글씨는 `AppTextStyles` 토큰만.** `TextStyle(` 직접 생성 금지. 파생은 `.copyWith()` 로만 — 새 `TextStyle` 을 만들면 테마의 Pretendard `fontFamily` 를 잃는다.
- **굵기 상한은 `w700`.** `w800`/`w900` 금지 (토큰 체계에 없다).
- **간격은 `AppSpacing`.** 없으면 8의 배수.
- **아이콘은 `lucide_icons`.** `Icons.*` 금지. 크기는 `AppIconSize` (sm 16 / md 20 / lg 24 / hero 48).
- **테두리 대신 surface 단계.** `Border.all` / `Border(…)` 금지 — `bg`→`surface1`→`surface2`→`surface3` 밝기 차이로 경계를 만든다.
- **빨강은 한 겹.** `danger`(글자) 와 `dangerSolid`(면) 를 겹치지 않는다. 틴트 배경 + 테두리 + 아이콘 + 글자를 쌓지 않는다.
- **탭되는 요소는 `AppTappable` 계열.** `GestureDetector`/`InkWell` 직접 사용은 §5.1.1 의 제스처 예외(드래그·스와이프·더블탭·핀치·롱프레스 전용)에만 허용하고, 그 경우 **왜 예외인지 한 줄 주석**을 단다.
- **기능 동작은 절대 바꾸지 않는다.** 라우팅, provider 읽기/쓰기, 네트워크 호출, 콜백 시점이 전과 동일해야 한다. 이 Phase 는 생김새만 바꾼다.
- **레이아웃 구조를 바꾸지 않는다.** 위젯 트리의 모양(`Column`/`Row`/`Padding` 중첩)은 그대로 두고 값만 토큰으로 바꾼다. 카드화·재배치는 Phase 4·5 다.
- **`flutter analyze` 에 에러 0 · 경고 0.**
- **폐기 토큰 게이트는 줄 단위다** — 추가·수정한 줄에 폐기 토큰이 없어야 한다.
- 커밋 메시지 끝에 `Co-Authored-By: Claude Opus 5 <noreply@anthropic.com>`.
- **push 하지 않는다. merge 하지 않는다.**

---

## 매핑표 — 모든 Task 가 이 표를 따른다

### M1. 폐기 토큰 → 새 이름 (값이 같으므로 화면이 변하지 않는다)

| 구 이름 | 새 이름 | 개수 |
|---|---|---|
| `AppColors.darkTextSub` | `AppColors.textSecondary` | 47 |
| `AppColors.darkSurface2` | `AppColors.surface2` | 36 |
| `AppColors.darkBg` | `AppColors.bg` | 26 |
| `AppColors.darkDivider` | `AppColors.surface3` | 19 |
| `AppColors.liveRed` | `AppColors.live` | 15 |
| `AppColors.darkSurface` | `AppColors.surface1` | 13 |
| `AppColors.darkText` | `AppColors.textPrimary` | 10 |
| `AppColors.neonGreen` | `AppColors.accent` | 6 |
| `AppColors.neonGreenDim` | `AppColors.accentDim` | — |
| `AppColors.borderColor` | **삭제** — 테두리를 없애고 surface 단계로 (M4) | — |
| `AppColors.error` | **문맥 판단** — 글자/아이콘이면 `danger`, 채움이면 `dangerSolid` | 50 |
| `AppTextStyles.caption` | `AppTextStyles.bodySm` | — |
| `AppTextStyles.heading4` | `AppTextStyles.bodyBold` | — |

> `AppColors.error` 만 판단이 필요하다. **글자색·아이콘색이면 `danger`, 버튼/배지의 배경이면 `dangerSolid`.** `showConfirmDialog(confirmColor:)` 에는 `danger` 를 넘긴다 — `confirm_dialog.dart:30` 이 내부에서 `dangerSolid` 로 바꾼다.

### M2. 글씨 — 18종 크기 → 7단 토큰

토큰 실값: `display` 40/w700 · `h1` 28/w700 · `h2` 20/w700 · `h3` 17/w600 · `body` 15/w500 · `bodySm` 13/w500 · `label` 10/w700

| 기존 `fontSize` | 토큰 | 해당 개수 |
|---|---|---|
| 8, 9, 10 | `AppTextStyles.label` | 49 |
| 11, 12, 13 | `AppTextStyles.bodySm` | 265 |
| 14, 15 | `AppTextStyles.body` | 114 |
| 16, 17, 18 | `AppTextStyles.h3` | 24 |
| 19, 20, 22 | `AppTextStyles.h2` | 8 |
| 24, 28, 32 | `AppTextStyles.h1` | 8 |
| 36 이상 | `AppTextStyles.display` | 1 |
| `fontSize` 없음 | 문맥에 맞는 토큰 (대부분 `body`) | 35 |

**굵기는 토큰 기본값을 쓰고, 필요할 때만 `copyWith` 로 올린다:**

| 기존 굵기 | 처리 |
|---|---|
| `w400`, `w500` | 토큰 기본값 그대로 (`copyWith` 하지 않는다) |
| `w600` | `bodySm`/`body` 면 `.copyWith(fontWeight: FontWeight.w600)`, `h3` 면 기본값 |
| `w700` | `.copyWith(fontWeight: FontWeight.w700)` — 단 `label`/`h1`/`h2`/`display` 는 기본값이 w700 이니 생략 |
| `w800`, `w900` | **`w700` 으로 낮춘다** (69곳). 토큰 상한이다 |

**변환 형태:**

```dart
// 전
style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: Color(0xFFAAAAAA)),
// 후
style: AppTextStyles.bodySm.copyWith(
  fontWeight: FontWeight.w700,
  color: AppColors.textSecondary,
),
```

`height`, `letterSpacing`, `fontStyle`, `decoration` 같은 다른 속성이 있으면 `copyWith` 에 **그대로 옮긴다.** 단 `height` 가 토큰 값과 같으면 생략한다 (`body`/`bodySm` 은 1.45, `h2` 는 1.25, `label` 은 1.2).

### M3. 색 44종 → 토큰

**먼저 그 색이 무엇의 색인지 본다.** 같은 `#666666` 도 글자면 `textTertiary`, 선이면 `surface3` 다.

**면(배경)으로 쓰일 때** — `color:`, `backgroundColor:`, `BoxDecoration(color:)`:

| 기존 | 토큰 |
|---|---|
| `#0A0A0A` `#111111` `#141414` | `AppColors.bg` |
| `#1A1A1A` `#1C1C1E` `#1E1E1E` | `AppColors.surface1` |
| `#222222` `#262626` `#2A2A2A` | `AppColors.surface2` |
| `#333333` `#3A3A3C` `#3F3F46` `#444444` | `AppColors.surface3` |

**글자·아이콘으로 쓰일 때** — `color:` 가 `Text`/`Icon`/`TextStyle` 안:

| 기존 | 토큰 |
|---|---|
| `#FAFAFA` `#F8F8F8` `#F5F5F5` `#F4F4F5` `#F2F2F2` `#F0F0F0` `#EEEEEE` | `AppColors.textPrimary` |
| `#DDDDDD` `#DBDBDB` `#CCCCCC` | `AppColors.textPrimary` (강조 글자) |
| `#AAAAAA` `#A1A1AA` `#9A9A9A` | `AppColors.textHint` |
| `#999999` `#8E8E93` `#8E8E8E` `#888888` | `AppColors.textSecondary` |
| `#777777` `#737373` `#71717A` `#666666` | `AppColors.textTertiary` |
| `#555555` | `AppColors.textTertiary` |

**선(구분선)으로 쓰일 때** — `Divider(color:)`, `border:`, 1px `Container`:

| 기존 | 토큰 |
|---|---|
| 어떤 회색이든 | `AppColors.surface3` |

**유채색:**

| 기존 | 토큰 | 비고 |
|---|---|---|
| `#FF0000` `#FF3B30` | 글자면 `danger`, 채움이면 `dangerSolid` | 5 + 1곳 |
| `#FF6B35` `#FF9500` | `AppColors.warning` | 1 + 3곳 |
| `#34C759` | `AppColors.success` (= `accent`) | 3곳 |
| `#0084FF` `#3B82F6` `#4A9ECC` | `AppColors.info` | 1+3+2곳 |
| `#00376B` | `AppColors.info` | 2곳 |

**라이트 모드 분기 안의 색**(`isDark ? X : Y` 의 `Y` 쪽, 밝은 회색 대부분)**도 토큰으로 바꾼다.** 라이트 토큰이 이미 있다 (`app_colors.dart:108-114`):

| 기존 (라이트 쪽) | 토큰 |
|---|---|
| `#FFFFFF` 와 그에 가까운 흰색 — 면 | `AppColors.lightSurface` (`#FFFFFF`) |
| `#FAFAFA` `#F8F8F8` `#F5F5F5` `#F4F4F5` `#F2F2F2` `#F0F0F0` — 면 | `AppColors.lightBg` (`#FBFAF8`) |
| `#EEEEEE` `#DDDDDD` `#DBDBDB` `#CCCCCC` — 선 | `AppColors.lightDivider` (`#E4E4E7`) |
| 검정에 가까운 글자 | `AppColors.lightText` (`#09090B`) |
| 중간 회색 글자 | `AppColors.lightTextSub` (`#71717A`) |

> **판정 기록 (컨트롤러, 선행 스캔).** 계획 초안은 "라이트 분기는 그대로 둔다"였으나 뒤집었다. 테스트가 `Color(0xFF…)` 를 전부 세므로 라이트 쪽을 남기면 래칫이 0이 되지 않고, "다크 분기만 센다"를 구현하려면 중첩 삼항과 변수로 분리된 경우까지 파싱해야 해서 신뢰할 수 없는 검사가 된다. 라이트 토큰이 이미 있으니 바꾸는 쪽이 싸다. 앱은 `ThemeMode.dark` 고정이라 사용자에게 보이지 않으며, Phase 7 이 라이트를 지우기로 하면 토큰 참조를 지우는 편이 하드코딩을 찾아 지우는 것보다 쉽다.

### M4. 테두리 73곳 · Divider 58곳

- **`Border.all(...)` 은 지운다.** 그 요소의 배경을 한 단계 올려 경계를 만든다 — 부모가 `bg` 면 `surface1`, `surface1` 이면 `surface2`.
- 배경을 올릴 수 없는 경우(이미 `surface3`, 또는 투명해야 하는 경우)만 **`surface3` 1px** 로 남긴다. 그 경우 **왜 필요한지 한 줄 주석**을 단다.
- **빨간 테두리는 무조건 지운다** — 빨강 한 겹 규칙. 틴트 배경 + 빨간 테두리 + 빨간 글자는 세 겹이다.
- **`Divider(` 는 `AppColors.surface3` 1px 로 통일한다.** `Divider(color: …, thickness: …, height: …)` 의 색을 토큰으로 바꾸고, `thickness` 가 1이 아니면 1로 내린다. `app_theme.dart` 의 `dividerTheme` 이 이미 `surface3`/1 이므로 **인자를 전부 지우고 `const Divider()` 로 만드는 것이 가장 깔끔하다** — 단 `height`/`indent` 는 레이아웃이므로 유지한다.

### M5. Material 아이콘 61종 → lucide

| Material | lucide | Material | lucide |
|---|---|---|---|
| `camera_alt*` | `camera` | `close*` | `x` |
| `lock_outline` | `lock` | `visibility_outlined` | `eye` |
| `visibility_off_outlined` | `eyeOff` | `videocam` | `video` |
| `replay*` | `rotateCcw` | `forward*` | `cornerUpRight` |
| `email_outlined` | `mail` | `broken_image_outlined` | `imageOff` |
| `location_on*` | `mapPin` | `arrow_forward_ios*` | `chevronRight` |
| `arrow_back*` | `chevronLeft` | `more_vert` | `moreVertical` |
| `more_horiz` | `moreHorizontal` | `share*` | `share2` |
| `delete*` | `trash2` | `edit*` | `pencil` |
| `check*` | `check` | `settings*` | `settings` |
| `search` | `search` | `notifications*` | `bell` |
| `person*` | `user` | `group*` | `users` |
| `calendar*` | `calendar` | `schedule`/`access_time` | `clock` |
| `info*` | `info` | `warning*` | `alertTriangle` |
| `error*` | `alertCircle` | `add*` | `plus` |
| `remove*` | `minus` | `refresh` | `refreshCw` |
| `download*` | `download` | `upload*` | `upload` |
| `image*` | `image` | `photo_library*` | `images` |
| `star*` | `star` | `favorite*` | `heart` |
| `chat*`/`comment*` | `messageCircle` | `send*` | `send` |
| `menu` | `menu` | `filter*` | `filter` |
| `sort` | `arrowUpDown` | `link` | `link` |
| `copy*` | `copy` | `logout` | `logOut` |
| `login` | `logIn` | `home*` | `home` |

표에 없으면 `lucide_icons` 패키지에서 **뜻이 맞는 것**을 찾아 쓰고, 고른 이름과 이유를 보고서에 적는다. `size:` 는 `AppIconSize` 토큰으로 바꾼다 (16/20/24, 가장 가까운 값으로).

### M6. 탭 요소 137곳 — §5.1.1

| 상황 | 처리 |
|---|---|
| `onTap` 만 있는 `GestureDetector`/`InkWell` | `AppTappable(onTap: …, child: …)` |
| 그 자식이 아이콘 하나뿐 | `AppIconButton(icon: …, semanticLabel: …, onTap: …)` |
| 그 자식이 버튼처럼 생긴 박스 + 라벨 | `AppButton(label: …, onPressed: …)` |
| 리스트의 한 줄 | `AppListRow(label: …, onTap: …)` |
| `onPanUpdate`/`onHorizontalDrag*`/`onVerticalDrag*`/`onScaleUpdate`/`onDoubleTap`/`onLongPress` 중 하나라도 있음 | **그대로 둔다** + `// 제스처 예외: <무엇을 하는 제스처인지>` 주석 |
| `behavior: HitTestBehavior.opaque` 만을 위한 래퍼 (onTap 없음) | 그대로 둔다 |

`AppTappable` 시그니처: `AppTappable({Key? key, required Widget child, VoidCallback? onTap, VoidCallback? onLongPress, BorderRadius? radius, bool enabled = true, double minHitSize = 44.0, double pressedScale = 0.98, double disabledOpacity = 0.45})`

`AppIconButton` 시그니처: `AppIconButton({Key? key, required IconData icon, VoidCallback? onTap, required String semanticLabel, AppIconButtonSize size = AppIconButtonSize.md, Color? color, bool filled = false, bool badge = false})`

---

## Review Focus

spec 이 함의하지만 어느 Task 의 테스트도 직접 건드리지 않는, 사용자를 물 가능성이 높은 것들.

1. **글자가 커져서 넘친다.** 11~12px → 13px 가 265곳, 14px → 15px 가 114곳이다. 좁은 칸(배지, 칩, 통계 숫자 옆 단위, 탭 라벨)에서 `overflow` 가 나거나 `…` 로 잘린다. 테스트는 못 잡는다 — **Task 마다 그 영역의 대표 화면을 실기기에 띄워 확인한다** (각 Task 의 마지막 스텝).
2. **굵기가 내려가 강조가 사라진다.** `w800`/`w900` 69곳이 `w700` 이 된다. 원래 그 굵기로만 구분되던 제목·숫자가 주변과 같아 보일 수 있다 — 그 경우 굵기가 아니라 **크기 한 단계 위 토큰**으로 올린다.
3. **테두리를 지웠더니 경계가 사라진다.** `Border.all` 73곳 중 부모와 같은 면 위에 있던 것은 배경을 올려도 구분이 안 된다. 면을 한 단계 더 올리거나 `surface3` hairline 을 남긴다.
4. **탭이 안 먹는다.** `GestureDetector(behavior: opaque)` 를 `AppTappable` 로 바꾸면서 히트 영역이 줄어, 여백을 눌러도 반응하지 않는 요소가 생긴다. `AppTappable` 은 기본 `minHitSize: 44` 와 `HitTestBehavior.opaque` 를 쓰므로 보통 더 넓어지지만, 부모가 크기를 꽉 조이면 그대로다.
5. **별칭을 지웠더니 컴파일이 깨진다.** 폐기 별칭 10개는 `lib/features` 뿐 아니라 `lib/core`·`lib/dev`·`test` 에서도 쓰인다. Task 9 가 지우기 전에 **전체 트리**에서 0건이어야 한다.

---

## File Structure

| 파일 | 책임 | Task |
|---|---|---|
| `lib/features/**` 115파일 | 토큰 이탈 치환 | 1~8 |
| `lib/core/theme/app_colors.dart` | 폐기 별칭 10개 삭제 | 9 |
| `lib/core/theme/app_text_styles.dart` | 폐기 별칭 삭제 | 9 |
| `lib/core/widgets/info_chip.dart` | **파일 삭제** | 9 |
| `lib/core/widgets/section_label.dart` | **파일 삭제** | 9 |
| `lib/core/widgets/stat_widgets.dart` | `StatNumber`/`StatBox` 삭제 | 9 |
| `lib/core/theme/app_theme.dart` | `elevatedButtonTheme` 삭제 | 9 |
| `test/core/design_system_guard_test.dart` | 래칫을 0으로, 규칙 추가 | 9 |
| `docs/DESIGN_SYSTEM.md` | 달성 수치 갱신 | 9 |

---

## Task 1: 폐기 토큰 이름 일괄 교체 (222곳)

**왜:** 판단이 필요 없는 기계적 치환이고 **화면이 전혀 변하지 않는다** (별칭의 값이 새 토큰과 동일하다). 먼저 해두면 이후 Task 들이 폐기 토큰과 마주치지 않고, Task 9 의 별칭 삭제가 가능해진다.

**Files:** `lib/features/**` 중 폐기 토큰을 쓰는 모든 파일
**Test:** `test/features/phase6/deprecated_token_test.dart` (신설)

**Interfaces:**
- Consumes: `AppColors` 의 새 이름들 (`bg`, `surface1`, `surface2`, `surface3`, `textPrimary`, `textSecondary`, `accent`, `accentDim`, `live`, `danger`, `dangerSolid`), `AppTextStyles.bodySm`, `AppTextStyles.bodyBold`
- Produces: `lib/features` 의 폐기 토큰 참조 0건. Task 9 가 이에 의존한다.

- [ ] **Step 1: 현재 개수를 테스트로 고정한다 (래칫)**

`test/features/phase6/deprecated_token_test.dart` 를 만든다.

```dart
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';

/// Phase 6 — lib/features 의 폐기 토큰 참조가 0 이어야 한다.
///
/// 별칭의 값은 새 토큰과 같으므로 이 치환은 화면을 바꾸지 않는다.
/// Task 9 가 별칭 자체를 지우려면 먼저 여기가 0 이어야 한다.
void main() {
  const deprecated = [
    'darkBg',
    'darkSurface2',
    'darkSurface',
    'darkTextSub',
    'darkText',
    'darkDivider',
    'neonGreenDim',
    'neonGreen',
    'liveRed',
    'borderColor',
  ];

  test('lib/features 에 폐기 색 별칭이 없다', () {
    final bad = <String>[];
    for (final f in Directory('lib/features')
        .listSync(recursive: true)
        .whereType<File>()
        .where((f) => f.path.endsWith('.dart'))) {
      final lines = f.readAsLinesSync();
      for (var i = 0; i < lines.length; i++) {
        for (final d in deprecated) {
          if (RegExp('AppColors\\.$d\\b').hasMatch(lines[i])) {
            bad.add('${f.path}:${i + 1} → $d');
          }
        }
      }
    }
    expect(bad, isEmpty,
        reason: '새 이름으로 바꾼다 (값은 동일하다):\n${bad.take(40).join("\n")}');
  });

  test('lib/features 에 폐기 글씨 별칭이 없다', () {
    final bad = <String>[];
    for (final f in Directory('lib/features')
        .listSync(recursive: true)
        .whereType<File>()
        .where((f) => f.path.endsWith('.dart'))) {
      final lines = f.readAsLinesSync();
      for (var i = 0; i < lines.length; i++) {
        if (RegExp(r'AppTextStyles\.(caption|heading4|captionBold|captionSmall|bodySmall|heading[123])\b')
            .hasMatch(lines[i])) {
          bad.add('${f.path}:${i + 1}');
        }
      }
    }
    expect(bad, isEmpty,
        reason: 'caption→bodySm, heading4→bodyBold 등으로 바꾼다:\n'
            '${bad.take(40).join("\n")}');
  });
}
```

- [ ] **Step 2: 실패를 확인한다**

```bash
flutter test test/features/phase6/deprecated_token_test.dart --no-pub
```

예상: 두 테스트 모두 FAIL. 첫 테스트가 약 172곳, 둘째가 나머지를 찍는다. **출력된 목록이 당신의 작업 목록이다.**

- [ ] **Step 3: M1 표대로 치환한다**

영역 하나씩 처리하고, 끝낼 때마다 테스트를 돌려 남은 개수가 줄어드는지 본다. 순서는 적은 것부터: `follow` → `notifications` → `ads` → `units` → `auth` → `upload` → `dm` → `marketplace` → `feed` → `profile` → `my_league` → `league`.

`AppColors.error` 50곳은 **한 곳씩 읽고 판단한다** — 글자·아이콘이면 `danger`, 버튼/배지의 배경이면 `dangerSolid`. `showConfirmDialog(confirmColor:)` 에는 `danger`.

`AppColors.borderColor` 는 M4 를 따른다 — 테두리를 지우고 면 단계로 바꾼다. 지금 당장 처리하기 어려우면 `AppColors.surface3` 로 바꿔두고 Task 4 가 테두리째 없앤다.

- [ ] **Step 4: 테스트 통과를 확인한다**

```bash
flutter test test/features/phase6/deprecated_token_test.dart --no-pub
flutter analyze --no-pub 2>&1 | tail -2
```

예상: 두 테스트 PASS. analyze 에러 0 · 경고 0, 그리고 **info 가 222개 가까이 줄어든다** (`deprecated_member_use_from_same_package` 가 사라진다).

- [ ] **Step 5: 전체 테스트**

```bash
flutter test --no-pub
```

예상: 전부 PASS. 이 Task 는 값이 같은 이름 교체라 어떤 테스트도 깨지면 안 된다. **깨진다면 값이 다른 것을 잘못 매핑한 것이다** — 그 테스트가 무엇을 비교하는지 읽고 고친다.

- [ ] **Step 6: 커밋**

```bash
git add lib/features test/features/phase6
git commit -m "refactor(phase6): 폐기 토큰 참조 222곳을 새 이름으로

별칭의 값이 새 토큰과 동일하므로 화면은 변하지 않는다. Task 9 의
별칭 삭제를 가능하게 하는 선행 작업이다.

darkTextSub→textSecondary 47, darkSurface2→surface2 36,
darkBg→bg 26, darkDivider→surface3 19, liveRed→live 15,
darkSurface→surface1 13, darkText→textPrimary 10, neonGreen→accent 6,
error→danger/dangerSolid 50 (문맥 판단)

Co-Authored-By: Claude Opus 5 <noreply@anthropic.com>"
```

---

## Task 2: Material 아이콘 → lucide (129곳 / 61종)

**왜:** 아이콘 세트가 섞여 있으면 선 굵기와 모서리 처리가 달라 한눈에 조잡해 보인다. 한 사람이 전부 매핑해야 같은 뜻에 같은 아이콘이 간다.

**Files:** `lib/features/**` 중 `Icons.` 를 쓰는 파일 (상위: `league` 39, `feed` 25, `auth` 20, `my_league` 15, `profile` 12, `upload` 12)
**Test:** `test/features/phase6/icon_test.dart` (신설)

**Interfaces:**
- Consumes: `lucide_icons` 패키지, `AppIconSize` (`sm` 16 / `md` 20 / `lg` 24 / `hero` 48)
- Produces: `lib/features` 의 `Icons.*` 0건

- [ ] **Step 1: 실패하는 테스트를 쓴다**

`test/features/phase6/icon_test.dart`:

```dart
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';

/// Phase 6 — Material Icons 를 lucide 로 통일한다.
///
/// 두 세트는 선 굵기와 모서리 처리가 달라 섞이면 한눈에 조잡해 보인다.
void main() {
  test('lib/features 에 Material Icons 가 없다', () {
    final bad = <String>[];
    for (final f in Directory('lib/features')
        .listSync(recursive: true)
        .whereType<File>()
        .where((f) => f.path.endsWith('.dart'))) {
      final lines = f.readAsLinesSync();
      for (var i = 0; i < lines.length; i++) {
        final l = lines[i];
        if (l.trimLeft().startsWith('//')) continue;
        // LucideIcons. 의 'Icons.' 부분이 걸리지 않도록 앞 글자를 막는다.
        for (final m in RegExp(r'(?<![A-Za-z])Icons\.([a-zA-Z_]+)').allMatches(l)) {
          bad.add('${f.path}:${i + 1} → ${m.group(0)}');
        }
      }
    }
    expect(bad, isEmpty,
        reason: 'lucide 로 바꾼다:\n${bad.take(40).join("\n")}');
  });
}
```

- [ ] **Step 2: 실패를 확인한다**

```bash
flutter test test/features/phase6/icon_test.dart --no-pub
```

예상: FAIL, 129곳 목록 출력. **그 목록이 작업 목록이다.**

> `(?<![A-Za-z])` 가 `LucideIcons.` 를 거르는지 먼저 확인한다. 테스트가 lucide 를 잡는다면 정규식이 잘못된 것이다 — 이미 lucide 로 바꾼 파일을 하나 열어 확인하고, 안 걸러진다면 `(?<!Lucide)` 를 더한다.

- [ ] **Step 3: M5 표대로 치환한다**

파일 하나씩. `import 'package:lucide_icons/lucide_icons.dart';` 를 추가하고, `import 'package:flutter/material.dart';` 는 다른 Material 위젯 때문에 보통 그대로 둔다.

`size:` 인자가 있으면 `AppIconSize` 로 바꾼다 — 14~17 → `sm`(16), 18~21 → `md`(20), 22~26 → `lg`(24), 40 이상 → `hero`(48). 그 범위 밖이면 가장 가까운 토큰으로 가고 보고서에 적는다.

표에 없는 아이콘은 `lucide_icons` 에서 뜻이 맞는 것을 고르고 **고른 이름과 이유를 보고서에 적는다.**

- [ ] **Step 4: 테스트와 analyze**

```bash
flutter test test/features/phase6/icon_test.dart --no-pub
flutter analyze --no-pub 2>&1 | tail -2
```

예상: PASS, 에러 0 · 경고 0. **미사용 import 가 생기면 경고로 잡히므로 지운다.**

- [ ] **Step 5: 실기기 확인 — 아이콘이 다 보이는가**

```bash
flutter run -d <device-id> --no-pub
```

피드·리그·프로필·업로드 화면을 열어 **빈 네모(두부)나 엉뚱한 아이콘이 없는지** 본다. lucide 에 없는 이름을 썼으면 컴파일이 안 되므로 빌드가 통과했다면 이름은 맞다 — 확인할 것은 **뜻이 맞는지**다 (예: 카메라 자리에 영상 아이콘이 가지 않았는지).

확인한 화면과 발견한 것을 보고서에 적는다. **확인하지 못한 화면은 "확인함"이라고 적지 않는다.**

- [ ] **Step 6: 전체 테스트 + 커밋**

```bash
flutter test --no-pub
git add lib/features test/features/phase6
git commit -m "refactor(phase6): Material 아이콘 129곳을 lucide 로

61종이 섞여 있어 선 굵기와 모서리가 제각각이었다. size 인자도
AppIconSize 토큰(16/20/24/48)으로 맞췄다.

Co-Authored-By: Claude Opus 5 <noreply@anthropic.com>"
```

---

## Task 3: 색 하드코딩 → 토큰, 1부 — 작은 영역 7개 (약 82곳)

**왜:** 색 치환은 문맥 판단이 필요해 가장 틀리기 쉽다. 작은 영역에서 M3 표를 검증한 뒤 큰 영역으로 간다.

**대상 영역:** `auth`(8) · `upload`(6) · `ranking`(7) · `verification`(9) · `ads`(5) · `notifications`(4) · `report`(7) · `follow`(2) · `units`(0) · `legal`(0) — 합 48곳
추가로 `profile`(21) · `my_league`(19) 도 포함 — **합 88곳**

**Files:** 위 영역의 `Color(0xFF` 를 쓰는 파일
**Test:** `test/features/phase6/color_test.dart` (신설, 래칫 방식)

**Interfaces:**
- Consumes: `AppColors` 전 토큰
- Produces: 위 영역의 하드코딩 색 0건. Task 4 가 같은 테스트의 래칫을 더 내린다.

- [ ] **Step 1: 래칫 테스트를 쓴다**

`test/features/phase6/color_test.dart`:

```dart
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';

/// Phase 6 — 하드코딩 색을 AppColors 토큰으로.
///
/// 영역별로 0 으로 내려가므로 래칫으로 관리한다. 선언된 수보다 많으면
/// 실패하고(새로 들어옴), 적어도 실패한다(선언을 내려야 한다).
///
/// 라이트 모드 분기(`isDark ? X : Y` 의 Y)는 세지 않는다 — 앱은
/// ThemeMode.dark 고정이고 라이트 존폐는 Phase 7 이 정한다.
const ratchet = <String, int>{
  'league': 44,
  'feed': 59,
  'marketplace': 44,
  'dm': 44,
};

void main() {
  test('영역별 하드코딩 색이 선언된 수와 정확히 같다', () {
    final actual = <String, int>{};
    for (final f in Directory('lib/features')
        .listSync(recursive: true)
        .whereType<File>()
        .where((f) => f.path.endsWith('.dart'))) {
      final area = f.uri.pathSegments[2];
      final lines = f.readAsLinesSync();
      var n = 0;
      for (final l in lines) {
        if (l.trimLeft().startsWith('//')) continue;
        n += RegExp(r'Color\(0x[0-9A-Fa-f]{8}\)').allMatches(l).length;
      }
      if (n > 0) actual[area] = (actual[area] ?? 0) + n;
    }

    final problems = <String>[];
    for (final e in actual.entries) {
      final want = ratchet[e.key] ?? 0;
      if (e.value != want) {
        problems.add('${e.key}: 선언 $want, 실제 ${e.value}');
      }
    }
    for (final e in ratchet.entries) {
      if (!actual.containsKey(e.key)) {
        problems.add('${e.key}: 선언 ${e.value}, 실제 0 — 래칫에서 지운다');
      }
    }
    expect(problems, isEmpty,
        reason: '토큰으로 바꾸고 래칫을 내린다:\n${problems.join("\n")}');
  });
}
```

- [ ] **Step 2: 지금 통과하는지 확인한다**

```bash
flutter test test/features/phase6/color_test.dart --no-pub
```

예상: **FAIL** — `profile`(21), `my_league`(19), `auth`(8) 등이 래칫에 없는데 실제로는 존재한다. 출력이 작업 목록이다.

> 래칫에 큰 4개 영역만 적은 것은 의도다. 나머지 영역은 이 Task 에서 0 이 되어야 하므로 선언하지 않는다.

- [ ] **Step 3: M3 표대로 치환한다**

**한 곳씩 읽고 그 색이 무엇의 색인지 먼저 판단한다:**
- `BoxDecoration(color:)` / `Container(color:)` / `backgroundColor:` → 면 표
- `Text`/`Icon`/`TextStyle` 안의 `color:` → 글자 표
- `Divider(color:)` / `border:` / 높이 1인 `Container` → `surface3`
- `isDark ? A : B` 의 **B 쪽(라이트)은 건드리지 않는다**

영역 순서: `follow` → `notifications` → `ads` → `report` → `ranking` → `verification` → `auth` → `upload` → `profile` → `my_league`

각 영역을 끝낼 때마다 테스트를 돌려 그 영역이 목록에서 사라지는지 확인한다.

- [ ] **Step 4: 테스트 + analyze**

```bash
flutter test test/features/phase6/color_test.dart --no-pub
flutter analyze --no-pub 2>&1 | tail -2
```

예상: PASS (래칫에 선언된 4개 영역만 남는다), 에러 0 · 경고 0.

- [ ] **Step 5: 실기기 확인 — 글자가 읽히는가**

프로필·랭킹·알림·업로드 화면을 열어:
- **글자가 배경에 묻히지 않는지** (회색 글자를 너무 어두운 토큰으로 보낸 경우)
- **면이 서로 구분되는지** (카드가 배경에서 떠 보이는지)

보고서에 확인한 화면과 발견한 것을 적는다.

- [ ] **Step 6: 전체 테스트 + 커밋**

```bash
flutter test --no-pub
git add lib/features test/features/phase6
git commit -m "refactor(phase6): 하드코딩 색 88곳을 토큰으로 (작은 영역 + profile/my_league)

44종의 색이 섞여 있었다 — #2A2A2A/#1A1A1A/#1C1C1E 처럼 거의 같은
회색이 여러 개씩. 쓰임(면/글자/선)에 따라 토큰을 골랐다.

라이트 모드 분기의 색은 건드리지 않았다 — 앱은 ThemeMode.dark
고정이고 라이트 존폐는 Phase 7 이 정한다.

남은 하드코딩: league 44, feed 59, marketplace 44, dm 44 (Task 4)

Co-Authored-By: Claude Opus 5 <noreply@anthropic.com>"
```

---

## Task 4: 색 하드코딩 → 토큰, 2부 — 큰 영역 4개 (191곳) + 테두리 73곳 + Divider 58곳

**왜:** 테두리를 없애려면 그 자리의 면 색을 한 단계 올려야 하므로, 색 작업과 같은 Task 에서 하는 것이 맞다. 따로 하면 같은 줄을 두 번 건드린다.

**대상:** `league`(색 44 · 테두리 37) · `feed`(59 · 1) · `marketplace`(44 · 8) · `dm`(44 · 2) + 나머지 영역의 테두리 25곳 + 전체 `Divider(` 58곳

**Files:** 위 4개 영역 + `Border.all`/`Divider(` 를 쓰는 모든 파일
**Test:** `test/features/phase6/color_test.dart` (래칫을 0으로), `test/features/phase6/border_test.dart` (신설)

**Interfaces:**
- Consumes: `AppColors` 전 토큰, `app_theme.dart` 의 `dividerTheme` (`surface3` / 1px)
- Produces: `lib/features` 의 하드코딩 색 0건, `Border.all` 0건. Task 9 의 가드 래칫이 이에 의존한다.

- [ ] **Step 1: 테두리 테스트를 쓴다**

`test/features/phase6/border_test.dart`:

```dart
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';

/// Phase 6 — 테두리 대신 surface 단계로 경계를 만든다.
///
/// 테두리는 요소를 네모 칸에 가두고, 빨간 테두리는 '빨강 한 겹' 규칙을
/// 깬다(틴트 배경 + 테두리 + 글자 = 세 겹).
void main() {
  test('lib/features 에 Border.all 이 없다', () {
    final bad = <String>[];
    for (final f in Directory('lib/features')
        .listSync(recursive: true)
        .whereType<File>()
        .where((f) => f.path.endsWith('.dart'))) {
      final lines = f.readAsLinesSync();
      for (var i = 0; i < lines.length; i++) {
        if (lines[i].trimLeft().startsWith('//')) continue;
        if (lines[i].contains('Border.all')) {
          bad.add('${f.path}:${i + 1}');
        }
      }
    }
    expect(bad, isEmpty,
        reason: '면 단계를 올려 경계를 만든다. 꼭 필요하면 surface3 1px 에 '
            '이유 주석을 단다:\n${bad.take(40).join("\n")}');
  });

  test('Divider 에 색/두께를 직접 지정하지 않는다 — 테마가 준다', () {
    final bad = <String>[];
    for (final f in Directory('lib/features')
        .listSync(recursive: true)
        .whereType<File>()
        .where((f) => f.path.endsWith('.dart'))) {
      final s = f.readAsStringSync();
      for (final m in RegExp(r'Divider\(').allMatches(s)) {
        var depth = 0;
        var end = s.length;
        for (var j = m.end - 1; j < s.length; j++) {
          if (s[j] == '(') depth++;
          if (s[j] == ')') {
            depth--;
            if (depth == 0) {
              end = j + 1;
              break;
            }
          }
        }
        final blk = s.substring(m.start, end);
        for (final k in ['color:', 'thickness:']) {
          if (blk.contains(k)) {
            final line = '\n'.allMatches(s.substring(0, m.start)).length + 1;
            bad.add('${f.path}:$line → $k');
          }
        }
      }
    }
    expect(bad, isEmpty,
        reason: 'app_theme 의 dividerTheme 이 surface3 / 1px 을 공급한다. '
            'height 와 indent 는 레이아웃이므로 남겨도 된다:\n'
            '${bad.take(40).join("\n")}');
  });
}
```

- [ ] **Step 2: 실패를 확인한다**

```bash
flutter test test/features/phase6/border_test.dart --no-pub
```

예상: 두 테스트 모두 FAIL — `Border.all` 73곳, `Divider` 색/두께 지정 다수.

- [ ] **Step 3: 4개 영역의 색을 치환한다**

Task 3 과 같은 판단 규칙(M3). 순서: `dm` → `marketplace` → `feed` → `league`.

`color_test.dart` 의 `ratchet` 에서 끝난 영역을 지워가며 진행한다. 전부 끝나면 `ratchet` 는 `<String, int>{}` 가 된다.

- [ ] **Step 4: 테두리를 없앤다 (M4)**

`Border.all(...)` 을 지우고 그 요소의 배경을 한 단계 올린다. 부모 면을 먼저 확인한다 — 부모가 `bg` 면 자식은 `surface1`, 부모가 `surface1` 이면 자식은 `surface2`.

**빨간 테두리는 무조건 지운다.** `Border.all(color: AppColors.danger…)` 같은 것은 틴트 배경 + 빨간 글자와 겹쳐 세 겹이 된다.

배경을 올릴 수 없는 경우(이미 `surface3` 이거나 투명해야 하는 경우)만 남긴다:

```dart
// 테두리 예외: 이 칩은 투명 배경 위에 떠 있어 면 단계로 경계를 만들 수 없다.
border: Border.all(color: AppColors.surface3),
```

그 경우 테스트의 `bad` 에 걸리므로, **예외 목록을 테스트 안에 상수로 두고 이유를 적는다.** 조용히 빼지 않는다.

- [ ] **Step 5: Divider 를 정리한다**

`Divider(color: …, thickness: …)` 의 `color`/`thickness` 를 지운다. `height`/`indent`/`endIndent` 는 레이아웃이므로 남긴다. 인자가 하나도 안 남으면 `const Divider()` 가 된다.

- [ ] **Step 6: 테스트 + analyze**

```bash
flutter test test/features/phase6/color_test.dart test/features/phase6/border_test.dart --no-pub
flutter analyze --no-pub 2>&1 | tail -2
```

예상: 전부 PASS, 에러 0 · 경고 0.

- [ ] **Step 7: 실기기 확인 — 경계가 보이는가**

리그 목록·리그 상세·대회 관리·피드·중고거래·DM 화면을 열어:
- **카드가 배경에서 떠 보이는지** (테두리를 지웠는데 면도 안 올렸으면 평평해 보인다)
- **빨간 테두리가 사라졌는지**
- **구분선이 너무 밝거나 사라지지 않았는지**

보고서에 확인한 화면과 발견한 것을 적는다.

- [ ] **Step 8: 전체 테스트 + 커밋**

```bash
flutter test --no-pub
git add lib/features test/features/phase6
git commit -m "refactor(phase6): 큰 영역 4개 색 191곳 + 테두리 73곳 + Divider 58곳

테두리를 지우고 면 단계(bg→surface1→surface2→surface3)로 경계를
만든다. 빨간 테두리는 전부 제거 — 틴트 배경 + 테두리 + 빨간 글자가
세 겹이었다.

Divider 는 app_theme 의 dividerTheme(surface3 / 1px)에 위임한다.

lib/features 의 하드코딩 색 279곳 -> 0곳, Border.all 73곳 -> 0곳

Co-Authored-By: Claude Opus 5 <noreply@anthropic.com>"
```

---

## Task 5: 글씨 → 토큰, 1부 — 작은 영역 (약 160곳)

**왜:** 글씨 치환은 **크기가 커지는 변경**이라 넘침 위험이 가장 크다. 작은 영역에서 M2 표와 넘침 양상을 확인한 뒤 큰 영역으로 간다.

**대상 영역:** `profile`(39) · `marketplace`(29) · `upload`(27) · `dm`(24) · `auth`(20) · `verification`(13) · `ranking`(12) · `notifications`(6) · `follow`(4) · `ads`(3) · `legal`(1) — 합 178곳

**Files:** 위 영역의 `TextStyle(` 를 쓰는 파일
**Test:** `test/features/phase6/text_style_test.dart` (신설, 래칫)

**Interfaces:**
- Consumes: `AppTextStyles` 7단 (`display`/`h1`/`h2`/`h3`/`body`/`bodySm`/`label`)
- Produces: 위 영역의 `TextStyle(` 0건

- [ ] **Step 1: 래칫 테스트를 쓴다**

`test/features/phase6/text_style_test.dart`:

```dart
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';

/// Phase 6 — TextStyle 직접 생성을 AppTextStyles 토큰으로.
///
/// 크기가 18종이라 위계가 없었다. 토큰은 7단이고, 새 TextStyle 을
/// 만들면 테마의 Pretendard fontFamily 를 잃으므로 copyWith 로만 파생한다.
const ratchet = <String, int>{
  'league': 171,
  'my_league': 95,
  'feed': 60,
};

void main() {
  test('영역별 TextStyle 직접 생성이 선언된 수와 정확히 같다', () {
    final actual = <String, int>{};
    for (final f in Directory('lib/features')
        .listSync(recursive: true)
        .whereType<File>()
        .where((f) => f.path.endsWith('.dart'))) {
      final area = f.uri.pathSegments[2];
      var n = 0;
      for (final l in f.readAsLinesSync()) {
        if (l.trimLeft().startsWith('//')) continue;
        n += RegExp(r'(?<![A-Za-z])TextStyle\(').allMatches(l).length;
      }
      if (n > 0) actual[area] = (actual[area] ?? 0) + n;
    }

    final problems = <String>[];
    for (final e in actual.entries) {
      final want = ratchet[e.key] ?? 0;
      if (e.value != want) problems.add('${e.key}: 선언 $want, 실제 ${e.value}');
    }
    for (final e in ratchet.entries) {
      if (!actual.containsKey(e.key)) {
        problems.add('${e.key}: 선언 ${e.value}, 실제 0 — 래칫에서 지운다');
      }
    }
    expect(problems, isEmpty,
        reason: 'AppTextStyles 토큰으로 바꾸고 래칫을 내린다:\n'
            '${problems.join("\n")}');
  });

  test('lib/features 에 w800 / w900 이 없다 — 토큰 상한은 w700', () {
    final bad = <String>[];
    for (final f in Directory('lib/features')
        .listSync(recursive: true)
        .whereType<File>()
        .where((f) => f.path.endsWith('.dart'))) {
      final lines = f.readAsLinesSync();
      for (var i = 0; i < lines.length; i++) {
        if (lines[i].trimLeft().startsWith('//')) continue;
        if (RegExp(r'FontWeight\.w[89]00').hasMatch(lines[i])) {
          bad.add('${f.path}:${i + 1}');
        }
      }
    }
    expect(bad, isEmpty,
        reason: 'w700 으로 낮춘다. 더 강조해야 하면 굵기가 아니라 '
            '크기 한 단계 위 토큰을 쓴다:\n${bad.take(40).join("\n")}');
  });
}
```

- [ ] **Step 2: 실패를 확인한다**

```bash
flutter test test/features/phase6/text_style_test.dart --no-pub
```

예상: 두 테스트 모두 FAIL. 첫 테스트가 `profile`·`marketplace` 등 래칫에 없는 영역을, 둘째가 `w800`/`w900` 69곳을 찍는다.

- [ ] **Step 3: M2 표대로 치환한다**

영역 순서: `legal` → `ads` → `follow` → `notifications` → `ranking` → `verification` → `auth` → `dm` → `upload` → `marketplace` → `profile`

**형태:**

```dart
// 전
style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Color(0xFF888888)),
// 후
style: AppTextStyles.bodySm.copyWith(
  fontWeight: FontWeight.w600,
  color: AppColors.textSecondary,
),
```

`const` 는 `copyWith` 때문에 떼야 한다. `height`/`letterSpacing` 이 토큰과 다르면 `copyWith` 에 옮기고, 같으면 생략한다.

- [ ] **Step 4: 테스트 + analyze**

```bash
flutter test test/features/phase6/text_style_test.dart --no-pub
flutter analyze --no-pub 2>&1 | tail -2
```

예상: PASS (래칫의 3개 영역만 남는다), 에러 0 · 경고 0.

- [ ] **Step 5: 실기기 확인 — 글자가 넘치지 않는가**

**이 Task 에서 가장 중요한 스텝이다.** 11~12px → 13px, 14px → 15px 로 커지므로 좁은 칸이 터진다.

프로필·중고거래 목록·중고거래 상세·DM 목록·DM 대화·업로드·로그인·랭킹 화면을 열어:
- **`…` 로 잘린 글자가 새로 생겼는지**
- **노란/검정 줄무늬(`RenderFlex overflowed`)가 뜨는지**
- **배지·칩 안의 글자가 칸을 뚫고 나왔는지**

넘치면 **글씨를 되돌리지 말고** 칸을 늘리거나 `maxLines`/`overflow: TextOverflow.ellipsis` 를 준다. 토큰을 되돌리는 것은 이 Phase 의 목적에 반한다.

`flutter run` 콘솔에 `A RenderFlex overflowed by N pixels` 가 찍히는지도 본다 — 화면에 안 보여도 로그에는 남는다.

보고서에 확인한 화면 목록과 고친 넘침을 적는다.

- [ ] **Step 6: 전체 테스트 + 커밋**

```bash
flutter test --no-pub
git add lib/features test/features/phase6
git commit -m "refactor(phase6): 글씨 178곳을 토큰으로 (작은 영역)

크기가 18종이라 위계가 없었다 — 80%가 11~14px 에 몰려 있어 무엇이
중요한지 보이지 않았다. 7단 토큰으로 모으고 w800/w900 을 w700 으로
낮췄다(토큰 상한).

남은 TextStyle: league 171, my_league 95, feed 60 (Task 6)

Co-Authored-By: Claude Opus 5 <noreply@anthropic.com>"
```

---

## Task 6: 글씨 → 토큰, 2부 — league · my_league · feed (326곳)

**왜:** 가장 큰 세 영역이다. Task 5 에서 M2 표와 넘침 대처가 검증된 뒤에 온다.

**대상:** `league`(171) · `my_league`(95) · `feed`(60)

**Files:** 위 세 영역의 `TextStyle(` 를 쓰는 파일
**Test:** `test/features/phase6/text_style_test.dart` (래칫을 0으로)

**Interfaces:**
- Consumes: `AppTextStyles` 7단
- Produces: `lib/features` 의 `TextStyle(` 0건. Task 9 의 가드가 이에 의존한다.

- [ ] **Step 1: 래칫을 비운다**

`test/features/phase6/text_style_test.dart` 의 `ratchet` 를 빈 맵으로 바꾼다.

```dart
const ratchet = <String, int>{};
```

- [ ] **Step 2: 실패를 확인한다**

```bash
flutter test test/features/phase6/text_style_test.dart --no-pub
```

예상: FAIL — `league: 선언 0, 실제 171` 등 3줄.

- [ ] **Step 3: M2 표대로 치환한다**

순서: `feed` → `my_league` → `league`

`league` 는 12,991줄에 171곳이라 가장 크다. 파일 하나를 끝낼 때마다 테스트를 돌려 숫자가 줄어드는지 확인한다.

- [ ] **Step 4: 테스트 + analyze**

```bash
flutter test test/features/phase6/text_style_test.dart --no-pub
flutter analyze --no-pub 2>&1 | tail -2
```

예상: 두 테스트 PASS, 에러 0 · 경고 0.

- [ ] **Step 5: 실기기 확인 — 넘침과 위계**

리그 목록·리그 상세(4개 탭 전부)·대회 관리·대회 생성(모든 단계)·팀 관리·나의 리그(3개 탭)·피드·댓글 화면을 열어:
- **넘침** (Task 5 Step 5 와 같은 기준)
- **순위표의 숫자가 읽히는지** — `league` 에는 기록·순위 숫자가 많고 원래 `w800`/`w900` 으로 강조돼 있었다. `w700` 으로 내려가며 묻혔으면 **크기 한 단계 위 토큰**으로 올린다.

보고서에 확인한 화면과 조정한 곳을 적는다.

- [ ] **Step 6: 전체 테스트 + 커밋**

```bash
flutter test --no-pub
git add lib/features test/features/phase6
git commit -m "refactor(phase6): 글씨 326곳을 토큰으로 (league/my_league/feed)

lib/features 의 TextStyle 직접 생성 504곳 -> 0곳.
순위·기록 숫자는 w800/w900 대신 크기 토큰으로 강조한다.

Co-Authored-By: Claude Opus 5 <noreply@anthropic.com>"
```

---

## Task 7: 탭 요소 137곳 → `AppTappable` 계열

**왜:** `GestureDetector`/`InkWell` 은 눌림 반응이 없거나 제각각이라 "눌렸는지 모르겠는" 느낌을 만든다. `AppTappable` 은 90ms 눌림 표시 + 0.98 축소 + 44px 최소 히트 영역을 준다.

**대상:** `feed`(38) · `league`(37) · `my_league`(14) · `marketplace`(13) · `profile`(10) · `upload`(8) · `dm`(5) · 나머지(12)

**Files:** `lib/features/**` 중 `GestureDetector(`/`InkWell(` 를 쓰는 파일
**Test:** `test/features/phase6/tappable_test.dart` (신설)

**Interfaces:**
- Consumes: `AppTappable`, `AppIconButton`, `AppButton`, `AppListRow` (Phase 2 에서 만들어짐)
- Produces: `lib/features` 의 raw 탭 요소 0건 (제스처 예외는 주석으로 선언)

- [ ] **Step 1: 테스트를 쓴다 — 제스처 예외를 주석으로 선언하게 한다**

`test/features/phase6/tappable_test.dart`:

```dart
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';

/// Phase 6 — 탭되는 요소는 AppTappable 계열을 거친다.
///
/// raw GestureDetector/InkWell 은 눌림 반응이 없거나 제각각이다.
/// 진짜 제스처(드래그·스와이프·더블탭·핀치·롱프레스)만 예외이고,
/// 그 경우 바로 윗줄에 `// 제스처 예외:` 주석을 단다.
void main() {
  test('raw 탭 요소는 제스처 예외 주석을 달고 있다', () {
    final bad = <String>[];
    for (final f in Directory('lib/features')
        .listSync(recursive: true)
        .whereType<File>()
        .where((f) => f.path.endsWith('.dart'))) {
      final lines = f.readAsLinesSync();
      for (var i = 0; i < lines.length; i++) {
        final l = lines[i];
        if (l.trimLeft().startsWith('//')) continue;
        if (!RegExp(r'(?<![A-Za-z])(GestureDetector|InkWell)\(').hasMatch(l)) {
          continue;
        }
        // 바로 위 3줄 안에 예외 주석이 있으면 통과.
        var excused = false;
        for (var k = i - 1; k >= 0 && k >= i - 3; k--) {
          if (lines[k].contains('제스처 예외:')) {
            excused = true;
            break;
          }
        }
        if (!excused) bad.add('${f.path}:${i + 1}');
      }
    }
    expect(bad, isEmpty,
        reason: 'AppTappable / AppIconButton / AppButton / AppListRow 로 '
            '바꾸거나, 진짜 제스처면 `// 제스처 예외: <무엇>` 주석을 '
            '단다:\n${bad.take(40).join("\n")}');
  });
}
```

- [ ] **Step 2: 실패를 확인한다**

```bash
flutter test test/features/phase6/tappable_test.dart --no-pub
```

예상: FAIL, 137곳 목록.

- [ ] **Step 3: M6 표대로 치환한다**

**한 곳씩 읽고 무엇인지 판단한다.** 아래 콜백 중 하나라도 있으면 제스처 예외다:
`onPanStart/Update/End`, `onHorizontalDragStart/Update/End`, `onVerticalDragStart/Update/End`, `onScaleStart/Update/End`, `onDoubleTap`, `onLongPressStart/MoveUpdate/End`

예외는 그대로 두고 주석을 단다:

```dart
// 제스처 예외: 사진을 좌우로 스와이프해 넘긴다.
GestureDetector(
  onHorizontalDragEnd: ...,
```

`onTap` 만 있으면 바꾼다:

```dart
// 전
GestureDetector(
  behavior: HitTestBehavior.opaque,
  onTap: () => context.push('/user/$id'),
  child: Row(children: [...]),
)
// 후
AppTappable(
  onTap: () => context.push('/user/$id'),
  child: Row(children: [...]),
)
```

`behavior: HitTestBehavior.opaque` 는 `AppTappable` 이 기본으로 쓰므로 지운다.

**`minHitSize` 주의:** `AppTappable` 기본값은 44 라 `ConstrainedBox(minWidth: 44, minHeight: 44)` 로 감싼다. 자식이 이미 44 보다 크면 영향이 없지만, **빽빽한 리스트의 작은 아이콘**은 간격이 벌어질 수 있다. 레이아웃이 깨지면 `minHitSize: 0` 을 넘겨 끄고, **왜 껐는지 주석**을 단다.

`InkWell` 의 `borderRadius:` 는 `AppTappable` 의 `radius:` 로 옮긴다.

- [ ] **Step 4: 테스트 + analyze**

```bash
flutter test test/features/phase6/tappable_test.dart --no-pub
flutter analyze --no-pub 2>&1 | tail -2
```

예상: PASS, 에러 0 · 경고 0.

- [ ] **Step 5: 실기기 확인 — 다 눌리는가**

**이 Task 에서 가장 중요한 스텝이다.** 치환한 요소를 실제로 눌러본다.

피드(게시물·좋아요·댓글·프로필 이동)·리그 목록(카드)·리그 상세(순위 행·팀)·중고거래(상품 카드)·DM(대화 목록)·프로필(통계·앨범) 에서:
- **눌러서 반응하는지** (콜백이 실행되는지 — 화면이 바뀌는지)
- **눌림 표시가 보이는지** (살짝 어두워지며 축소)
- **여백을 눌러도 반응하는지** (히트 영역)
- **레이아웃이 벌어지지 않았는지** (`minHitSize` 44 때문에)
- **스와이프·핀치 같은 제스처가 여전히 되는지** (예외로 남긴 것들)

보고서에 눌러본 요소 목록과 발견한 것을 적는다. **누르지 못한 것은 "확인함"이라고 적지 않는다.**

- [ ] **Step 6: 전체 테스트 + 커밋**

```bash
flutter test --no-pub
git add lib/features test/features/phase6
git commit -m "refactor(phase6): 탭 요소 137곳을 AppTappable 계열로

raw GestureDetector/InkWell 은 눌림 반응이 없거나 제각각이었다.
AppTappable 이 90ms 눌림 표시 + 0.98 축소 + 44px 최소 히트 영역을 준다.

진짜 제스처(드래그·스와이프·더블탭·핀치)는 예외로 남기고 왜 예외인지
주석을 달았다. 테스트가 주석 없는 raw 탭 요소를 잡는다.

Co-Authored-By: Claude Opus 5 <noreply@anthropic.com>"
```

---

## Task 8: 폐기 위젯 4개 호출부 치환 (22곳)

**왜:** `InfoChip`·`SectionLabel`·`StatNumber`·`StatBox` 는 Phase 2 의 `AppSectionHeader`·`StatBlock`·`StatusDot` 로 대체됐다. 호출부를 옮겨야 Task 9 가 파일을 지울 수 있다.

**대상:** `InfoChip` 2곳 · `SectionLabel` 6곳 · `StatNumber` 6곳 · `StatBox` 8곳

**Files:** 위 위젯을 쓰는 `lib/features/**` 파일
**Test:** `test/features/phase6/obsolete_widget_test.dart` (신설)

**Interfaces:**
- Consumes: `AppSectionHeader({required String title, String? value, bool micro = false})`, `StatBlock`, `StatusDot`
- Produces: `lib/features` 에서 폐기 위젯 참조 0건. Task 9 가 파일을 지운다.

- [ ] **Step 1: 실제 시그니처를 확인한다**

```bash
grep -n "class AppSectionHeader" -A 20 lib/core/widgets/app_section_header.dart
grep -n "class StatBlock" -A 25 lib/core/widgets/stat_block.dart
grep -n "class InfoChip" -A 15 lib/core/widgets/info_chip.dart
grep -n "class SectionLabel" -A 15 lib/core/widgets/section_label.dart
grep -n "class StatNumber\|class StatBox" -A 18 lib/core/widgets/stat_widgets.dart
```

**읽은 시그니처를 보고서에 적는다.** 아래 치환은 이 시그니처에 맞춰 조정한다.

- [ ] **Step 2: 테스트를 쓴다**

`test/features/phase6/obsolete_widget_test.dart`:

```dart
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';

/// Phase 6 — Phase 2 에서 대체된 위젯의 호출부를 옮긴다.
void main() {
  const obsolete = ['InfoChip', 'SectionLabel', 'StatNumber', 'StatBox'];

  test('lib/features 에 폐기 위젯 참조가 없다', () {
    final bad = <String>[];
    for (final f in Directory('lib/features')
        .listSync(recursive: true)
        .whereType<File>()
        .where((f) => f.path.endsWith('.dart'))) {
      final lines = f.readAsLinesSync();
      for (var i = 0; i < lines.length; i++) {
        if (lines[i].trimLeft().startsWith('//')) continue;
        for (final w in obsolete) {
          if (RegExp('\\b$w\\b').hasMatch(lines[i])) {
            bad.add('${f.path}:${i + 1} → $w');
          }
        }
      }
    }
    expect(bad, isEmpty,
        reason: 'AppSectionHeader / StatBlock / StatusDot 로 옮긴다:\n'
            '${bad.join("\n")}');
  });
}
```

- [ ] **Step 3: 실패를 확인한다**

```bash
flutter test test/features/phase6/obsolete_widget_test.dart --no-pub
```

예상: FAIL, 22곳 목록 (import 줄 포함).

- [ ] **Step 4: 호출부를 옮긴다**

- `SectionLabel(...)` → `AppSectionHeader(title: ..., micro: true)`
- `StatNumber(...)` / `StatBox(...)` → `StatBlock(...)`
- `InfoChip(...)` → 그 자리에서 `Container` + `AppTextStyles.label` 로 풀거나, 상태 표시면 `StatusDot`

**원래 보이던 모양과 값이 유지되어야 한다.** 숫자·라벨·단위가 빠지면 안 된다. 치환한 각 곳의 전/후를 보고서에 적는다.

쓰지 않게 된 `import` 를 지운다.

- [ ] **Step 5: 테스트 + analyze**

```bash
flutter test test/features/phase6/obsolete_widget_test.dart --no-pub
flutter analyze --no-pub 2>&1 | tail -2
```

예상: PASS, 에러 0 · 경고 0.

- [ ] **Step 6: 실기기 확인**

치환한 22곳이 있는 화면을 열어 **숫자와 라벨이 전과 같은 값을 보여주는지** 확인한다. 보고서에 적는다.

- [ ] **Step 7: 전체 테스트 + 커밋**

```bash
flutter test --no-pub
git add lib/features test/features/phase6
git commit -m "refactor(phase6): 폐기 위젯 4개 호출부 22곳을 Phase 2 위젯으로

InfoChip/SectionLabel/StatNumber/StatBox -> AppSectionHeader/StatBlock/
StatusDot. Task 9 가 파일을 지울 수 있게 하는 선행 작업이다.

Co-Authored-By: Claude Opus 5 <noreply@anthropic.com>"
```

---

## Task 9: 별칭·폐기 위젯 삭제 + 가드 래칫 0 + 문서

**왜:** Phase 1 이 `@Deprecated` 로 남겨둔 다리를 걷어낸다. 여기까지 와야 "구 토큰으로 되돌아갈 길"이 없어진다.

**Files:**
- Modify: `lib/core/theme/app_colors.dart` (별칭 10개 삭제)
- Modify: `lib/core/theme/app_text_styles.dart` (별칭 삭제)
- Modify: `lib/core/theme/app_theme.dart` (`elevatedButtonTheme` 삭제)
- Delete: `lib/core/widgets/info_chip.dart`, `lib/core/widgets/section_label.dart`
- Modify: `lib/core/widgets/stat_widgets.dart` (`StatNumber`/`StatBox` 삭제)
- Modify: `test/core/design_system_guard_test.dart`
- Modify: `docs/DESIGN_SYSTEM.md`
- Modify: `analysis_options.yaml`

**Interfaces:**
- Consumes: Task 1~8 의 결과 (`lib/features` 에 폐기 참조 0건)
- Produces: 없음

- [ ] **Step 1: 전체 트리에서 0건인지 먼저 확인한다**

```bash
grep -rn "AppColors\.\(darkBg\|darkSurface2\|darkSurface\|darkTextSub\|darkText\|darkDivider\|neonGreenDim\|neonGreen\|liveRed\|borderColor\)\b" lib/ test/ --include='*.dart' | grep -v "app_colors.dart"
grep -rn "AppTextStyles\.\(caption\|heading4\|captionBold\|captionSmall\|bodySmall\|heading1\|heading2\|heading3\)\b" lib/ test/ --include='*.dart' | grep -v "app_text_styles.dart"
grep -rn "\bInfoChip\b\|\bSectionLabel\b\|\bStatNumber\b\|\bStatBox\b" lib/ test/ --include='*.dart'
```

**`lib/features` 밖(= `lib/core`, `lib/dev`, `test`)에도 남아 있을 수 있다.** 나오면 전부 바꾼 뒤 진행한다. 별칭 자체를 검증하던 테스트가 있으면 그 테스트를 지운다 — 검증 대상이 사라지므로.

- [ ] **Step 2: 별칭과 위젯을 지운다**

`app_colors.dart` 의 `@Deprecated` 10개와 그 아래 선언을 지운다. `app_text_styles.dart` 의 폐기 별칭도 지운다.

```bash
git rm lib/core/widgets/info_chip.dart lib/core/widgets/section_label.dart
```

`stat_widgets.dart` 에서 `StatNumber`/`StatBox` 클래스를 지운다. 파일에 다른 것이 안 남으면 파일째 지운다.

`app_theme.dart` 의 `elevatedButtonTheme` 블록을 지운다 (`AppButton` 이 대체했다).

- [ ] **Step 3: 린트를 끈다**

`analysis_options.yaml` 에서 `deprecated_member_use_from_same_package: true` 줄과 그 위 주석을 지운다. **더 이상 감시할 폐기 토큰이 없다.**

- [ ] **Step 4: 가드 래칫을 0으로 내린다**

`test/core/design_system_guard_test.dart` 의 `scanRoots` 에 `'lib/features'` 를 추가하고, 래칫에서 0 이 된 항목을 지운다.

**`splash_screen.dart` 의 `color-literal: 4` / `font-size-literal: 2` 는 이 Phase 의 대상이다** — `lib/core/presentation` 이므로 Task 3~6 의 `lib/features` 범위 밖이었다. 여기서 함께 정리하고 래칫에서 지운다. M3·M2 표를 그대로 적용한다.

`feed_screen.dart` 의 `raw-appbar: 1` 은 **Phase 4 소유이므로 남긴다.**

- [ ] **Step 5: 테스트 + analyze**

```bash
flutter test --no-pub
flutter analyze --no-pub 2>&1 | tail -3
```

예상: 전부 PASS. **analyze 가 486 → 60 내외로 줄어든다** (폐기 토큰 info 가 사라지고 Riverpod `*Ref` 53곳만 남는다). 에러 0 · 경고 0.

- [ ] **Step 6: 수치 목표를 측정한다**

```bash
echo "TextStyle(      : $(grep -rn '(?<![A-Za-z])TextStyle(' lib/features --include='*.dart' -P | wc -l)"
echo "Color(0xFF      : $(grep -rn 'Color(0xFF' lib/features --include='*.dart' | wc -l)"
echo "Icons.          : $(grep -rnP '(?<![A-Za-z])Icons\.' lib/features --include='*.dart' | wc -l)"
echo "Border.all      : $(grep -rn 'Border.all' lib/features --include='*.dart' | wc -l)"
echo "raw 탭 요소     : $(grep -rnP '(?<![A-Za-z])(GestureDetector|InkWell)\(' lib/features --include='*.dart' | wc -l)"
echo "폐기 토큰       : $(grep -rnE 'AppColors\.(darkBg|darkSurface2|darkSurface|darkTextSub|darkText|darkDivider|neonGreen|liveRed|borderColor)\b' lib/features --include='*.dart' | wc -l)"
```

예상: 폐기 토큰 0, `Color(0xFF` 0, `Border.all` 0, `Icons.` 0, `TextStyle(` 0. raw 탭 요소는 제스처 예외만 남는다.

- [ ] **Step 7: 문서를 갱신한다**

`docs/DESIGN_SYSTEM.md` 에서:
1. §9.5 가드 절에 `lib/features` 가 이제 스캔 범위라는 것과, 래칫에 남은 것(`feed_screen.dart` 의 `raw-appbar: 1`, Phase 4 소유)을 적는다.
2. 폐기 별칭 목록을 지우고 "Phase 6 에서 제거됨"이라고 한 줄 남긴다.
3. 달성 수치를 적는다 (Step 6 의 실측).

- [ ] **Step 8: 커밋**

```bash
git add -A
git commit -m "chore(phase6): 폐기 별칭·위젯 삭제, 가드를 lib/features 로 확장

Phase 1 이 @Deprecated 로 남겨둔 다리를 걷어낸다. 이제 구 토큰으로
되돌아갈 길이 없다.

- AppColors 별칭 10개, AppTextStyles 별칭 삭제
- InfoChip / SectionLabel / StatNumber / StatBox 삭제
- app_theme 의 elevatedButtonTheme 삭제 (AppButton 이 대체)
- deprecated_member_use_from_same_package 린트 해제 (감시 대상 소멸)
- 가드 scanRoots 에 lib/features 추가, 래칫 0으로
- splash_screen 의 하드코딩 6곳 정리 (Phase 3 에서 선언해둔 부채)

달성: 하드코딩 색 279->0, TextStyle 504->0, Material 아이콘 129->0,
Border.all 73->0, 폐기 토큰 222->0

Co-Authored-By: Claude Opus 5 <noreply@anthropic.com>"
```

---

## 자기 검토

**1. spec 커버리지.** spec §7 Phase 6 은 다섯 가지를 요구한다 — ① `Color(0xFF…)`/`Border.all`/`Divider`/Material Icons 정리(Task 2·3·4), ② 탭 요소 266건 처리(Task 7, 실측 137건), ③ `@Deprecated` 토큰과 `elevatedButtonTheme` 제거(Task 9), ④ 폐기 위젯 파일째 삭제(Task 8·9), ⑤ 게이트 — §1 수치 목표 달성 + analyze 경고 0 + 폐기 위젯 import 0건(Task 9 Step 5·6). 전부 Task 가 있다.

spec 이 적은 수치와 실측이 다른 항목은 실측을 쓴다: `Color(0xFF…)` 372→**279**, `Border.all` 85→**73**, `Divider` 46→**58**, Material Icons 150→**129**, 탭 요소 266→**137**. Phase 3 이 일부를 이미 정리했고(상단바 영역), 괄호 균형 파싱으로 다시 세었기 때문이다.

spec 이 명시하지 않았으나 추가한 것: **`TextStyle(` 504곳 → 토큰**. spec §4.2 가 타이포 7단을 정의하고 §2 가 "80%가 11~14px"을 문제로 지적했는데, 직접 생성한 `TextStyle` 은 테마를 우회하므로 Phase 1 의 토큰이 닿지 않는다. 이 Phase 가 아니면 닿을 곳이 없다.

**2. 플레이스홀더 점검.** "적절히" 류 문구 없음. 매핑은 M1~M6 여섯 개 표에 값 단위로 적었고, 판단이 필요한 세 곳(`AppColors.error` 의 글자/채움, 색의 면/글자/선, 탭 요소의 제스처 여부)은 **무엇을 보고 어떻게 고를지**를 규칙으로 적었다.

**3. 타입 일관성.** Task 1 이 만드는 "폐기 토큰 0" 상태를 Task 9 가 소비한다. Task 8 이 만드는 "폐기 위젯 참조 0" 을 Task 9 가 소비한다. Task 3 이 만드는 `color_test.dart` 의 `ratchet` 를 Task 4 가 비운다. Task 5 가 만드는 `text_style_test.dart` 의 `ratchet` 를 Task 6 이 비운다. 테스트 파일 경로와 상수 이름이 양쪽에서 일치한다.

**4. Review Focus.** 5개 항목 각각에 대응이 있다 — 글자 넘침(Task 5·6 의 실기기 스텝), 굵기 하락(Task 6 Step 5 의 "크기 토큰으로 올린다"), 테두리 제거 후 경계 소실(Task 4 Step 7), 탭 히트 영역(Task 7 Step 5), 별칭 삭제 시 컴파일(Task 9 Step 1 의 전체 트리 확인).

**5. 위험 순서 검산.** 판단 불필요(Task 1) → 표로 결정(Task 2) → 문맥 판단·시각 변화(Task 3·4) → 크기 변화·넘침 위험(Task 5·6) → 동작 변화(Task 7) → 구조 변화(Task 8) → 되돌릴 수 없는 삭제(Task 9). 각 Task 가 앞 Task 의 결과 위에 서고, 뒤 Task 가 앞을 다시 건드리지 않는다.

**6. 범위에서 뺀 것.** `BoxDecoration(` 195곳의 `Container` → `AppCard` 전환은 **넣지 않았다.** spec §7 Phase 6 의 목록에 없고, 카드화는 레이아웃 재구성이라 화면별 Phase(4·5)의 일이다. 이 Phase 는 그 `BoxDecoration` 안의 색과 테두리만 토큰으로 바꾼다.
