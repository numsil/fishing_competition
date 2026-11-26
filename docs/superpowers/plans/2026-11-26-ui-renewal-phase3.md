# UI 리뉴얼 Phase 3 — 셸 Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** 앱의 껍데기 — 바텀 네비·중앙 FAB·AppBar 38곳·TabBar 6곳 — 를 Phase 1~2에서 만든 토큰과 공용 위젯으로 전환해, 모든 화면이 같은 상단·하단을 쓰게 만든다.

**Architecture:** 셸은 모든 화면이 공유하므로 가장 먼저 바꾼다. `AppAppBar`는 Phase 2에서 이미 만들어졌고 치환 표까지 문서화되어 있으니, 이 Phase는 **호출부를 그 표에 맞추는 작업**이 본체다. 예외는 두 가지뿐이다 — `leading`이 닫기(X)인 2곳은 `AppAppBar`에 `leadingIcon`을 추가해 흡수하고(Task 1), `main_screen.dart`는 치환이 아니라 재작성한다(Task 2).

**Tech Stack:** Flutter 3.41.9 / Dart ^3.8.1, go_router, Riverpod, `lucide_icons`

**Spec:** `docs/superpowers/specs/2026-11-25-ui-renewal-design.md` (§3 확정된 방향, §5 컴포넌트 설계, §7 Phase 3, §8 검증)

**선행 Phase 인수인계:** `docs/superpowers/2026-11-26-phase1-2-carryover.md`

---

## Global Constraints

spec과 `CLAUDE.md`에서 그대로 옮긴다. 모든 Task의 요구사항에 암묵적으로 포함된다.

- **색은 `AppColors` 토큰만.** `Color(0xFF…)` 하드코딩 금지, `Colors.white` / `Colors.black` 직접 사용 금지. 예외는 `Colors.transparent` 하나.
- **글씨는 `AppTextStyles` 토큰만.** `TextStyle(fontSize: …)` 직접 생성 금지. 파생은 `.copyWith()` 로만 한다 — 새 `TextStyle` 을 만들면 테마의 `fontFamily`(Pretendard)를 잃는다.
- **간격은 `AppSpacing` 토큰.** 없으면 8의 배수.
- **아이콘은 `lucide_icons`.** `Icons.*`(Material Icons) 신규 사용 금지. 크기는 `AppIconSize` 토큰(16 / 20 / 24, hero 48).
- **테두리 대신 surface 단계.** `Border.all` / `Border(top:…)` 신규 사용 금지 — `surface1`→`surface2`→`surface3` 단계 차이로 경계를 만든다. 꼭 필요한 hairline만 `surface3` 1px.
- **빨강은 한 겹.** `danger`(글자) 와 `dangerSolid`(면) 를 섞지 않는다. 틴트 배경 + 테두리 + 아이콘 + 글자를 겹치지 않는다.
- **탭되는 요소는 `AppTappable` 계열을 거친다.** `GestureDetector` / `InkWell` 직접 사용은 §5.1.1의 제스처 예외(드래그, 스와이프, 더블탭, 핀치)에만 허용한다.
- **기능 동작은 절대 바꾸지 않는다.** 라우팅 경로, provider 읽기/쓰기, 네트워크 호출, 콜백 시점이 전과 동일해야 한다. 이 Phase는 생김새만 바꾼다.
- **`flutter analyze` 에 에러 0.** info 는 늘어나도 된다 (`deprecated_member_use_from_same_package` 가 켜져 있다).
- **폐기 토큰 게이트는 "줄" 단위다** — 자기가 **추가하거나 고쳐 쓴 줄**에 폐기 토큰이 없어야 하고, **재작성한 코드 안에 있던 것**은 대응표대로 바꾼다. **파일 전체를 마이그레이션하지는 않는다.**

  > **계획 수정 (Task 3 실행 중 발견).** 원래 이 줄은 "건드린 파일의 폐기 토큰 경고 0" 이었다. 실측하면 Task 3 이 여는 7개 파일에만 경고가 111곳(`units_unit_screen` 35, `my_league_screen` 27, `league_manage_screen` 21 …) 있는데, Task 3 이 실제로 하는 일은 `TabBar` 인자 몇 줄을 지우는 것뿐이다. 파일 전체 마이그레이션을 요구하면 Task 3 하나가 Task 4+5 를 합친 것보다 커지고, 그 파일들은 어차피 Phase 4·5·6 에서 화면째 재작성된다. 같은 이유가 Task 4·5·6 에도 적용된다.
- **커밋 메시지 끝에** `Co-Authored-By: Claude Opus 5 <noreply@anthropic.com>` 를 붙인다.
- **push 하지 않는다.** 사용자가 명시적으로 요청할 때만.

### 폐기 토큰 대응표

이 Phase가 건드리는 파일에서 만나면 즉시 바꾼다. 값은 이미 같으므로 **이름만 교체하면 되고 화면은 변하지 않는다.**

| 구 이름 | 새 이름 |
|---|---|
| `AppColors.darkBg` | `AppColors.bg` |
| `AppColors.darkSurface` | `AppColors.surface1` |
| `AppColors.darkSurface2` | `AppColors.surface2` |
| `AppColors.darkText` | `AppColors.textPrimary` |
| `AppColors.darkTextSub` | `AppColors.textSecondary` |
| `AppColors.darkDivider` | `AppColors.surface3` |
| `AppColors.neonGreen` | `AppColors.accent` |
| `AppColors.error` | `AppColors.danger`(글자) / `AppColors.dangerSolid`(면) |
| `AppColors.liveRed` | `AppColors.live` |
| `AppTextStyles.caption` | `AppTextStyles.bodySm` |
| `AppTextStyles.heading4` | `AppTextStyles.bodyBold` |

`AppColors.error` 만 판단이 필요하다 — **글자/아이콘 색이면 `danger`, 버튼이나 배지의 채움이면 `dangerSolid`.** `showConfirmDialog(confirmColor: …)` 에는 `danger` 를 넘긴다 (`ConfirmDialog` 가 내부에서 `dangerSolid` 로 변환한다 — `confirm_dialog.dart:30`).

---

## Review Focus

spec이 함의하지만 어느 Task의 테스트도 직접 건드리지 않는, 사용자를 물 가능성이 높은 것들. 각 줄의 테스트는 해당 코드를 소유한 Task에 넣었다.

1. **뒤로가기가 두 개 생긴다.** `AppAppBar` 는 `canPop` 이면 뒤로가기를 **자동으로** 그린다. 기존 `leading: IconButton(chevronLeft)` 를 지우지 않고 `AppAppBar` 로 감싸면 화살표가 두 개 나온다 — 16곳이 이 위험에 걸려 있다. → Task 4·5의 "leading 제거 확인" 스텝과 Task 7의 grep 게이트.
2. **루트 화면에 뒤로가기가 생긴다.** 반대 방향. 탭 루트(피드/리그/랭킹/프로필)는 `canPop` 이 false 라 안전하지만, `go_router` 의 중첩 셸에서 루트가 push 로 쌓이면 뒤로가기가 나타난다. → Task 4에 `showBack: false` 를 명시해야 하는 화면 목록을 박고, Task 7이 탭 루트 4곳을 실제로 띄워 확인한다.
3. **AppBar 높이가 바뀌어 본문이 밀린다.** 기본 `AppBar` 는 56, `AppAppBar` 는 52다. `bottom: TabBar` 가 붙은 3곳은 전체 높이가 바뀌므로 `TabBarView` 가 잘릴 수 있다. → Task 6이 세 화면 각각의 `preferredSize` 를 테스트로 고정한다.
4. **중앙 FAB 를 눌러도 반응이 없다.** `_Tab` 과 FAB 를 `AppTappable` 로 바꾸면서 `behavior: HitTestBehavior.opaque` 에 해당하는 `minHitSize` 를 놓치면, 아이콘 여백이 탭을 먹지 않아 "가끔 안 눌리는" 버튼이 된다. → Task 2가 네비 5개 영역 각각의 탭 히트를 좌표로 검증한다.
5. **뒤로가기 2번 누르면 앱이 종료된다 / 안 된다.** `main_screen` 의 `PopScope` 는 탭 인덱스에 따라 피드로 보내거나 종료 다이얼로그를 띄운다. 재작성 중 `canPop: false` 나 `onPopInvokedWithResult` 를 건드리면 안드로이드 뒤로가기가 깨진다. → Task 2가 두 분기를 테스트로 고정한다.

---

## File Structure

| 파일 | 책임 | Task |
|---|---|---|
| `lib/core/widgets/app_app_bar.dart` | `leadingIcon` / `leadingSemanticLabel` 추가 | 1 |
| `test/core/widgets/app_app_bar_test.dart` | 위 동작 테스트 추가 | 1 |
| `lib/core/presentation/screens/main_screen.dart` | 바텀 네비 + FAB 재작성 | 2 |
| `lib/core/presentation/widgets/app_bottom_nav.dart` | **신설** — 네비바를 `main_screen` 에서 분리 | 2 |
| `test/core/presentation/app_bottom_nav_test.dart` | **신설** — 네비 탭·FAB 테스트 | 2 |
| `test/core/presentation/main_screen_pop_test.dart` | **신설** — `PopScope` 2분기 테스트 | 2 |
| 화면 6개 (TabBar 로컬 오버라이드) | 오버라이드 삭제 → 테마 위임 | 3 |
| 화면 20곳 (문자열 타이틀) | `AppBar` → `AppAppBar` | 4 |
| 화면 15곳 (액션·커스텀 타이틀·닫기) | `AppBar` → `AppAppBar` | 5 |
| 화면 3곳 (`bottom: TabBar`) | `AppBar` → `AppAppBar` | 6 |
| `test/core/design_system_guard_test.dart` | 래칫에 Phase 3 규칙·파일 반영 | 7 |
| `docs/DESIGN_SYSTEM.md` | `AppAppBar.leadingIcon`, 바텀 네비 규칙 | 7 |
| `lib/dev/widget_catalog_screen.dart` | 바텀 네비 데모 추가 | 7 |

---

## Task 1: AppAppBar — leading 아이콘 교체 지원

**왜:** `leading` 이 닫기(X)인 AppBar가 2곳 있다 (`league_catch_screen.dart:149`, `personal_catch_screen.dart:206`). 둘 다 "조과 입력" 흐름이라 뒤로가기가 아니라 **닫기**가 맞다. 현재 `AppAppBar` 는 `chevronLeft` 로 고정이라 이 2곳을 흡수할 수 없다.

**Files:**
- Modify: `lib/core/widgets/app_app_bar.dart`
- Test: `test/core/widgets/app_app_bar_test.dart`

**Interfaces:**
- Consumes: `AppIconButton({Key? key, required IconData icon, VoidCallback? onTap, required String semanticLabel, AppIconButtonSize size, Color? color, bool filled, bool badge})`
- Produces: `AppAppBar` 에 두 필드가 추가된다.
  - `final IconData leadingIcon;` — 기본값 `LucideIcons.chevronLeft`
  - `final String leadingSemanticLabel;` — 기본값 `'뒤로'`
  - 기존 `showBack` / `onBack` 의미는 그대로다. Task 5가 이 둘을 쓴다.

- [ ] **Step 1: 실패하는 테스트를 쓴다**

`test/core/widgets/app_app_bar_test.dart` 의 `group('뒤로가기', …)` 블록 **끝**(`});` 직전)에 추가한다. `wrapPushed` / `action` 헬퍼는 파일 상단에 이미 있다.

