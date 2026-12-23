# 보관함·조과 입력 화면 정리 + 확대 입력 — 작업 계획

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** 보관함·찍은 직후 창·입력 화면 3개를 시안대로 정리하고, 사진을 누르거나 벌려 크게 본 채로 길이를 적게 한다.

**Architecture:** 공통 입력칸에 크기·단위 옵션을 더하고, 확대 입력 화면과 입력 화면 공통 조각(사진·라벨·아래 버튼·런커 줄)을 `catch_box/presentation/widgets/` 에 새로 둔다. 세 입력 화면은 그 조각으로 다시 그린다. 저장 로직은 그대로 둔다.

**Tech Stack:** Flutter 3.41.9, flutter_riverpod, go_router, lucide_icons

**Spec:** `docs/superpowers/specs/2026-12-15-catch-input-ui-polish-design.md`

## Global Constraints

- 작업 폴더: `/Users/jun/Desktop/code/HUK/fishing_competition_wt_catch_ui` (가지 `feat/catch-ui-polish`). 커밋은 사용자가 말할 때만.
- 새 코드: TextField·ElevatedButton·IconButton·Container+BoxDecoration 카드 직접 사용 금지. `AppColors`·`AppTextStyles`·`AppSpacing`·`AppRadius`·`AppIconSize` 토큰만.
- 두 번 누르기·벌리기 감지는 `GestureDetector` 를 쓰고 바로 위에 `// 제스처 예외:` 주석(피드 사진 보기와 같은 방식). 누르기만이면 `AppTappable`.
- 어두운 화면 전용: 바꾸는 화면에 `context.isDark` 분기를 새로 두지 않는다.
- 문구는 스펙 "화면별 내용"의 글자 그대로. 해요체.
- 시각 표기 `DateFormat('M.d HH:mm')`.

## Review Focus

1. 입력 화면 목록 안에서 사진을 두 손가락으로 벌릴 때 목록이 같이 끌리거나 한 손가락 끌기가 확대를 여는 것 — 한 손가락 끌기는 열지 않아야 한다 (Task 3 테스트).
2. 확대 화면을 X·뒤로 가기로 닫아도 적은 값이 남아야 한다 (Task 2 테스트).
3. 키보드가 올라오면 확대 화면 아래 판은 키보드 위, 사진 자리는 그대로 (Task 2 테스트).
4. 여러 장에서 확대 화면으로 적은 값이 해당 줄 칸과 아래 버튼 장수에 반영돼야 한다 (Task 6 테스트).
5. 편집 중에는 입력 전 줄을 눌러도 입력 화면이 열리면 안 되고, 올리는 중 사진에는 휴지통이 없어야 한다 (Task 8 테스트).

---

### Task 1: 공통 입력칸 크기·단위 옵션

**Files:**
- Modify: `lib/core/widgets/app_text_field.dart`
- Modify: `lib/dev/widget_catalog_screen.dart` (AppTextField 옆에 `xl+cm`, `lg+g`, `md+cm` 예시)
- Test: `test/core/widgets/app_text_field_test.dart` (새 파일)

**Interfaces:**
- Produces: `enum AppTextFieldSize { md, lg, xl }`, `AppTextField({..., AppTextFieldSize size = AppTextFieldSize.md, String? unit})`. `assert(unit == null || suffixIcon == null)`.

- [ ] Step 1: 테스트 작성
  - `단위는 칸 안 오른쪽에 늘 보인다` — 폭 300 칸, `hint: '길이', unit: 'cm'`, 비어 있고 포커스 없음 → `find.text('cm')` 1개, 그 가운데 x > 150, TextField 사각형 안.
  - `xl 은 h1, lg 는 h2 크기로 숫자와 안내 글씨를 그린다` — EditableText `style.fontSize` 28 / 20, `InputDecoration.hintStyle.fontSize` 28 / 20.
  - `큰 칸의 안내 글씨는 칸 바탕과 다른 색이다` — xl 의 `hintStyle.color == AppColors.textHint`.
  - `unit 과 suffixIcon 은 함께 줄 수 없다` — `throwsAssertionError`.