```dart
    testWidgets('leadingIcon 을 넘기면 그 아이콘을 그린다 — 닫기 흐름용', (tester) async {
      await tester.pumpWidget(wrapPushed(const AppAppBar(
        title: '조과 등록',
        leadingIcon: LucideIcons.x,
        leadingSemanticLabel: '닫기',
      )));
      await tester.pumpAndSettle();

      final btn = tester.widget<AppIconButton>(
        find.byKey(const Key('app-app-bar-back')),
      );
      expect(btn.icon, LucideIcons.x);
      expect(btn.semanticLabel, '닫기');
    });

    testWidgets('leadingIcon 기본값은 chevronLeft 이고 라벨은 뒤로 다', (tester) async {
      await tester.pumpWidget(wrapPushed(const AppAppBar(title: '상세')));
      await tester.pumpAndSettle();

      final btn = tester.widget<AppIconButton>(
        find.byKey(const Key('app-app-bar-back')),
      );
      expect(btn.icon, LucideIcons.chevronLeft);
      expect(btn.semanticLabel, '뒤로');
    });

    testWidgets('leadingIcon 을 줘도 showBack false 면 그리지 않는다', (tester) async {
      await tester.pumpWidget(wrapPushed(const AppAppBar(
        title: '조과 등록',
        leadingIcon: LucideIcons.x,
        showBack: false,
      )));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('app-app-bar-back')), findsNothing);
    });

    testWidgets('onBack 을 주면 기본 maybePop 대신 그걸 부른다 — 닫기 2곳이 의존', (tester) async {
      var tapped = 0;
      await tester.pumpWidget(wrapPushed(AppAppBar(
        title: '조과 등록',
        leadingIcon: LucideIcons.x,
        onBack: () => tapped++,
      )));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('app-app-bar-back')));
      await tester.pumpAndSettle();
      expect(tapped, 1);
      // 콜백이 pop 을 대신했으므로 화면이 그대로 남아 있다.
      expect(find.text('조과 등록'), findsOneWidget);
    });
```

- [ ] **Step 2: 실패를 확인한다**

```bash
flutter test test/core/widgets/app_app_bar_test.dart --no-pub
```

예상: 컴파일 에러 — `No named parameter with the name 'leadingIcon'`.

- [ ] **Step 3: 필드를 추가한다**

`lib/core/widgets/app_app_bar.dart` 의 생성자에 두 줄을 추가한다. `bottom` 다음에 넣는다.

```dart
  const AppAppBar({
    super.key,
    this.title,
    this.titleWidget,
    this.actions = const [],
    this.showBack = true,
    this.onBack,
    this.bottom,
    this.leadingIcon = LucideIcons.chevronLeft,
    this.leadingSemanticLabel = '뒤로',
  });
```

필드 선언은 `bottom` 선언 다음에 넣는다.

```dart
  /// leading 버튼의 아이콘. 기본은 뒤로가기.
  ///
  /// 닫기 흐름(조과 등록처럼 뒤로가 아니라 취소인 화면)에서는
  /// `LucideIcons.x` 를 넘긴다. [showBack] 이 false 면 무시된다.
  final IconData leadingIcon;

  /// leading 버튼의 스크린리더 라벨. [leadingIcon] 을 바꾸면 같이 바꾼다.
  final String leadingSemanticLabel;
```

- [ ] **Step 4: build 에서 쓰게 한다**

`build` 안의 `leading:` 블록에서 하드코딩된 두 값을 필드로 바꾼다.

```dart
      leading: showBackButton
          ? Padding(
              padding: const EdgeInsets.only(left: AppSpacing.md),
              child: AppIconButton(
                key: const Key('app-app-bar-back'),
                icon: leadingIcon,
                semanticLabel: leadingSemanticLabel,
                color: AppColors.textPrimary,
                onTap: onBack ?? () => Navigator.of(context).maybePop(),
              ),
            )
          : null,
```

- [ ] **Step 5: 치환 표 문서를 갱신한다**

`app_app_bar.dart` 상단 dartdoc 의 치환 표에서 `leading` 행을 아래로 바꾼다.

```dart
/// | `leading: BackButton / automaticallyImplyLeading` | 자동. 숨기려면 `showBack: false` |
/// | `leading: IconButton(chevronLeft)` (중복 뒤로가기) | **삭제한다.** 자동으로 그려진다 |
/// | `leading: IconButton(close)` (닫기 흐름)  | `leadingIcon: LucideIcons.x` + `leadingSemanticLabel: '닫기'` |
```

- [ ] **Step 6: 테스트 통과를 확인한다**

```bash
flutter test test/core/widgets/app_app_bar_test.dart --no-pub
flutter analyze --no-pub lib/core/widgets/app_app_bar.dart
```

예상: 전부 PASS, analyze `No issues found!`.

- [ ] **Step 7: 커밋**

```bash
git add lib/core/widgets/app_app_bar.dart test/core/widgets/app_app_bar_test.dart
git commit -m "feat(app-app-bar): leadingIcon 추가 — 닫기 흐름 2곳을 흡수

조과 등록 화면 2곳(league_catch_screen, personal_catch_screen)의
leading 은 뒤로가기가 아니라 닫기(X)다. chevronLeft 고정이던 leading
아이콘을 파라미터로 열어 AppAppBar 가 이 둘도 받을 수 있게 한다.

showBack 과 onBack 의 의미는 그대로다.

Co-Authored-By: Claude Opus 5 <noreply@anthropic.com>"
```

---

## Task 2: main_screen — 바텀 네비·FAB 재작성

**왜:** `main_screen.dart` 는 셸의 심장인데 하드코딩이 가장 심하다. 실측: `Color(0xFF…)` 5개(`555555`, `AAAAAA`, `111111`, `252525`, `E0E0E0`), 폐기 토큰 2개(`error`, `neonGreen`), `Border(top:)` 1개, `TextStyle(fontSize: 10)` 1개, raw `GestureDetector` 2개, Material Icons 8개. FAB 에는 spec §3이 없애라고 한 네온 글로우(`boxShadow` alpha 0.5, blur 10, spread 1)가 남아 있다.

**Files:**
- Create: `lib/core/presentation/widgets/app_bottom_nav.dart`
- Modify: `lib/core/presentation/screens/main_screen.dart`
- Test: `test/core/presentation/app_bottom_nav_test.dart` (신설)
- Test: `test/core/presentation/main_screen_pop_test.dart` (신설)

**Interfaces:**
- Consumes:
  - `AppTappable({Key? key, required Widget child, VoidCallback? onTap, VoidCallback? onLongPress, BorderRadius? radius, bool enabled, double minHitSize, double pressedScale, double disabledOpacity})`
  - `AppColors.bg / surface1 / surface3 / accent / textSecondary / danger`
  - `AppTextStyles.label` (10px 대문자 마이크로 라벨), `AppIconSize.lg`(24)
  - `AppSpacing`
- Produces:
  - `AppBottomNav({required int activeIndex, required void Function(int index) onTabTap, required VoidCallback onCenterTap})` — 높이는 스스로 계산한다.
  - `AppBottomNav.navBarHeight = 60.0`, `AppBottomNav.fabSize = 68.0`, `AppBottomNav.fabOffsetFromBottom = 8.0` (static const). `main_screen` 이 본문 하단 패딩 계산에 쓴다.
  - 탭 키: `Key('bottom-nav-tab-0')` ~ `Key('bottom-nav-tab-4')`, 중앙 버튼 `Key('bottom-nav-center')`.
  - **인덱스 규약:** 0 홈, 1 리그, 3 랭킹, 4 프로필. **2는 중앙 FAB 자리라 탭으로 만들지 않는다** — `onTabTap` 에 2가 들어오는 일은 없다.

- [ ] **Step 1: 실패하는 네비 테스트를 쓴다**

`test/core/presentation/app_bottom_nav_test.dart` 를 새로 만든다.

```dart
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fishing_competition/core/presentation/widgets/app_bottom_nav.dart';
import 'package:fishing_competition/core/theme/app_colors.dart';
import 'package:fishing_competition/core/theme/app_text_styles.dart';
import 'package:fishing_competition/core/theme/app_theme.dart';
import 'package:fishing_competition/core/widgets/app_tappable.dart';

Widget wrap({
  int activeIndex = 0,
  void Function(int)? onTabTap,
  VoidCallback? onCenterTap,
}) =>
    MaterialApp(
      theme: AppTheme.darkTheme,
      home: Scaffold(
        body: Align(
          alignment: Alignment.bottomCenter,
          child: AppBottomNav(
            activeIndex: activeIndex,
            onTabTap: onTabTap ?? (_) {},
            onCenterTap: onCenterTap ?? () {},
          ),
        ),
      ),
    );

void main() {
  group('탭 4개 + 중앙 버튼', () {
    testWidgets('탭 0·1·3·4 와 중앙 버튼이 그려진다 — 2는 FAB 자리라 없다', (tester) async {
      await tester.pumpWidget(wrap());

      for (final i in [0, 1, 3, 4]) {
        expect(find.byKey(Key('bottom-nav-tab-$i')), findsOneWidget,
            reason: '탭 $i 가 없다');
      }
      expect(find.byKey(const Key('bottom-nav-tab-2')), findsNothing);
      expect(find.byKey(const Key('bottom-nav-center')), findsOneWidget);
    });

    testWidgets('탭을 누르면 그 인덱스로 콜백이 온다', (tester) async {
      final taps = <int>[];
      await tester.pumpWidget(wrap(onTabTap: taps.add));

      for (final i in [0, 1, 3, 4]) {
        await tester.tap(find.byKey(Key('bottom-nav-tab-$i')));
        await tester.pump();
      }
      expect(taps, [0, 1, 3, 4]);
    });

    testWidgets('중앙 버튼은 onCenterTap 을 부른다 — onTabTap 이 아니다', (tester) async {
      var center = 0;
      final taps = <int>[];
      await tester.pumpWidget(
          wrap(onTabTap: taps.add, onCenterTap: () => center++));

      await tester.tap(find.byKey(const Key('bottom-nav-center')));
      await tester.pump();

      expect(center, 1);
      expect(taps, isEmpty);
    });
  });

  group('탭 영역 — 아이콘 여백도 눌린다', () {
    testWidgets('탭의 히트 영역이 48 이상이다 — 아이콘만 눌리면 안 된다', (tester) async {
      await tester.pumpWidget(wrap());

      for (final i in [0, 1, 3, 4]) {
        final size = tester.getSize(find.byKey(Key('bottom-nav-tab-$i')));
        expect(size.height, greaterThanOrEqualTo(48.0),
            reason: '탭 $i 높이가 ${size.height} 다');
        expect(size.width, greaterThanOrEqualTo(48.0),
            reason: '탭 $i 너비가 ${size.width} 다');
      }
    });

    testWidgets('탭 네 귀퉁이를 눌러도 콜백이 온다 — opaque 히트', (tester) async {
      final taps = <int>[];
      await tester.pumpWidget(wrap(onTabTap: taps.add));

      final r = tester.getRect(find.byKey(const Key('bottom-nav-tab-0')));
      // 경계에서 1px 안쪽 네 모서리
      for (final p in [
        Offset(r.left + 1, r.top + 1),
        Offset(r.right - 1, r.top + 1),
        Offset(r.left + 1, r.bottom - 1),
        Offset(r.right - 1, r.bottom - 1),
      ]) {
        await tester.tapAt(p);
        await tester.pump();
      }
      expect(taps, [0, 0, 0, 0]);
    });
  });

  group('활성 표시', () {
    testWidgets('활성 탭만 accent 색이다', (tester) async {
      await tester.pumpWidget(wrap(activeIndex: 1));

      Color iconColorOf(int i) => tester
          .widget<Icon>(find.descendant(
            of: find.byKey(Key('bottom-nav-tab-$i')),
            matching: find.byType(Icon),
          ))
          .color!;

      expect(iconColorOf(1), AppColors.accent);
      for (final i in [0, 3, 4]) {
        expect(iconColorOf(i), isNot(AppColors.accent), reason: '탭 $i');
      }
    });

    testWidgets('비활성 탭은 textSecondary 다 — 하드코딩 회색이 아니다', (tester) async {
      await tester.pumpWidget(wrap(activeIndex: 1));

      final c = tester
          .widget<Icon>(find.descendant(
            of: find.byKey(const Key('bottom-nav-tab-0')),
            matching: find.byType(Icon),
          ))
          .color;
      expect(c, AppColors.textSecondary);
    });
  });

  group('토큰 — 하드코딩이 남아 있지 않다', () {
    testWidgets('라벨이 AppTextStyles.label 의 크기·굵기를 쓴다', (tester) async {
      await tester.pumpWidget(wrap());

      final t = tester.widget<Text>(find.descendant(
        of: find.byKey(const Key('bottom-nav-tab-0')),
        matching: find.byType(Text),
      ));
      expect(t.style!.fontSize, AppTextStyles.label.fontSize);
      expect(t.style!.fontWeight, AppTextStyles.label.fontWeight);
    });

    testWidgets('라벨 자간을 0 으로 눌렀다 — 한글이 벌어지면 안 된다', (tester) async {
      await tester.pumpWidget(wrap());

      final t = tester.widget<Text>(find.descendant(
        of: find.byKey(const Key('bottom-nav-tab-0')),
        matching: find.byType(Text),
      ));
      // label 토큰은 대문자 마이크로 라벨용이라 0.9 를 품고 있다.
      expect(AppTextStyles.label.letterSpacing, 0.9,
          reason: '토큰이 바뀌었다면 이 테스트의 전제를 다시 본다');
      expect(t.style!.letterSpacing, 0);
    });

    testWidgets('네비바 면이 surface1 이다', (tester) async {
      await tester.pumpWidget(wrap());

      final box = tester.widget<Container>(
        find.byKey(const Key('bottom-nav-bar-surface')),
      );
      expect((box.decoration as BoxDecoration).color, AppColors.surface1);
    });

    testWidgets('중앙 버튼에 glow 가 없다 — boxShadow 를 쓰지 않는다', (tester) async {
      await tester.pumpWidget(wrap());

      final containers = tester
          .widgetList<Container>(find.descendant(
            of: find.byKey(const Key('bottom-nav-center')),
            matching: find.byType(Container),
          ))
          .toList();
      for (final c in containers) {
        final d = c.decoration;
        if (d is BoxDecoration) {
          expect(d.boxShadow, anyOf(isNull, isEmpty),
              reason: 'FAB 에 glow 가 남아 있다');
        }
      }
    });
  });

  group('탭·중앙 버튼이 AppTappable 을 쓴다', () {
    testWidgets('raw GestureDetector 를 직접 쓰지 않는다', (tester) async {
      await tester.pumpWidget(wrap());

      // 탭 4개 + 중앙 1개 = 5개가 AppTappable 이어야 한다.
      expect(find.byType(AppTappable), findsNWidgets(5));
    });
  });
}
```

- [ ] **Step 2: 실패를 확인한다**

```bash
flutter test test/core/presentation/app_bottom_nav_test.dart --no-pub
```

예상: `Error: Couldn't resolve the package 'app_bottom_nav.dart'` — 파일이 없다.

- [ ] **Step 3: AppBottomNav 를 만든다**

`lib/core/presentation/widgets/app_bottom_nav.dart` 를 새로 만든다.

```dart
import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../theme/app_colors.dart';
import '../../theme/app_icon_size.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_text_styles.dart';
import '../../widgets/app_tappable.dart';

/// 앱 전역 바텀 네비게이션.
///
/// `main_screen.dart` 가 248줄 중 150줄을 이 UI 에 쓰고 있어서 분리했다.
/// 라우팅은 하지 않는다 — 인덱스를 콜백으로 올려보내기만 한다.
///
/// ## 인덱스 규약
///
/// `0` 홈 · `1` 리그 · **`2` 는 중앙 버튼 자리라 탭이 없다** · `3` 랭킹 · `4` 프로필.
/// 중앙 버튼은 [onCenterTap] 으로 따로 나간다.
class AppBottomNav extends StatelessWidget {
  const AppBottomNav({
    super.key,
    required this.activeIndex,
    required this.onTabTap,
    required this.onCenterTap,
  });

  /// 현재 활성 탭. 2가 들어오면 어떤 탭도 활성이 아니다.
  final int activeIndex;

  /// 0 / 1 / 3 / 4 중 하나가 온다.
  final void Function(int index) onTabTap;

  /// 중앙 원형 버튼.
  final VoidCallback onCenterTap;

  /// 네비바 자체 높이 (세이프에어리어 제외).
  static const double navBarHeight = 60;

  /// 중앙 원형 버튼의 지름.
  static const double fabSize = 68;

  /// 중앙 버튼이 세이프에어리어 위로 떠 있는 거리.
  static const double fabOffsetFromBottom = 8;

  /// 본문이 비워야 하는 하단 높이. `main_screen` 이 쓴다.
  static double reservedHeight(BuildContext context) =>
      navBarHeight + MediaQuery.of(context).padding.bottom;

  @override
  Widget build(BuildContext context) {
    final bottomPad = MediaQuery.of(context).padding.bottom;
    final totalNavH = navBarHeight + bottomPad;

    return SizedBox(
      height: totalNavH + fabSize,
      child: Stack(
        clipBehavior: Clip.none,
        alignment: Alignment.bottomCenter,
        children: [
          Positioned(
            bottom: 0,
            left: 0,
            right: 0,
            child: Container(
              key: const Key('bottom-nav-bar-surface'),
              height: totalNavH,
              // 테두리 대신 면 단계로 bg 와 구분한다 — Border(top:) 를 쓰지 않는다.
              decoration: const BoxDecoration(color: AppColors.surface1),
              child: Padding(
                padding: EdgeInsets.only(bottom: bottomPad),
                child: SizedBox(
                  height: navBarHeight,
                  child: Row(
                    children: [
                      _NavTab(
                        index: 0,
                        icon: LucideIcons.home,
                        label: '홈',
                        active: activeIndex == 0,
                        onTap: onTabTap,
                      ),
                      _NavTab(
                        index: 1,
                        icon: LucideIcons.compass,
                        label: '리그',
                        active: activeIndex == 1,
                        onTap: onTabTap,
                      ),
                      // 중앙 버튼 자리. 탭이 아니므로 키를 주지 않는다.
                      const Expanded(child: SizedBox()),
                      _NavTab(
                        index: 3,
                        icon: LucideIcons.barChart2,
                        label: '랭킹',
                        active: activeIndex == 3,
                        onTap: onTabTap,
                      ),
                      _NavTab(
                        index: 4,
                        icon: LucideIcons.user,
                        label: '프로필',
                        active: activeIndex == 4,
                        onTap: onTabTap,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          Positioned(
            bottom: bottomPad + fabOffsetFromBottom,
            child: AppTappable(
              key: const Key('bottom-nav-center'),
              onTap: onCenterTap,
              radius: BorderRadius.circular(fabSize / 2),
              child: SizedBox(
                width: fabSize,
                height: fabSize,
                // glow 없음 — spec §3 에서 네온 그림자를 제거했다.
                child: ClipOval(
                  child: Image.asset(
                    'assets/images/nak_icon.png',
                    width: fabSize,
                    height: fabSize,
                    fit: BoxFit.cover,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _NavTab extends StatelessWidget {
  const _NavTab({
    required this.index,
    required this.icon,
    required this.label,
    required this.active,
    required this.onTap,
  });

  final int index;
  final IconData icon;
  final String label;
  final bool active;
  final void Function(int) onTap;

  @override
  Widget build(BuildContext context) {
    final color = active ? AppColors.accent : AppColors.textSecondary;

    return Expanded(
      child: AppTappable(
        key: Key('bottom-nav-tab-$index'),
        onTap: () => onTap(index),
        // 탭 전체가 눌려야 한다. 아이콘 여백이 탭을 먹지 않으면
        // "가끔 안 눌리는" 네비가 된다.
        minHitSize: 48,
        child: SizedBox.expand(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, color: color, size: AppIconSize.lg),
              const SizedBox(height: AppSpacing.xs),
              Text(
                label,
                // label 은 대문자 마이크로 라벨용이라 letterSpacing 0.9 를
                // 품고 있다. 한글 라벨(홈/리그/랭킹/프로필)에서는 자간이
                // 벌어져 보이므로 0 으로 눌러 쓴다. 크기(10)와 굵기(w700)는
                // 그대로 둔다.
                style: AppTextStyles.label
                    .copyWith(color: color, letterSpacing: 0),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
```

> **구현자 주의.** 아래 토큰 이름은 계획 작성 시점에 실제 파일에서 확인했다 — 그대로 쓰면 된다.
> `AppIconSize.lg = 24`, `AppSpacing.xs = 4`, `AppSpacing.xxs = 2`,
> `AppTextStyles.label = fontSize 10 / w700 / letterSpacing 0.9 / height 1.2`.
>
> 확인이 필요한 것은 하나다: `AppTappable` 의 `minHitSize` 가 `ConstrainedBox`
> 최소 크기로 동작하는지 `app_tappable.dart` 를 읽어 확인한다. `Expanded` +
> `SizedBox.expand` 조합에서 테스트의 48 기대가 깨지면, 부모가 주는 높이(60)가
> 이미 48을 넘으므로 `minHitSize` 없이도 통과해야 한다 — 그 경우 `minHitSize` 를
> 빼지 말고 그대로 둔다(세로가 더 작은 기기에서의 하한이다).

- [ ] **Step 4: 네비 테스트 통과를 확인한다**

```bash
flutter test test/core/presentation/app_bottom_nav_test.dart --no-pub
```

예상: 전부 PASS.

- [ ] **Step 5: PopScope 분기 테스트를 쓴다**

`test/core/presentation/main_screen_pop_test.dart` 를 새로 만든다. `main_screen` 은 `go_router` 에 의존하므로 라우터를 만들어 띄운다.

```dart
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:fishing_competition/core/presentation/screens/main_screen.dart';
import 'package:fishing_competition/core/presentation/widgets/app_bottom_nav.dart';
import 'package:fishing_competition/core/router/app_router.dart';
import 'package:fishing_competition/core/theme/app_theme.dart';

/// MainScreen 을 셸로 쓰는 최소 라우터. 실제 화면 대신 플레이스홀더를 꽂아
/// 네비·PopScope 만 검증한다.
GoRouter _router(String initial) => GoRouter(
      initialLocation: initial,
      routes: [
        ShellRoute(
          builder: (_, __, child) => MainScreen(child: child),
          routes: [
            for (final p in [
              AppRoutes.feed,
              AppRoutes.league,
              AppRoutes.myLeague,
              AppRoutes.ranking,
              AppRoutes.profile,
            ])
              GoRoute(
                path: p,
                builder: (_, __) => Center(child: Text('화면 $p')),
              ),
          ],
        ),
      ],
    );

Future<void> pumpAt(WidgetTester tester, String path) async {
  await tester.pumpWidget(ProviderScope(
    child: MaterialApp.router(
      theme: AppTheme.darkTheme,
      routerConfig: _router(path),
    ),
  ));
  await tester.pumpAndSettle();
}

void main() {
  group('활성 탭 계산', () {
    testWidgets('경로마다 올바른 탭이 활성이다', (tester) async {
      for (final (path, expected) in [
        (AppRoutes.feed, 0),
        (AppRoutes.league, 1),
        (AppRoutes.ranking, 3),
        (AppRoutes.profile, 4),
      ]) {
        await pumpAt(tester, path);
        final nav = tester.widget<AppBottomNav>(find.byType(AppBottomNav));
        expect(nav.activeIndex, expected, reason: '$path');
      }
    });
  });

  group('안드로이드 뒤로가기', () {
    testWidgets('피드가 아니면 뒤로가기가 피드로 보낸다 — 앱이 닫히지 않는다',
        (tester) async {
      await pumpAt(tester, AppRoutes.ranking);
      expect(find.text('화면 ${AppRoutes.ranking}'), findsOneWidget);

      // 시스템 뒤로가기
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();

      expect(find.text('화면 ${AppRoutes.feed}'), findsOneWidget);
    });

    testWidgets('피드에서 뒤로가기는 종료 다이얼로그를 띄운다', (tester) async {
      await pumpAt(tester, AppRoutes.feed);

      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();

      expect(find.text('앱 종료'), findsOneWidget);
      expect(find.text('종료'), findsOneWidget);
    });
  });

  group('본문이 네비에 가려지지 않는다', () {
    testWidgets('본문 하단이 네비 예약 높이만큼 비어 있다', (tester) async {
      await pumpAt(tester, AppRoutes.feed);

      final screen = tester.getRect(find.byType(MainScreen));
      final navTop =
          tester.getRect(find.byKey(const Key('bottom-nav-bar-surface'))).top;
      final bodyBottom = tester.getRect(find.text('화면 ${AppRoutes.feed}')).bottom;

      expect(bodyBottom, lessThanOrEqualTo(navTop),
          reason: '본문이 네비바 아래로 내려갔다');
      expect(navTop, lessThan(screen.bottom));
    });
  });
}
```