- [ ] Step 2: `flutter test test/core/widgets/app_text_field_test.dart` → 실패(옵션 없음)
- [ ] Step 3: 구현 — lg: `AppTextStyles.h2`, 세로 여백 `AppSpacing.lg`; xl: `AppTextStyles.h1`, 세로 여백 `AppSpacing.lg`; 가로 여백 `AppSpacing.xl`; 안내 글씨는 같은 글자에 테마 `inputDecorationTheme.hintStyle` 을 덮는다. 단위는 `suffixIcon` 자리에 `Padding(left sm, right xl) + Align(widthFactor 1, heightFactor 1)` 로 `AppTextStyles.body w600 textSecondary`.
- [ ] Step 4: 같은 테스트 + `test/core/design_system_guard_test.dart` + `test/features/phase6/` → 통과

### Task 2: 크게 보며 적는 화면

**Files:**
- Create: `lib/features/catch_box/presentation/widgets/catch_photo_zoom.dart`
- Test: `test/features/catch_box/catch_photo_zoom_test.dart`

**Interfaces:**
- Consumes: `AppTextField(size: lg, unit:)`
- Produces:
  - `Offset coverPointToPhoto(Offset local, Size box, double aspect)` — 꽉 채워 잘라 보인 사진 위 지점 → 사진 안 0~1 지점(잘림).
  - `Matrix4 zoomOnPhotoPoint({required Offset point, required Size viewport, required double aspect, required double scale, required Offset anchor})` — 화면에 다 보이게 놓은 사진의 `point` 를 `scale` 배로 `anchor` 에 둠. 이동값은 `[-(scale-1)·폭, 0]`, `[-(scale-1)·높이, 0]` 로 자른다.
  - `Future<void> openCatchPhotoZoom(BuildContext context, {required List<CatchBoxItem> items, required List<TextEditingController> controllers, int initialIndex = 0, Offset? focus, double scale = 1})` — 루트 내비게이터에 `fullscreenDialog` 로 연다.
  - `class CatchPhotoZoomScreen` (같은 매개변수). 칸은 넘겨받은 컨트롤러를 그대로 쓴다.
- [ ] Step 1: 테스트 작성
  - `coverPointToPhoto: 2:1 사진을 400×300 칸에 잘라 보이면 가운데는 (0.5,0.5), 왼쪽 끝은 (1/6,0.5)`.
  - `zoomOnPhotoPoint: 가운데를 2배로 키우면 그 점이 anchor 로 간다` / `모서리 점은 가장자리를 넘지 않게 잘린다`.
  - `한 장: 적은 값이 넘겨준 칸에 그대로 들어가고 확인을 누르면 닫힌다` — '1/1' 없음, 버튼 '확인'.
  - `X 로 닫아도 적은 값이 남는다`.
  - `여러 장: 1/3 에서 다음을 누르면 2/3, 칸이 다음 사진 값으로 바뀌고 마지막엔 확인`.
  - `무게 리그면 단위가 g, 안내 글씨가 무게`.
  - `scale 2.5 로 열면 처음부터 커져 있고 안내 글씨가 숨는다` / `1배로 열면 안내 글씨가 보인다`.
  - `키보드가 올라오면 아래 판만 키보드 위로 간다` — `viewInsets.bottom 300` 에서 칸 아래끝 ≤ 화면높이-300, 사진(InteractiveViewer) 사각형은 화면 전체 그대로.
- [ ] Step 2: 실행 → 실패(파일 없음)
- [ ] Step 3: 구현 — `Scaffold(backgroundColor: AppColors.bg, resizeToAvoidBottomInset: false)`, 사진은 `InteractiveViewer(minScale 1, maxScale 5)` + `// 제스처 예외:` `GestureDetector(onTap: 키보드 내림, onDoubleTapDown/onDoubleTap: 1배↔2.5배, 짧게 움직임)`. 처음 배율은 `didChangeDependencies` 에서 한 번(`MediaQuery.sizeOf`, anchor = (폭/2, 높이·0.42)). 비율 값(`item.aspectRatio`)이 없으면 focus 를 버리고 가운데를 키운다. 위: `AppIconButton(x, filled, '닫기')` + 안내 + '{i}/{n}'. 아래 판: `Padding(bottom: viewInsets) → ClipRRect(brTopXl) → ColoredBox(surface1) → SafeArea(top false, minimum bottom xl)` 안에 `AppTextField(size lg, unit, hint, focusNode 유지, inputFormatters: measureInputFormatters())` + `AppButton(lg, '다음'/'확인')`.
- [ ] Step 4: 실행 → 통과

### Task 3: 입력 화면 공통 조각

**Files:**
- Create: `lib/features/catch_box/presentation/widgets/catch_input_parts.dart`
- Test: `test/features/catch_box/catch_input_parts_test.dart`