> **구현자 주의:** `tester.binding.handlePopRoute()` 가 이 Flutter 버전에서 `PopScope` 를 타지 않으면, `Navigator.maybePop` 대신 `WidgetsBinding.instance.handlePopRoute()` 를 쓰거나 `find.byType(PopScope)` 로 위젯을 잡아 `onPopInvokedWithResult!(false, null)` 를 직접 호출한다. **분기 두 개를 검증한다는 요구는 바꾸지 않는다** — 호출 방법만 바꾼다. `AppRoutes` 의 상수 이름이 다르면 `lib/core/router/app_router.dart` 의 실제 이름을 쓴다.

- [ ] **Step 6: 실패를 확인한다**

```bash
flutter test test/core/presentation/main_screen_pop_test.dart --no-pub
```

예상: `AppBottomNav` 를 못 찾아서 실패 — `main_screen` 이 아직 안 바뀌었다.

- [ ] **Step 7: main_screen 을 재작성한다**

`lib/core/presentation/screens/main_screen.dart` 전체를 아래로 바꾼다.

```dart
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../router/app_router.dart';
import '../../theme/app_colors.dart';
import '../../widgets/confirm_dialog.dart';
import '../../../features/feed/presentation/providers/feed_tab_provider.dart';
import '../widgets/app_bottom_nav.dart';

class MainScreen extends ConsumerWidget {
  const MainScreen({super.key, required this.child});
  final Widget child;

  int _tabIndex(BuildContext context) {
    final path = GoRouterState.of(context).uri.path;
    if (path.startsWith(AppRoutes.feed)) return 0;
    if (path.startsWith(AppRoutes.league)) return 1;
    if (path.startsWith(AppRoutes.myLeague)) return 2;
    if (path.startsWith(AppRoutes.ranking)) return 3;
    if (path.startsWith(AppRoutes.profile)) return 4;
    return 0;
  }

  /// 홈 탭은 두 번째 탭부터 하위 탭(피드 ↔ 중고거래) 토글로 동작한다.
  /// 이 동작은 Phase 3 이전과 동일하게 유지한다.
  void _onTabTap(BuildContext context, WidgetRef ref, int idx, int target) {
    switch (target) {
      case 0:
        if (idx == 0) {
          final cur = ref.read(feedSubTabProvider);
          ref.read(feedSubTabProvider.notifier).state = cur == 0 ? 1 : 0;
        } else {
          ref.read(feedSubTabProvider.notifier).state = 0;
          context.go(AppRoutes.feed);
        }
      case 1:
        context.go(AppRoutes.league);
      case 3:
        context.go(AppRoutes.ranking);
      case 4:
        context.go(AppRoutes.profile);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final idx = _tabIndex(context);

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        if (idx != 0) {
          context.go(AppRoutes.feed);
          return;
        }
        final shouldExit = await showConfirmDialog(
          context,
          title: '앱 종료',
          content: '앱을 종료하시겠습니까?',
          confirmText: '종료',
          confirmColor: AppColors.danger,
          icon: LucideIcons.power,
        );
        if (shouldExit) SystemNavigator.pop();
      },
      child: Scaffold(
        backgroundColor: AppColors.bg,
        body: Stack(
          clipBehavior: Clip.none,
          children: [
            Positioned.fill(
              bottom: AppBottomNav.reservedHeight(context),
              child: child,
            ),
            Positioned(
              bottom: 0,
              left: 0,
              right: 0,
              child: AppBottomNav(
                activeIndex: idx,
                onTabTap: (target) => _onTabTap(context, ref, idx, target),
                onCenterTap: () => context.go(AppRoutes.myLeague),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
```

`lucide_icons` import 를 상단에 추가한다.

```dart
import 'package:lucide_icons/lucide_icons.dart';
```

> **확인됨 — `showConfirmDialog` 의 `icon` 은 `IconData?` 다** (`confirm_dialog.dart:20`). `LucideIcons.power` 를 그대로 넘기면 된다. `confirmColor` 에 `AppColors.danger` 를 넘기면 `confirm_dialog.dart:30` 이 내부에서 `dangerSolid` 로 바꿔 버튼 면에 쓴다 — 호출부에서 `dangerSolid` 를 직접 넘기지 않는다.

- [ ] **Step 8: 두 테스트 파일이 모두 통과하는지 확인한다**

```bash
flutter test test/core/presentation/ --no-pub
```

예상: 두 파일 전부 PASS.

- [ ] **Step 9: 하드코딩이 사라졌는지 grep 으로 확인한다**

```bash
grep -nE "Color\(0xFF|Colors\.(white|black|grey)|TextStyle\(|Border\(|Border\.all|GestureDetector|InkWell|Icons\.|neonGreen|AppColors\.error|boxShadow" \
  lib/core/presentation/screens/main_screen.dart \
  lib/core/presentation/widgets/app_bottom_nav.dart
```

예상: **출력 없음** (exit 1). 하나라도 나오면 그 줄을 고친다.

```bash
flutter analyze --no-pub lib/core/presentation/
```

예상: `No issues found!` — 폐기 토큰 경고 포함 0.

- [ ] **Step 10: 전체 테스트를 돌린다**

```bash
flutter test --no-pub
```

예상: 전부 PASS. 기존 `test/widget_test.dart` 가 `MainScreen` 을 띄운다면 함께 통과해야 한다.

- [ ] **Step 11: 커밋**

```bash
git add lib/core/presentation/ test/core/presentation/
git commit -m "feat(shell): 바텀 네비를 AppBottomNav 로 분리하고 토큰화

main_screen.dart 248줄 중 150줄이 네비 UI 였고, 그 안에 하드코딩이
가장 몰려 있었다 — Color(0xFF…) 5개, 폐기 토큰 2개, Border(top:) 1개,
TextStyle(fontSize: 10) 1개, raw GestureDetector 2개, Material Icons 8개.

- AppBottomNav 신설. 라우팅은 하지 않고 인덱스만 콜백으로 올린다
- 탭/중앙 버튼을 AppTappable 로 교체 — 탭 반응이 앱 전체와 같아진다
- 중앙 FAB 의 네온 glow 제거 (spec §3)
- 네비바 경계를 Border(top:) 대신 surface1 면 단계로
- Material Icons 8개를 lucide 로

기능은 그대로다 — 홈 탭의 하위 탭 토글, PopScope 2분기, 본문 하단
예약 높이를 모두 테스트로 고정했다.

Co-Authored-By: Claude Opus 5 <noreply@anthropic.com>"
```

---

## Task 3: TabBar 로컬 오버라이드 제거 (7곳)

**왜:** `app_theme.dart:97` 에 `tabBarTheme` 이 이미 있다 (`labelColor: accent`, `unselectedLabelColor: textSecondary`, `indicatorColor: accent`, `indicatorSize: tab`, `dividerColor: transparent`). 그런데 호출부 7곳이 같은 값을 로컬로 다시 지정하거나 다른 값으로 덮고 있어서, 탭 모양이 화면마다 다르다. 테마에 위임하면 한 곳에서 바뀐다.

> **계획 수정 (실행 중 발견).** 테마의 `tabBarTheme` 에는 **글씨 스타일이 없다.**
> `_textTheme` 에 `titleSmall` 도 정의돼 있지 않아서(`grep titleSmall` → 0건),
> 호출부의 `labelStyle` 을 그냥 지우면 `TabBar` 가 Flutter 기본값(14px / w500)으로
> 떨어져 **탭 글씨가 커진다.** 따라서 이 Task 는 **지우기 전에 테마에 글씨 슬롯을
> 먼저 채운다** (Step 0). 또 `ThemeData.fontFamily` 는 `textTheme` 에만 적용되고
> 컴포넌트 테마의 명시적 `TextStyle` 에는 상속되지 않으므로, `fontFamily` 를 직접
> 넣어야 Pretendard 를 잃지 않는다 — 같은 파일의 `chipTheme` 이 이미 그 패턴을 쓴다.

**측정된 현재 값 (지웠을 때 실제로 바뀌는 것):**

| 호출부 | 현재 값 | 테마 위임 후 | 외형 변화 |
|---|---|---|---|
| `feed_screen:594` `unselectedLabelColor` | `isDark ? Colors.white54 : Colors.black45` | `textSecondary #8A8A93` | **바뀐다** — 비활성 탭이 조금 어두워진다 (의도된 통일) |
| `feed_screen:598` `indicatorWeight` | `2` | Flutter 기본 `2.0` | 없음 — 값이 같다 |
| `feed/league_manage/my_league/ranking` `labelStyle` | `TextStyle(fontSize: 13, w700)` | `bodySm.copyWith(w700)` = 13 / w700 | 없음 |
| 위 4곳 `unselectedLabelStyle` | `TextStyle(fontSize: 13, w400)` | `bodySm` = 13 / **w500** | 미세 — w400 → w500 (토큰 체계의 하한이 w500) |
| `units_unit_screen:33` `labelStyle` | `AppTextStyles.bodyBold` (15 / w700) | `bodySm.copyWith(w700)` (13 / w700) | **바뀐다** — 이 화면만 탭 글씨가 컸다. 작아진다 (의도된 통일) |
| `profile_screen` / `user_profile_screen` `indicatorSize` | `TabBarIndicatorSize.tab` | 테마와 동일 | 없음 |

**Files:**

| 파일 | 줄 | 덮어쓰는 것 |
|---|---|---|
| `lib/features/feed/presentation/screens/feed_screen.dart` | 594 | `labelColor`, `unselectedLabelColor`, `indicatorColor`, `labelStyle`, `indicatorWeight`, `indicatorSize` |
| `lib/features/league/presentation/screens/league_manage_screen.dart` | 420 | `labelColor`, `unselectedLabelColor`, `indicatorColor`, `labelStyle`, `unselectedLabelStyle`, `indicatorSize` |
| `lib/features/my_league/presentation/screens/my_league_screen.dart` | 59 | `labelColor`, `unselectedLabelColor`, `indicatorColor`, `labelStyle`, `unselectedLabelStyle` |
| `lib/features/profile/presentation/screens/profile_screen.dart` | 436 | `indicatorSize` |
| `lib/features/profile/presentation/screens/user_profile_screen.dart` | 514 | `indicatorSize` |
| `lib/features/ranking/presentation/screens/ranking_screen.dart` | 56 | `labelStyle`, `unselectedLabelStyle` |
| `lib/features/units/presentation/screens/units_unit_screen.dart` | 33 | `labelColor`, `unselectedLabelColor`, `indicatorColor`, `labelStyle`, `unselectedLabelStyle` |

`profile_screen` / `user_profile_screen` 은 `indicatorSize` 하나만 덮지만 **함께 지운다** — 테마가 이미 같은 값(`TabBarIndicatorSize.tab`)을 공급하므로 중복이다.

- Test: `test/core/theme/app_theme_tabbar_test.dart` (신설)

**Interfaces:**
- Consumes: `AppTheme.darkTheme` 의 `tabBarTheme`
- Produces: 없음 (호출부만 바뀐다)

- [ ] **Step 0: 테마에 글씨 슬롯을 먼저 채운다**

`lib/core/theme/app_theme.dart` 의 **darkTheme** `tabBarTheme`(97행 부근)을 아래로 바꾼다. `const` 를 떼야 한다 — `copyWith` 는 const 가 아니다.

```dart
        tabBarTheme: TabBarThemeData(
          labelColor: AppColors.accent,
          unselectedLabelColor: AppColors.textSecondary,
          indicatorColor: AppColors.accent,
          indicatorSize: TabBarIndicatorSize.tab,
          dividerColor: Colors.transparent,
          // fontFamily 를 명시해야 한다 — ThemeData.fontFamily 는 textTheme
          // 에만 적용되고 컴포넌트 테마의 TextStyle 에는 상속되지 않는다.
          // 같은 파일의 chipTheme 이 쓰는 패턴과 동일하다.
          labelStyle: AppTextStyles.bodySm.copyWith(
            fontFamily: AppTextStyles.fontFamily,
            fontWeight: FontWeight.w700,
          ),
          unselectedLabelStyle: AppTextStyles.bodySm.copyWith(
            fontFamily: AppTextStyles.fontFamily,
          ),
        ),
```

**lightTheme** 의 `tabBarTheme`(228행 부근)에도 같은 두 슬롯을 더한다. 색은 그 테마의 기존 값(`AppColors.navy` / `AppColors.lightTextSub`)을 그대로 두고 글씨 스타일만 추가한다.