**Interfaces:**
- Consumes: `openCatchPhotoZoom`, `coverPointToPhoto`
- Produces:
  - `String catchShotTime(CatchBoxItem item)` — 'M.d HH:mm'.
  - `CatchInputLabel(String text, {String? note})`
  - `CatchInputSubmitBar({required String label, required VoidCallback? onPressed, bool loading = false})` — `SafeArea(top false, minimum bottom xl)` + 가로 xl, 위 md 여백, `AppButton(fullWidth)`.
  - `CatchInputPhoto({Key? key, required CatchBoxItem item, required TextEditingController controller})` — 4:3 잘라 보이기, `brLg`, 누르면 1배, 12% 이상 벌리면 2.5배 + 벌린 자리로 확대 화면. 아래 '{시각} 촬영 · 누르면 크게 보여요'. 사진에 `Key('catch-photo')`.
  - `CatchLunkerHint()` — 금색 상 아이콘 + '50cm 이상이면 런커 배지를 받아요'.
- [ ] Step 1: 테스트 — `사진을 누르면 확대 화면이 1배로 열린다` / `두 손가락으로 벌리면 커진 채로 열린다`(scale 2.5, focus 있음) / `목록 안에서 한 손가락으로 끌면 열리지 않는다` / `아래 줄에 찍은 시각과 안내가 보인다` / `라벨 옆에 선택 표시가 보인다`.
- [ ] Step 2: 실행 → 실패
- [ ] Step 3: 구현 — 사진은 `// 제스처 예외:` `GestureDetector(onTap, onScaleStart, onScaleUpdate)`; `pointerCount >= 2 && scale >= 1.12` 이면 한 번만 연다(열려 있는 동안 다시 안 엶).
- [ ] Step 4: 실행 → 통과

### Task 4: 리그 한 장 입력

**Files:** Modify `lib/features/league/presentation/screens/league_catch_screen.dart` · Test `test/features/catch_box/catch_input_test.dart`

- [ ] Step 1: 테스트 고치기 — 리그 3개는 '등록하기'를 누른다. 무게 테스트는 `find.text('무게')`·`find.text('g')`. 새로: `리그: 위쪽 등록 버튼과 장소 칸이 없다`(`find.text('등록')`, `find.text('장소')` 없음).
- [ ] Step 2: 실행 → 실패
- [ ] Step 3: 구현 — 앱바 X + '조과 등록'/리그 이름(bodySm textSecondary), 본문 `Column[Expanded(ListView(onDrag 키보드 내림)), CatchInputSubmitBar('등록하기')]`, `CatchInputPhoto`, `CatchInputLabel('길이'|'무게')` + `AppTextField(size xl, unit cm|g, hint '0.0'|'0')`, 길이면 `CatchLunkerHint`, `CatchInputLabel('메모', note '선택')` + `AppTextField(hint '쓴 루어, 물때 같은 걸 적어 두세요', maxLines 3)`. 저장 로직 그대로.
- [ ] Step 4: 실행 → 통과

### Task 5: 개인 한 장 입력

**Files:** Modify `lib/features/my_league/presentation/screens/personal_catch_screen.dart` · Test `test/features/catch_box/catch_input_test.dart`

- [ ] Step 1: 테스트 고치기 — '조과 기록하기' → '등록하기'. 사진 누르기 테스트는 확대 화면이 열린 걸 보고 '닫기'로 닫은 뒤 등록. 새로: `개인 기록: 좌표 숫자가 보이지 않고 장소·메모에 선택 표시`(`find.textContaining('36.9')` 없음, `find.text('선택')` 2개) / `개인 기록: 확대 화면에서 적은 길이로 등록된다`(44.5).
- [ ] Step 2: 실행 → 실패
- [ ] Step 3: 구현 — Task 4 모양 + 장소: `CatchInputLabel('장소', note '선택')` + `AppTextField(hint '예) 대호만', prefixIcon mapPin textSecondary, suffixIcon: 가져오는 중이면 작은 원, 아니면 AppIconButton(locate, sm, '현재 위치'))`. 제목 아래 '개인 기록'. 스낵 문구 해요체.
- [ ] Step 4: 실행 → 통과

### Task 6: 여러 장 입력

**Files:** Modify `lib/features/my_league/presentation/screens/personal_catch_batch_screen.dart` · Test `test/features/catch_box/catch_input_test.dart`

- [ ] Step 1: 테스트 고치기 — '1건 등록하기'→'1장 등록하기', '2건 등록하기'→'2장 등록하기'. 새로: `일괄: 아무것도 안 적으면 "길이를 입력해 주세요"로 꺼져 있다` / `일괄: 목록에서 빼는 X 가 없다`(툴팁 '목록에서 제외' 없음) / `일괄: 두 번째 사진을 눌러 확대 화면에서 적으면 그 칸에 들어가고 장수가 바뀐다`('2/3' → 41 → 다음 → '3/3' → 확인 → '1장 등록하기').
- [ ] Step 2: 실행 → 실패
- [ ] Step 3: 구현 — 앱바 X + '조과 {n}장 등록'/'개인 기록'. 줄: `AppTappable(사진 52, brSm)` → `openCatchPhotoZoom(items, controllers, initialIndex: i)` 뒤 `setState`, 옆 `AppTextField(hint '길이', unit 'cm')`. 안내 한 줄, `AppSpacing.huge` 뒤 장소·메모(둘 다 note '선택 · 모든 사진에 같이 들어가요'), 아래 `CatchInputSubmitBar`. `_PhotoViewer`·`_remove` 삭제.
- [ ] Step 4: 실행 → 통과

### Task 7: 찍은 직후 창

**Files:** Modify `capture_saved_sheet.dart`, `capture_flow.dart` · Test `test/features/catch_box/capture_sheets_test.dart`

**Interfaces:** `showCaptureSavedSheet(BuildContext, {required CaptureTarget target, required List<CatchBoxItem> shots})` (count 대신 shots, 사진은 `shots.last`).

- [ ] Step 1: 테스트 고치기 — 띄우는 화면을 `ProviderScope(catchBoxStoreProvider → 임시 폴더 저장소)` 로 감싸고 보관함에 넣은 항목을 넘긴다. '보관함에 저장했어요', 'T백곡지 · 이번에 1장', 버튼 ['바꾸기','한 장 더 찍기','길이 입력','완료'], `CatchBoxPhoto` 의 item id == 마지막 장. 장수 테스트는 '이번에 3장'.
- [ ] Step 2: 실행 → 실패
- [ ] Step 3: 구현 + `capture_flow.dart` 에서 `shots: shots` 로 넘김.
- [ ] Step 4: 실행 → 통과

### Task 8: 보관함

**Files:** Modify `lib/features/catch_box/presentation/catch_box_screen.dart` · Test `test/features/catch_box/catch_box_screen_test.dart`

**Interfaces:** `catchBoxMeasureText(item)` 입력 전 → '길이 입력 필요'/'무게 입력 필요'. `catchBoxStatusText` 를 `({String text, StatusKind kind}) catchBoxStatus(CatchBoxItem item)` 로 바꾼다(입력 전은 시각만, kind neutral).

- [ ] Step 1: 테스트 고치기/추가
  - 안내 문구 → '앱을 지우면 아직 안 올라간 사진도 함께 지워져요', '입력하기' → '모두 입력'.
  - 상태 문구 → '길이 입력 필요', '다시 시도할게요', '리그가 시작되면 올라가요', '올리기 대기', '이미 올린 사진이에요', `StatusDot` 4개.
  - 지우기 → 처음엔 휴지통 없음, '편집'을 누르면 1개(올리는 중은 없음), 확인 뒤 지움.
  - 스위치 설명 → '올린 사진을 워터마크와 함께 저장해요'.
  - 새로: `편집 중에는 입력 전 줄을 눌러도 열지 않고 완료를 누르면 돌아온다` / `올릴 장수가 버튼에 보인다`('2장 지금 올리기', 없으면 '지금 올리기' 꺼짐) / `입력 전 사진이 한 장뿐인 묶음에는 모두 입력이 없다` / `비어 있으면 편집이 없다`.
- [ ] Step 2: 실행 → 실패
- [ ] Step 3: 구현 — 스펙 "보관함" 그대로. `_GalleryCopyRow` 는 목록 맨 아래(비어 있을 때는 빈 상태 아래).
- [ ] Step 4: 실행 → 통과

### Task 9: 실제 화면 그림 + 전체 확인

- [ ] Step 1: `.superpowers/ui-shots/ui_shots_test.dart` 를 실제 화면으로 그리게 바꿔(보관함·편집·찍은 직후 창·개인/리그 한 장·여러 장·확대 1배/2.5배) 찍고, 시안과 나란히 본다.
- [ ] Step 2: `flutter test` 전체 → 모두 통과, `flutter analyze` → 새 경고 없음.
- [ ] Step 3: 전체 변경을 한 번 더 읽는 검토(스펙 대조, Review Focus 5개).