```dart
        tabBarTheme: TabBarThemeData(
          labelColor: AppColors.navy,
          unselectedLabelColor: AppColors.lightTextSub,
          indicatorColor: AppColors.navy,
          indicatorSize: TabBarIndicatorSize.tab,
          dividerColor: Colors.transparent,
          labelStyle: AppTextStyles.bodySm.copyWith(
            fontFamily: AppTextStyles.fontFamily,
            fontWeight: FontWeight.w700,
          ),
          unselectedLabelStyle: AppTextStyles.bodySm.copyWith(
            fontFamily: AppTextStyles.fontFamily,
          ),
        ),
```

- [ ] **Step 1: 테마가 실제로 값을 공급하는지 테스트로 고정한다**

`test/core/theme/app_theme_tabbar_test.dart` 를 새로 만든다.

```dart
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fishing_competition/core/theme/app_colors.dart';
import 'package:fishing_competition/core/theme/app_theme.dart';

void main() {
  group('TabBar 는 테마에서 모양을 받는다 — 호출부가 덮지 않는다', () {
    test('darkTheme.tabBarTheme 이 색 4개를 공급한다', () {
      final t = AppTheme.darkTheme.tabBarTheme;
      expect(t.labelColor, AppColors.accent);
      expect(t.unselectedLabelColor, AppColors.textSecondary);
      expect(t.indicatorColor, AppColors.accent);
      expect(t.dividerColor, Colors.transparent);
    });

    test('indicatorSize 가 tab 이다 — 라벨 폭이 아니라 탭 폭', () {
      expect(AppTheme.darkTheme.tabBarTheme.indicatorSize,
          TabBarIndicatorSize.tab);
    });

    testWidgets('TabBar 를 아무 설정 없이 놓으면 테마 색으로 그려진다', (tester) async {
      await tester.pumpWidget(MaterialApp(
        theme: AppTheme.darkTheme,
        home: const DefaultTabController(
          length: 2,
          child: Scaffold(
            appBar: TabBar(tabs: [Tab(text: '전체'), Tab(text: '진행')]),
          ),
        ),
      ));

      final bar = tester.widget<TabBar>(find.byType(TabBar));
      // 호출부가 아무것도 안 넘겼는지 확인한다 — 넘겼다면 테마가 무의미해진다.
      expect(bar.labelColor, isNull);
      expect(bar.unselectedLabelColor, isNull);
      expect(bar.indicatorColor, isNull);
      expect(bar.labelStyle, isNull);
      expect(bar.unselectedLabelStyle, isNull);
    });
  });
}
```

- [ ] **Step 2: 테스트를 돌려 통과를 확인한다**

```bash
flutter test test/core/theme/app_theme_tabbar_test.dart --no-pub
```

예상: 전부 PASS (테마는 Phase 1에서 이미 들어갔다). **이건 회귀 방지용 고정이지 실패에서 시작하는 테스트가 아니다** — 다음 스텝에서 호출부를 지울 근거다.

- [ ] **Step 3: 7개 파일에서 오버라이드를 지운다**

각 파일의 `TabBar(` 블록에서 **아래 키만** 지운다. `tabs:` / `controller:` / `onTap:` / `isScrollable:` / `padding:` 등 동작·레이아웃 인자는 **건드리지 않는다.**

지울 키: `labelColor`, `unselectedLabelColor`, `indicatorColor`, `labelStyle`, `unselectedLabelStyle`, `indicatorSize`, `indicatorWeight`, `dividerColor`, `indicator:`

한 파일씩, 지운 뒤 바로 analyze 한다.

```bash
# 예: feed_screen
flutter analyze --no-pub lib/features/feed/presentation/screens/feed_screen.dart
```

지우고 나서 그 파일에 **쓰지 않게 된 import 가 생기면 함께 지운다** (예: `app_text_styles.dart` 를 `labelStyle` 에만 쓰고 있었다면).

> **구현자 주의 — `indicatorWeight`.** `feed_screen.dart:594` 만 이걸 쓴다. 테마에는 `indicatorWeight` 항목이 없으므로 지우면 Flutter 기본값(2.0)이 적용된다. 기존 값이 2.0이 아니었다면 **탭 밑줄 두께가 바뀐다.** 지우기 전에 기존 값을 확인하고, 2.0이 아니면 지운 뒤 `flutter test` 와 Task 7의 시각 확인에서 이 화면을 반드시 본다. 두께를 유지해야 한다고 판단되면 `app_theme.dart` 의 `tabBarTheme` 에 `indicatorWeight` 를 추가해 **전역으로** 맞추고, 그 사실을 커밋 메시지에 적는다. 호출부에 되돌려 놓지는 않는다.

- [ ] **Step 4: 오버라이드가 남지 않았는지 grep 으로 확인한다**

```bash
python3 - <<'PY'
import re, pathlib
bad = []
for f in sorted(pathlib.Path('lib/features').rglob('*.dart')):
    s = f.read_text()
    for m in re.finditer(r'TabBar\(', s):
        i = m.end() - 1; d = 0
        for j in range(i, min(i + 3000, len(s))):
            if s[j] == '(': d += 1
            elif s[j] == ')':
                d -= 1
                if d == 0: break
        blk = s[m.start():j + 1]
        ov = [k for k in ('labelColor', 'unselectedLabelColor', 'indicatorColor',
                          'labelStyle', 'unselectedLabelStyle', 'indicator:',
                          'indicatorWeight', 'dividerColor', 'indicatorSize')
              if k in blk]
        if ov:
            bad.append((str(f), s[:m.start()].count('\n') + 1, ov))
for f, ln, ov in bad:
    print(f'{f}:{ln}  {", ".join(ov)}')
print('남은 오버라이드:', len(bad))
PY
```

예상: `남은 오버라이드: 0`.

- [ ] **Step 5: 전체 테스트 + analyze**

```bash
flutter test --no-pub
flutter analyze --no-pub 2>&1 | tail -2
```

예상: 전부 PASS, 에러 0.

- [ ] **Step 6: 커밋**

```bash
git add lib/features test/core/theme/app_theme_tabbar_test.dart
git commit -m "refactor(tabbar): 호출부 7곳의 로컬 오버라이드 제거 — 테마에 위임

app_theme 에 tabBarTheme 이 있는데도 호출부가 같은 값을 다시 지정하거나
다른 값으로 덮고 있어 탭 모양이 화면마다 달랐다. 오버라이드를 지워
한 곳에서 바꿀 수 있게 한다.

지운 키: labelColor, unselectedLabelColor, indicatorColor, labelStyle,
unselectedLabelStyle, indicatorSize, indicatorWeight

동작 인자(tabs, controller, onTap, isScrollable)는 건드리지 않았다.

Co-Authored-By: Claude Opus 5 <noreply@anthropic.com>"
```

---

## Task 4: AppBar → AppAppBar — 문자열 타이틀 그룹 (19곳)

**왜:** 38곳 중 가장 단순한 무리다. `title: Text('…')` 또는 `AppBar()` 뿐이라 기계적으로 바뀐다. **같은 모양의 작은 변경이 반복되므로 한 Task 로 묶는다.**

**Files (19곳, 17파일):**

| # | 파일 | 줄 | 현재 title | 바꿀 값 |
|---|---|---|---|---|
| 1 | `lib/features/auth/presentation/screens/password_change_otp_screen.dart` | 103 | `Text('…')` | `title: '…'` |
| 2 | `lib/features/auth/presentation/screens/signup_screen.dart` | 219 | 없음 | `AppAppBar()` |
| 3 | `lib/features/dm/presentation/screens/dm_list_screen.dart` | 24 | `Text('…')` | `title: '…'` |
| 4 | `lib/features/league/presentation/screens/league_detail_screen.dart` | 45 | 없음 (`AppBar()`) | `AppAppBar()` |
| 5 | `lib/features/league/presentation/screens/league_detail_screen.dart` | 790 | `Text('…')` | `title: '…'` |
| 6 | `lib/features/league/presentation/screens/league_invite_screen.dart` | 117 | `Text('유저 초대')` | `title: '유저 초대'` |
| 7 | `lib/features/league/presentation/screens/league_manage_screen.dart` | 319 | 없음 (`AppBar()`) | `AppAppBar()` |
| 8 | `lib/features/league/presentation/screens/league_manage_screen.dart` | 329 | `Text('…')` | `title: '…'` |
| 9 | `lib/features/league/presentation/screens/league_my_team_screen.dart` | 88 | `Text('내 팀 선택')` | `title: '내 팀 선택'` |
| 10 | `lib/features/league/presentation/screens/league_participant_detail_screen.dart` | 103 | `Text('…')` | `title: '…'` |
| 11 | `lib/features/league/presentation/screens/league_screen.dart` | 81 | `Text('…')` | `title: '…'` |
| 12 | `lib/features/league/presentation/screens/league_team_manage_screen.dart` | 105 | `Text('팀 관리')` | `title: '팀 관리'` |
| 13 | `lib/features/marketplace/presentation/screens/marketplace_upload_screen.dart` | 164 | `Text(_isEdit ? '중고거래 수정' : '중고거래 등록')` | `title: _isEdit ? '중고거래 수정' : '중고거래 등록'` |
| 14 | `lib/features/my_league/presentation/screens/personal_catch_batch_screen.dart` | 225 | `Text('…')` | `title: '…'` |
| 15 | `lib/features/profile/presentation/screens/profile_edit_screen.dart` | 176 | `Text('…')` | `title: '…'` |
| 16 | `lib/features/verification/presentation/screens/verification_detail_screen.dart` | 74 | `Text('…')` | `title: '…'` |
| 17 | `lib/features/profile/presentation/screens/blocked_users_screen.dart` | 84 | `Text('…')` | `title: '…'` + leading 삭제 |
| 18 | `lib/features/notifications/presentation/screens/notification_screen.dart` | 41 | `Text('…')` | `title: '…'` + leading 삭제 |
| 19 | `lib/features/profile/presentation/screens/user_profile_screen.dart` | 180 | 없음 | `AppAppBar()` + leading 삭제 |

- Test: `test/features/shell/app_bar_conversion_test.dart` (신설)

**Interfaces:**
- Consumes: `AppAppBar({String? title, Widget? titleWidget, List<Widget> actions, bool showBack, VoidCallback? onBack, PreferredSizeWidget? bottom, IconData leadingIcon, String leadingSemanticLabel})` (Task 1 에서 확정)
- Produces: 없음

**변환 규칙 (19곳 모두 동일):**

1. `appBar: AppBar(` → `appBar: AppAppBar(`
2. `title: const Text('X')` 또는 `title: Text('X')` → `title: 'X'`
3. `title: Text(<문자열 식>)` → `title: <문자열 식>` (#13)
4. **`leading:` 이 `chevronLeft` / `arrow_back` / `BackButton` 이면 그 줄 전체를 지운다.** `AppAppBar` 가 자동으로 그린다. 남기면 화살표가 두 개 나온다.
5. `centerTitle` / `elevation` / `backgroundColor` / `foregroundColor` / `surfaceTintColor` / `titleTextStyle` / `automaticallyImplyLeading` 는 **전부 지운다.** `AppAppBar` 가 고정값을 쓴다.
6. `automaticallyImplyLeading: false` 를 지웠다면 그 자리에 `showBack: false` 를 넣는다 — 의도적으로 뒤로가기를 숨긴 화면이다.
7. import 에 `../../../../core/widgets/app_app_bar.dart` 를 추가한다 (상대 깊이는 파일 위치에 맞춘다).
8. 그 파일에서 쓰지 않게 된 import 를 지운다.

- [ ] **Step 1: 회귀 테스트를 먼저 쓴다**

`test/features/shell/app_bar_conversion_test.dart` 를 새로 만든다. 19개 화면을 전부 띄우는 건 provider 의존 때문에 비현실적이므로, **소스 코드를 읽어 규칙 위반을 잡는 정적 테스트**로 만든다. Phase 1~2의 `design_system_guard_test.dart` 와 같은 방식이다.

```dart
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';

/// Phase 3 에서 AppAppBar 로 바꾼 화면들이 규칙을 지키는지 소스에서 확인한다.
///
/// 화면을 실제로 띄우려면 Supabase·Riverpod provider 를 전부 세워야 해서
/// 정적 검사로 대신한다. 위젯 동작 자체는 app_app_bar_test.dart 가 본다.
void main() {
  late List<File> screens;

  setUpAll(() {
    screens = Directory('lib/features')
        .listSync(recursive: true)
        .whereType<File>()
        .where((f) => f.path.endsWith('.dart'))
        .toList();
    expect(screens, isNotEmpty, reason: 'lib/features 를 못 읽었다');
  });

  test('AppAppBar 를 쓰는 파일에 뒤로가기 leading 이 남아 있지 않다', () {
    final bad = <String>[];
    for (final f in screens) {
      final s = f.readAsStringSync();
      if (!s.contains('AppAppBar(')) continue;
      // AppAppBar 블록 안에 leading: 이 있으면 중복 뒤로가기다.
      for (final m in RegExp(r'AppAppBar\(').allMatches(s)) {
        final blk = _block(s, m.end() - 1);
        if (blk.contains('leading:')) {
          bad.add('${f.path}:${_lineOf(s, m.start)}');
        }
      }
    }
    expect(bad, isEmpty,
        reason: 'AppAppBar 는 leading 을 받지 않는다. '
            'leadingIcon 을 쓰거나 줄을 지워야 한다:\n${bad.join("\n")}');
  });

  test('AppAppBar 블록에 고정값 인자를 넘기지 않는다', () {
    const forbidden = [
      'centerTitle',
      'elevation',
      'backgroundColor',
      'foregroundColor',
      'surfaceTintColor',
      'titleTextStyle',
      'automaticallyImplyLeading',
      'scrolledUnderElevation',
    ];
    final bad = <String>[];
    for (final f in screens) {
      final s = f.readAsStringSync();
      for (final m in RegExp(r'AppAppBar\(').allMatches(s)) {
        final blk = _block(s, m.end() - 1);
        for (final k in forbidden) {
          if (blk.contains('$k:')) {
            bad.add('${f.path}:${_lineOf(s, m.start)} → $k');
          }
        }
      }
    }
    expect(bad, isEmpty,
        reason: 'AppAppBar 가 고정값을 쓴다. 이 인자들은 지운다:\n${bad.join("\n")}');
  });

  test('title 에 Text 위젯을 넘기지 않는다 — 문자열이거나 titleWidget 이다', () {
    final bad = <String>[];
    for (final f in screens) {
      final s = f.readAsStringSync();
      for (final m in RegExp(r'AppAppBar\(').allMatches(s)) {
        final blk = _block(s, m.end() - 1);
        if (RegExp(r'title:\s*(const\s+)?Text\(').hasMatch(blk)) {
          bad.add('${f.path}:${_lineOf(s, m.start)}');
        }
      }
    }
    expect(bad, isEmpty,
        reason: 'title 은 String 이다. 위젯이면 titleWidget 을 쓴다:\n${bad.join("\n")}');
  });
}

/// `open` 위치의 여는 괄호부터 짝이 맞는 닫는 괄호까지 잘라낸다.
String _block(String s, int open) {
  var depth = 0;
  for (var j = open; j < s.length; j++) {
    if (s[j] == '(') depth++;
    if (s[j] == ')') {
      depth--;
      if (depth == 0) return s.substring(open, j + 1);
    }
  }
  return s.substring(open);
}

int _lineOf(String s, int index) => '\n'.allMatches(s.substring(0, index)).length + 1;
```

- [ ] **Step 2: 지금은 통과하는지 확인한다 (아직 AppAppBar 사용처가 0이므로)**

```bash
flutter test test/features/shell/app_bar_conversion_test.dart --no-pub
```

예상: 3개 전부 PASS (검사 대상이 아직 없으니 공집합). **이 테스트는 다음 스텝에서 실수를 잡는 그물이다.**

- [ ] **Step 3: 19곳을 변환한다**

위 표를 따라 한 파일씩 바꾼다. 파일 하나를 끝낼 때마다:

```bash
flutter analyze --no-pub <그 파일>
```

예상: `No issues found!`. **폐기 토큰 경고도 0이어야 한다** — 그 파일에 구 토큰이 있으면 Global Constraints 의 대응표대로 함께 바꾼다.

- [ ] **Step 4: 그물 테스트로 실수를 잡는다**

```bash
flutter test test/features/shell/app_bar_conversion_test.dart --no-pub
```

예상: 3개 전부 PASS. 실패하면 메시지가 파일:줄을 찍어주므로 그 줄을 고친다.

- [ ] **Step 5: 남은 AppBar 수를 센다**

```bash
grep -rn "appBar: AppBar(" lib/features --include='*.dart' | wc -l
```

예상: `19` (38 − 19). Task 5·6이 나머지를 처리한다.

- [ ] **Step 6: 전체 테스트 + analyze**

```bash
flutter test --no-pub
flutter analyze --no-pub 2>&1 | tail -2
```

예상: 전부 PASS, 에러 0.

- [ ] **Step 7: 커밋**

```bash
git add lib/features test/features/shell/app_bar_conversion_test.dart
git commit -m "refactor(appbar): 문자열 타이틀 19곳을 AppAppBar 로 전환

AppBar 38곳 중 title 이 문자열이거나 비어 있는 19곳. 화면마다 다르던
타이틀 크기(h2 고정)와 우측 여백(md 고정)이 통일된다.

중복 뒤로가기 leading 3곳을 함께 지웠다 — AppAppBar 가 canPop 일 때
자동으로 그리므로 남기면 화살표가 두 개 나온다. 이 실수를 잡는
정적 테스트를 app_bar_conversion_test.dart 에 넣었다.

남은 AppBar: 19곳 (Task 5·6)

Co-Authored-By: Claude Opus 5 <noreply@anthropic.com>"
```

---

## Task 5: AppBar → AppAppBar — 액션·커스텀 타이틀·닫기 그룹 (16곳)

**왜:** `actions` 안의 `IconButton` 을 `AppIconButton` 으로 같이 바꿔야 하고, 커스텀 타이틀은 `titleWidget` 으로 옮겨야 하며, 닫기 2곳은 Task 1 의 `leadingIcon` 을 쓴다. Task 4보다 판단이 필요하다.

**Files (16곳, 15파일):**

| # | 파일 | 줄 | title | leading | IconButton | 처리 |
|---|---|---|---|---|---|---|
| 1 | `lib/features/auth/presentation/screens/password_change_email_screen.dart` | 67 | 커스텀 | 뒤로 | 1 | `titleWidget` + leading 삭제 |
| 2 | `lib/features/dm/presentation/screens/dm_chat_screen.dart` | 189 | `GestureDetector` | 뒤로 | 1 | `titleWidget` + leading 삭제 |
| 3 | `lib/features/feed/presentation/screens/post_detail_screen.dart` | 143 | 문자열 | 뒤로 | 2 | `title` + leading 삭제 + 액션 2개 |
| 4 | `lib/features/follow/presentation/screens/follow_list_screen.dart` | 179 | 커스텀 | 뒤로 | 1 | `titleWidget` + leading 삭제 |
| 5 | `lib/features/league/presentation/screens/catch_review_detail_screen.dart` | 127 | 커스텀 | 없음 | 0 | `titleWidget` |
| 6 | `lib/features/league/presentation/screens/league_catch_screen.dart` | 149 | 커스텀 | **닫기** | 1 | `titleWidget` + `leadingIcon: LucideIcons.x` |
| 7 | `lib/features/league/presentation/screens/league_create_screen.dart` | 681 | 커스텀 | 뒤로 | 1 | `titleWidget` + leading 삭제 |
| 8 | `lib/features/legal/presentation/screens/legal_document_screen.dart` | 385 | 커스텀 | 뒤로 | 1 | `titleWidget` + leading 삭제 |
| 9 | `lib/features/marketplace/presentation/screens/marketplace_detail_screen.dart` | 83 | 문자열 | 없음 | 1 | `title` + 액션 1개 |
| 10 | `lib/features/marketplace/presentation/screens/marketplace_detail_screen.dart` | 541 | 커스텀 | 없음 | 0 | `titleWidget` |
| 11 | `lib/features/my_league/presentation/screens/album_bundle_share_screen.dart` | 100 | 문자열 | 기타 | 1 | `title` + leading 판단 |
| 12 | `lib/features/my_league/presentation/screens/personal_catch_screen.dart` | 206 | 커스텀 | **닫기** | 1 | `titleWidget` + `leadingIcon: LucideIcons.x` |
| 13 | `lib/features/my_league/presentation/screens/personal_record_detail_screen.dart` | 167 | 문자열 | 뒤로 | 2 | `title` + leading 삭제 + 액션 2개 |
| 14 | `lib/features/profile/presentation/screens/profile_screen.dart` | 211 | 문자열 | 없음 | 1 | `title` + 액션 1개 + `showBack: false` |
| 15 | `lib/features/profile/presentation/screens/user_profile_screen.dart` | 219 | 커스텀 | 뒤로 | 2 | `titleWidget` + leading 삭제 + 액션 2개 |
| 16 | `lib/features/upload/presentation/screens/upload_screen.dart` | 918 | 커스텀 | 뒤로 | 1 | `titleWidget` + leading 삭제 |

**Interfaces:**
- Consumes: `AppAppBar` (Task 1), `AppIconButton({Key? key, required IconData icon, VoidCallback? onTap, required String semanticLabel, AppIconButtonSize size, Color? color, bool filled, bool badge})`
- Produces: 없음

**변환 규칙:**

Task 4의 규칙 1·4·5·6·7·8을 그대로 적용하고, 아래를 더한다.

9. **커스텀 타이틀** (`Column`, `Row`, `GestureDetector`, 아바타 등) → `titleWidget:` 으로 옮긴다. 위젯 내용은 그대로 둔다. 단 그 안의 하드코딩 색·글씨는 Global Constraints 대응표대로 토큰으로 바꾼다.
10. **`actions:` 안의 `IconButton`** → `AppIconButton` 으로 바꾼다.
    ```dart
    // 전
    IconButton(
      icon: const Icon(Icons.more_vert),
      onPressed: _openMenu,
    )
    // 후
    AppIconButton(
      icon: LucideIcons.moreVertical,
      semanticLabel: '더보기',
      onTap: _openMenu,
    )
    ```
    `semanticLabel` 은 필수다. 아이콘이 뜻하는 동작을 한국어로 적는다 (`'더보기'`, `'공유'`, `'신고'`, `'삭제'`, `'편집'`).
11. **`actions` 끝의 `SizedBox(width: …)` / `Padding` 여백은 지운다.** `AppAppBar` 가 `AppSpacing.md` 를 붙인다 (`app_app_bar.dart` dartdoc 참조).
12. **Material Icons → lucide 대응:** `more_vert`→`moreVertical`, `share`→`share2`, `delete`→`trash2`, `edit`→`pencil`, `close`→`x`, `check`→`check`, `settings`→`settings`, `search`→`search`, `notifications`→`bell`. 표에 없으면 `lucide_icons` 패키지에서 의미가 맞는 것을 찾아 쓰고 커밋 메시지에 적는다.
13. **`actions` 가 `TextButton`/`AppButton` 인 경우** (예: upload_screen 의 "완료") → `AppIconButton` 이 아니라 `AppButton(size: AppButtonSize.sm, variant: AppButtonVariant.quiet)` 를 쓴다. `AppAppBar.actions` 는 `List<Widget>` 이라 받는다.

- [ ] **Step 1: 액션 변환을 검증하는 테스트를 그물 테스트에 추가한다**

`test/features/shell/app_bar_conversion_test.dart` 의 `main()` 끝에 추가한다.

```dart
  test('AppAppBar.actions 안에 raw IconButton 이 없다', () {
    final bad = <String>[];
    for (final f in screens) {
      final s = f.readAsStringSync();
      for (final m in RegExp(r'AppAppBar\(').allMatches(s)) {
        final blk = _block(s, m.end() - 1);
        if (RegExp(r'actions:\s*\[').hasMatch(blk) &&
            RegExp(r'(?<!App)IconButton\(').hasMatch(blk)) {
          bad.add('${f.path}:${_lineOf(s, m.start)}');
        }
      }
    }
    expect(bad, isEmpty,
        reason: 'actions 는 AppIconButton 을 쓴다:\n${bad.join("\n")}');
  });

  test('AppAppBar.actions 끝에 수동 여백을 넣지 않는다', () {
    final bad = <String>[];
    for (final f in screens) {
      final s = f.readAsStringSync();
      for (final m in RegExp(r'AppAppBar\(').allMatches(s)) {
        final blk = _block(s, m.end() - 1);
        final am = RegExp(r'actions:\s*\[').firstMatch(blk);
        if (am == null) continue;
        // actions 리스트의 마지막 항목이 SizedBox 면 여백을 중복으로 넣은 것이다.
        if (RegExp(r'SizedBox\(\s*width:[^)]*\)\s*,?\s*\]').hasMatch(blk)) {
          bad.add('${f.path}:${_lineOf(s, m.start)}');
        }
      }
    }
    expect(bad, isEmpty,
        reason: 'AppAppBar 가 우측 여백을 붙인다. actions 끝의 SizedBox 를 '
            '지운다:\n${bad.join("\n")}');
  });

  test('AppAppBar 블록 안에 Material Icons 가 없다', () {
    // 범위는 AppAppBar 블록 안쪽뿐이다. 화면 본문의 Material Icons 는
    // Phase 6 이 일괄 처리한다 (실측 lib/features 전체 131곳). 여기서
    // 당기면 Task 4·5 가 각각 42곳·52곳을 더 떠안아 본래 일(AppBar 치환)의
    // 두 배가 된다.
    final bad = <String>[];
    for (final f in screens) {
      final s = f.readAsStringSync();
      for (final m in RegExp(r'AppAppBar\(').allMatches(s)) {
        final blk = _block(s, m.end() - 1);
        for (final im in RegExp(r'\bIcons\.[a-zA-Z_]+').allMatches(blk)) {
          bad.add('${f.path}:${_lineOf(s, m.start)} → ${im.group(0)}');
        }
      }
    }
    expect(bad, isEmpty,
        reason: 'AppAppBar 의 leading/actions/titleWidget 은 lucide 를 쓴다:\n'
            '${bad.take(30).join("\n")}');
  });
```

> **구현자 주의 — 마지막 테스트의 범위는 `AppAppBar(` 블록 안쪽뿐이다.** 화면 본문의 `Icons.*` 는 건드리지 않는다. 실측하면 `lib/features` 전체에 131곳이 있고 그중 101곳이 Task 4·5·6 이 여는 34개 파일에 들어 있다 — 여기서 당기면 "AppBar 를 치환한다"는 Task 가 "아이콘 101개를 바꾼다"로 변질되고, Phase 6 이 이미 그 작업을 계획·계수해 두었다. **AppBar 의 leading / actions / titleWidget 안에 있는 아이콘만** lucide 로 바꾼다.

- [ ] **Step 2: 실패를 확인한다**

```bash
flutter test test/features/shell/app_bar_conversion_test.dart --no-pub
```

예상: 새 테스트 3개는 아직 PASS (AppAppBar 쓰는 파일에 actions 가 없다). Task 4의 19곳 중 `Icons.*` 가 남은 파일이 있으면 마지막 테스트가 FAIL 한다 — **그렇다면 그 파일들도 이 Task 에서 함께 정리한다.**

- [ ] **Step 3: 16곳을 변환한다**

위 표를 따라 한 파일씩. 파일 하나를 끝낼 때마다:

```bash
flutter analyze --no-pub <그 파일>
flutter test test/features/shell/app_bar_conversion_test.dart --no-pub
```

**#11 `album_bundle_share_screen.dart:100` 의 leading 은 "기타"로 분류됐다.** 파일을 열어 무엇인지 확인한다. 뒤로가기 계열이면 지우고, 닫기면 `leadingIcon: LucideIcons.x`, 그 외 기능 버튼이면 `showBack: false` 로 자동 뒤로가기를 끄고 그 버튼을 `actions` 첫 항목으로 옮긴다 — **AppAppBar 는 커스텀 leading 위젯을 받지 않는다.** 어느 쪽인지 커밋 메시지에 적는다.

- [ ] **Step 4: 남은 AppBar 수를 센다**

```bash
grep -rn "appBar: AppBar(" lib/features --include='*.dart' | wc -l
```

예상: `3` (TabBar 가 붙은 3곳만 남는다 — Task 6).

- [ ] **Step 5: 전체 테스트 + analyze**

```bash
flutter test --no-pub
flutter analyze --no-pub 2>&1 | tail -2
```

예상: 전부 PASS, 에러 0.

- [ ] **Step 6: 커밋**

```bash
git add lib/features test/features/shell/app_bar_conversion_test.dart
git commit -m "refactor(appbar): 액션·커스텀 타이틀 16곳을 AppAppBar 로 전환

- actions 의 IconButton 을 AppIconButton 으로 (semanticLabel 필수)
- 커스텀 타이틀을 titleWidget 으로
- 조과 등록 2곳은 leadingIcon: LucideIcons.x (뒤로가 아니라 닫기다)
- actions 끝의 수동 SizedBox 여백 제거 — AppAppBar 가 md 를 붙인다
- 이 파일들의 Material Icons 를 lucide 로

남은 AppBar: 3곳 (bottom: TabBar, Task 6)

Co-Authored-By: Claude Opus 5 <noreply@anthropic.com>"
```

---

## Task 6: AppBar → AppAppBar — TabBar 가 붙은 3곳

**왜:** 마지막 3곳은 `bottom: TabBar` 가 붙어 있어 **전체 높이가 바뀐다.** 기본 `AppBar` 는 56 + TabBar 높이, `AppAppBar` 는 52 + TabBar 높이다. 4px 차이로 `TabBarView` 가 잘리거나 겹칠 수 있어 따로 떼어 검증한다.

**Files:**

| # | 파일 | 줄 | title | TabBar |
|---|---|---|---|---|
| 1 | `lib/features/my_league/presentation/screens/my_league_screen.dart` | 57 | 문자열 | O |
| 2 | `lib/features/ranking/presentation/screens/ranking_screen.dart` | 47 | 문자열 | O |
| 3 | `lib/features/units/presentation/screens/units_unit_screen.dart` | 24 | 문자열 | O |

- Test: `test/core/widgets/app_app_bar_test.dart` (bottom 그룹 추가)

**Interfaces:**
- Consumes: `AppAppBar.bottom`, `AppAppBar.toolbarHeight = 52`
- Produces: 없음

- [ ] **Step 1: 높이 계약을 테스트로 고정한다**

`test/core/widgets/app_app_bar_test.dart` 의 `group('높이 / 모양', …)` 블록 끝에 추가한다.

```dart
    test('bottom 이 있으면 preferredSize 가 52 + bottom 높이다', () {
      const tabs = TabBar(tabs: [Tab(text: 'A'), Tab(text: 'B')]);
      const bar = AppAppBar(title: '랭킹', bottom: tabs);

      expect(bar.preferredSize.height,
          AppAppBar.toolbarHeight + tabs.preferredSize.height);
    });

    testWidgets('bottom 의 TabBar 가 실제로 그려지고 본문과 겹치지 않는다',
        (tester) async {
      await tester.pumpWidget(MaterialApp(
        theme: AppTheme.darkTheme,
        home: const DefaultTabController(
          length: 2,
          child: Scaffold(
            appBar: AppAppBar(
              title: '랭킹',
              bottom: TabBar(tabs: [Tab(text: '전체'), Tab(text: '진행')]),
            ),
            body: Center(child: Text('본문')),
          ),
        ),
      ));
      await tester.pumpAndSettle();

      expect(find.text('전체'), findsOneWidget);
      expect(find.text('진행'), findsOneWidget);

      final tabBottom = tester.getRect(find.byType(TabBar)).bottom;
      final bodyTop = tester.getRect(find.text('본문')).top;
      expect(bodyTop, greaterThanOrEqualTo(tabBottom),
          reason: '본문이 TabBar 아래로 들어갔다');
    });

    testWidgets('bottom 이 없으면 전체 높이가 정확히 52 다', (tester) async {
      await tester.pumpWidget(wrap(const AppAppBar(title: '피드')));
      await tester.pumpAndSettle();

      final h = tester.getSize(find.byType(AppBar)).height;
      expect(h, AppAppBar.toolbarHeight);
    });
```

- [ ] **Step 2: 테스트를 돌린다**

```bash
flutter test test/core/widgets/app_app_bar_test.dart --no-pub
```

예상: 전부 PASS (Task 1에서 `bottom` 은 이미 동작한다). **회귀 고정이다** — 다음 스텝에서 3곳을 바꿀 근거.

- [ ] **Step 3: 3곳을 변환한다**

Task 4의 규칙 1·2·4·5·6·7·8 을 적용하고, `bottom: TabBar(...)` 는 **그대로 둔다.** Task 3이 이미 로컬 오버라이드를 지웠으므로 `TabBar(tabs: …, controller: …)` 만 남아 있어야 한다.

```dart
// 전
appBar: AppBar(
  title: const Text('랭킹'),
  bottom: TabBar(controller: _tc, tabs: const [...]),
),
// 후
appBar: AppAppBar(
  title: '랭킹',
  bottom: TabBar(controller: _tc, tabs: const [...]),
),
```

한 파일씩 바꾸고 analyze 한다.

```bash
flutter analyze --no-pub <그 파일>
```

- [ ] **Step 4: AppBar 가 0이 됐는지 확인한다**

```bash
grep -rn "appBar: AppBar(" lib/features --include='*.dart' | wc -l
```

예상: `0`.

- [ ] **Step 5: 그물 테스트 + 전체 테스트**

```bash
flutter test --no-pub
flutter analyze --no-pub 2>&1 | tail -2
```

예상: 전부 PASS, 에러 0.

- [ ] **Step 6: 커밋**

```bash
git add lib/features test/core/widgets/app_app_bar_test.dart
git commit -m "refactor(appbar): TabBar 가 붙은 3곳 전환 — AppBar 0곳 달성

기본 AppBar 56 -> AppAppBar 52 로 4px 줄어들어 TabBarView 가 잘릴
위험이 있던 3곳. preferredSize = 52 + bottom 높이와 본문이 TabBar
아래로 들어가지 않는다는 것을 테스트로 고정했다.

lib/features 의 appBar: AppBar( 38곳 -> 0곳.

Co-Authored-By: Claude Opus 5 <noreply@anthropic.com>"
```

---

## Task 7: 게이트 — 가드 래칫 갱신·카탈로그·문서·시각 확인

**왜:** Phase 3 가 실제로 목표를 달성했는지 수치로 확인하고, 다음 Phase 가 되돌리지 못하게 래칫에 박는다. spec §7 Phase 3의 게이트는 "5개 탭 이동 + AppBar 40곳 시각 확인"이다.

**Files:**
- Modify: `test/core/design_system_guard_test.dart`
- Modify: `lib/dev/widget_catalog_screen.dart`
- Modify: `docs/DESIGN_SYSTEM.md`

**Interfaces:**
- Consumes: `AppBottomNav` (Task 2), `AppAppBar.leadingIcon` (Task 1)
- Produces: 없음

- [ ] **Step 0: `AppTextStyles.label` 의 자간을 고친다 (실행 중 발견한 토큰 결함)**

`label` 토큰은 `letterSpacing: 0.9` (+0.09em) 를 품고 있고 주석은 "대문자 마이크로 라벨"이라고 적혀 있다. 그런데 **실사용 11곳이 전부 한글이고**, 호출부가 그 값을 되돌리고 있다:

| 호출부 | 상태 |
|---|---|
| `lib/core/widgets/score_card.dart:81` | `.copyWith(letterSpacing: 0)` — Phase 2 에서 취소 |
| `lib/core/widgets/score_card.dart:104` | `.copyWith(letterSpacing: 0)` — Phase 2 에서 취소 |
| `lib/core/presentation/widgets/app_bottom_nav.dart:181` | `.copyWith(letterSpacing: 0)` — Phase 3 Task 2 에서 취소 |
| `lib/features/league/presentation/screens/catch_review_detail_screen.dart:141` | `.copyWith(letterSpacing: 0)` — Phase 3 Task 5 에서 취소 |

**토큰 값을 호출부 과반이 취소한다면 토큰이 틀린 것이다.** 영문 대문자 마이크로 라벨을 쓰는 호출부는 현재 **0곳**이다.

`lib/core/theme/app_text_styles.dart` 의 `label` 을 고친다.

```dart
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
```

위 4개 호출부에서 이제 무의미해진 `letterSpacing: 0` 을 **지운다.** `copyWith` 에 다른 인자만 남으면 그대로 두고, `letterSpacing: 0` 하나뿐이었다면 `copyWith` 호출 자체를 지운다.

Task 2 가 심어둔 가드가 이 변경을 강제한다 — `test/core/presentation/app_bottom_nav_test.dart` 의 `'라벨 자간을 0 으로 눌렀다'` 테스트가 `expect(AppTextStyles.label.letterSpacing, 0.9)` 로 **옛 값을 전제**하고 있으므로 먼저 실패한다. 그 단언을 아래로 바꾼다.

```dart
      // label 토큰은 자간 0 이다 (Task 7 에서 0.9 → 0). 네비 라벨은 한글이라
      // 양의 자간을 주면 흩어져 보인다.
      expect(AppTextStyles.label.letterSpacing, isNull);
      expect(t.style!.letterSpacing, isNull);
```

`test/core/theme/app_text_styles_test.dart` 에도 `label` 의 자간을 단언하는 테스트가 있는지 확인하고, 있으면 같이 고친다.

마지막으로 회귀 방지 테스트를 `app_text_styles_test.dart` 에 넣는다.

```dart
    test('label 의 자간은 0 이다 — 한글 라벨이 흩어지지 않게', () {
      // 0.9 로 되돌리면 호출부 4곳이 다시 .copyWith(letterSpacing: 0) 으로
      // 취소해야 한다. 그 반복이 이 토큰을 고치게 만든 이유다.
      expect(AppTextStyles.label.letterSpacing, isNull);
    });
```

- [ ] **Step 1: 수치 목표를 측정한다**

```bash
echo "appBar: AppBar(      : $(grep -rn 'appBar: AppBar(' lib/features --include='*.dart' | wc -l)   (목표 0)"
echo "AppAppBar 사용처     : $(grep -rln 'AppAppBar(' lib/features --include='*.dart' | wc -l) 파일"
echo "TabBar 로컬 오버라이드: (Task 3 Step 4 스크립트로 0 확인)"
echo "셸 파일의 하드코딩    : $(grep -cE 'Color\(0xFF|TextStyle\(|Border\(|Icons\.' lib/core/presentation/screens/main_screen.dart lib/core/presentation/widgets/app_bottom_nav.dart | paste -sd' ' -)   (목표 0)"
```

예상: AppBar 0곳, 셸 하드코딩 0.

- [ ] **Step 2: 가드 래칫에 Phase 3 규칙을 추가한다**

`test/core/design_system_guard_test.dart` 의 규칙 목록에 두 줄을 더한다. 기존 규칙 정의 형식을 그대로 따른다 (파일을 읽고 `bad`/`good` 예시 쌍을 포함하는 구조를 확인한다).

```dart
  // Phase 3 — 셸
  'raw-appbar': _Rule(
    pattern: RegExp(r'appBar:\s*AppBar\('),
    message: 'AppAppBar 를 쓴다. 타이틀 크기와 우측 여백이 화면마다 달라진다',
    bad: 'appBar: AppBar(title: const Text("리그"))',
    good: "appBar: const AppAppBar(title: '리그')",
  ),
  'tabbar-local-style': _Rule(
    pattern: RegExp(r'TabBar\([^)]*\b(labelColor|indicatorColor|labelStyle)\s*:'),
    message: 'TabBar 모양은 app_theme 의 tabBarTheme 에서 온다',
    bad: 'TabBar(labelColor: AppColors.accent, tabs: [])',
    good: 'TabBar(tabs: [])',
  ),
```

래칫 상수 `ratchet` 의 해당 파일 항목을 전부 **0 또는 삭제**로 갱신한다. Phase 3 이후 `lib/features` 에 이 두 규칙 위반은 0이어야 한다.

> **구현자 주의 — 래칫은 양방향 정확 일치다.** 기존 테스트가 "선언한 수와 실제 수가 정확히 같아야 한다"를 양쪽으로 검사한다. 위반이 0이 된 파일은 래칫 맵에서 **항목을 지운다** (0으로 남겨두면 "0인데 맵에 있다"로 실패할 수 있다 — 기존 구현을 읽고 확인한다).

- [ ] **Step 3: 가드 테스트를 돌린다**

```bash
flutter test test/core/design_system_guard_test.dart --no-pub
```

예상: 전부 PASS. 실패하면 메시지가 파일·규칙·기대값·실제값을 찍는다.

- [ ] **Step 4: 카탈로그에 바텀 네비 데모를 추가한다**

`lib/dev/widget_catalog_screen.dart` 의 `AppAppBar` 섹션 다음에 추가한다. `_Section` / `_BarDemo` 헬퍼는 파일에 이미 있다.

```dart
            _Section(title: 'AppBottomNav — 활성 탭별', children: [
              for (final i in [0, 1, 3, 4])
                Padding(
                  padding: const EdgeInsets.only(bottom: AppSpacing.md),
                  child: SizedBox(
                    height: AppBottomNav.navBarHeight + AppBottomNav.fabSize,
                    child: AppBottomNav(
                      activeIndex: i,
                      onTabTap: (_) {},
                      onCenterTap: () {},
                    ),
                  ),
                ),
            ]),
```

import 를 추가한다.

```dart
import '../core/presentation/widgets/app_bottom_nav.dart';
```

- [ ] **Step 5: 카탈로그를 브라우저로 띄워 눈으로 확인한다**

```bash
flutter run -t lib/dev/catalog_preview_main.dart -d web-server --web-port=8899 --no-pub
```

브라우저로 `http://localhost:8899` 를 열고 확인한다:

- 바텀 네비 4개 변형에서 **활성 탭만** 초록이고 나머지는 회색이다
- 중앙 원형 버튼에 **네온 번짐이 없다**
- 네비바가 배경에서 떠 보인다 (`surface1` 단계)
- `AppAppBar` 데모 3종(타이틀만 / 액션 2개 / bottom TabBar)의 타이틀 크기가 같다

- [ ] **Step 6: 실제 앱에서 5개 탭을 이동해 확인한다**

```bash
flutter run --no-pub   # 시뮬레이터
```

확인 항목:

1. 홈 / 리그 / 랭킹 / 프로필 탭 전환이 동작한다
2. 중앙 버튼이 내 리그로 간다
3. 홈 탭에서 홈을 다시 누르면 피드 ↔ 중고거래가 토글된다
4. 다른 탭에서 안드로이드 뒤로가기 → 피드로 간다
5. 피드에서 안드로이드 뒤로가기 → "앱 종료" 다이얼로그가 뜬다
6. **AppBar 가 있는 화면 10곳 이상을 열어** 뒤로가기가 하나만 있고, 타이틀이 잘리지 않고, 액션 아이콘 간격이 일정한지 본다. 최소한 이 다섯은 본다:
   - `post_detail_screen` (액션 2개)
   - `dm_chat_screen` (커스텀 타이틀)
   - `league_catch_screen` (닫기 X)
   - `ranking_screen` (bottom TabBar)
   - `profile_screen` (showBack: false)

> **확인하지 못한 항목은 "확인함"이라고 적지 않는다.** 시뮬레이터 권한 팝업 등으로 막히면 막혔다고 보고한다.

- [ ] **Step 7: 문서를 갱신한다**

`docs/DESIGN_SYSTEM.md` 에서:

1. `AppAppBar` 절에 `leadingIcon` / `leadingSemanticLabel` 행을 추가하고, 닫기 흐름 2곳을 예로 적는다.
2. **`AppBottomNav` 절을 새로 쓴다** — 인덱스 규약(2는 중앙 버튼 자리라 탭이 없다), `reservedHeight()` 로 본문 하단을 비운다는 계약, glow 를 쓰지 않는다는 규칙.
3. §9.5 가드 절의 규칙 목록에 `raw-appbar` / `tabbar-local-style` 두 줄을 더한다.

- [ ] **Step 8: 최종 검증**

```bash
flutter test --no-pub
flutter analyze --no-pub 2>&1 | tail -2
grep -rn "appBar: AppBar(" lib/features --include='*.dart' | wc -l
```

예상: 전부 PASS / 에러 0 / `0`.

- [ ] **Step 9: 커밋**

```bash
git add test/core/design_system_guard_test.dart lib/dev/widget_catalog_screen.dart docs/DESIGN_SYSTEM.md
git commit -m "chore(phase3): 가드 래칫·카탈로그·문서 — Phase 3 완료

- 가드에 raw-appbar / tabbar-local-style 규칙 추가, 래칫 0으로 갱신
- 카탈로그에 AppBottomNav 4개 변형 추가 (시각 검증용)
- DESIGN_SYSTEM 에 AppAppBar.leadingIcon 과 AppBottomNav 절

달성: lib/features 의 appBar: AppBar( 38곳 -> 0곳,
TabBar 로컬 오버라이드 7곳 -> 0곳, 셸 하드코딩 색 5개 -> 0개

Co-Authored-By: Claude Opus 5 <noreply@anthropic.com>"
```

---

## 자기 검토

**1. spec 커버리지.** spec §7 Phase 3 은 네 가지를 요구한다 — `main_screen` 바텀네비 + FAB 글로우 제거(Task 2), `AppAppBar` 로 AppBar 전환(Task 4·5·6), TabBar 테마(Task 3), 게이트(Task 7). 전부 Task 가 있다. spec 이 "AppBar 40곳"이라고 쓴 것은 실측 38곳이었다 — 숫자를 38로 정정해 반영했다.

**2. 플레이스홀더 점검.** "적절히 처리" 류 문구 없음. 모든 변환 대상이 파일·줄 단위로 표에 있고, 판단이 필요한 3곳(`album_bundle_share_screen` 의 leading, `feed_screen` 의 `indicatorWeight`, `AppTextStyles.label` 의 한글 적합성)은 **무엇을 확인하고 어떻게 고를지, 그리고 결정을 어디에 적을지**까지 적었다.

**3. 타입 일관성.** Task 1이 만드는 `leadingIcon` / `leadingSemanticLabel` 을 Task 5가 쓴다. Task 2가 만드는 `AppBottomNav.navBarHeight` / `fabSize` / `reservedHeight()` 를 Task 7의 카탈로그가 쓴다. Task 4가 만드는 `_block()` / `_lineOf()` 헬퍼를 Task 5가 같은 파일에서 재사용한다. 이름이 전부 일치한다.

**4. Review Focus.** 5개 항목 각각에 테스트를 붙였다 — 중복 뒤로가기(Task 4 그물 테스트), 루트 화면 뒤로가기(Task 4 규칙 6 + Task 7 Step 6), AppBar 높이(Task 6), FAB 히트 영역(Task 2 네 귀퉁이 탭), PopScope 2분기(Task 2).

**5. 분할 검산.** 실측 38곳을 Task 4(19) + Task 5(16) + Task 6(3) 로 나눴고, 38개 각각이 **정확히 한 번씩** 배정됐음을 번호로 대조해 확인했다.

**Task 순서를 바꾸면 안 되는 이유 (파일이 겹친다):**

- **같은 파일을 Task 4·5가 나눠 건드린다** — `league_detail_screen`(45/790), `league_manage_screen`(319/329), `marketplace_detail_screen`(83/541), `user_profile_screen`(180/219). Task 5 구현자는 **Task 4 가 그 파일에 이미 `app_app_bar.dart` import 를 넣고 일부를 바꿔 놨다는 전제**로 작업한다 — import 를 중복으로 넣지 않는다.
- **Task 6의 3파일을 Task 3이 먼저 건드린다** — `my_league_screen`, `ranking_screen`, `units_unit_screen`. Task 3이 `TabBar` 로컬 오버라이드를 먼저 지워야 Task 6이 `bottom: TabBar(...)` 를 그대로 옮길 수 있다.
- **Task 1 → Task 5** — `leadingIcon` 없이는 닫기 2곳을 변환할 수 없다.
- **Task 2 → Task 7** — 카탈로그가 `AppBottomNav` 를 참조한다.
