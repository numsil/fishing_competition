# 보관함 여러 장 한꺼번에 지우기 Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** 보관함 '편집'(줄마다 휴지통)을 '선택'(여러 장 골라 한 번에 지우기)으로 바꾼다.

**Architecture:** 데이터 쪽에 여러 장 지우기 한 함수를 두고(폰에서 지우기 → 결과를 바로 돌려줌, 서버 사진 정리는 한 번에 묶어 뒤에서), 서버 쪽 한 장짜리 두 동작을 여러 장짜리로 바꾼다. 화면은 고르기 상태(고른 촬영 ID 모음)를 들고 줄·묶음 제목·아래 버튼을 바꾼다.

**Tech Stack:** Flutter 3.41, Riverpod 2.6, supabase_flutter (postgrest `inFilter`), flutter_test.

**Spec:** `docs/superpowers/specs/2026-12-15-catchbox-multi-delete-design.md`

## Global Constraints

- 커밋은 사용자가 요청할 때만 — 이 계획에는 커밋 단계가 없다.
- 바뀌는 파일: `lib/features/catch_box/data/catch_submit_repository.dart`, `lib/features/catch_box/data/catch_box_actions.dart`, `lib/features/catch_box/presentation/catch_box_screen.dart`, 테스트 3개(`catch_box_actions_test.dart`, `catch_box_screen_test.dart`, `catch_box_uploader_test.dart` 의 가짜 서버).
- 디자인 규칙: 색·글자·간격·모서리·아이콘 크기는 `AppColors`/`AppTextStyles`/`AppSpacing`/`AppRadius`/`AppIconSize` 만. `AppButton` 은 `fullWidth` 를 꼭 적는다. 누르기는 `AppTappable`(GestureDetector·InkWell 금지). `Colors.*`·숫자 아이콘 크기 금지. 파괴적 버튼은 `AppButtonVariant.danger`.
- 서버: 필요한 열만(`select('capture_id')`), 여러 개는 `.inFilter`, `.limit(ids.length)`. 반복문 안에서 서버 조회 금지.
- 화면 문구(그대로): '선택' / '취소' / '모두 선택' / '선택 해제' / '사진을 선택하세요' / '{n}장 지우기' / 확인 제목 '{n}장을 보관함에서 지울까요?'(한 장: '보관함에서 지울까요?') / 확인 내용 '이 사진들은 올라가지 않고 폰에서도 지워져요. 되돌릴 수 없어요.'(한 장: '이 사진은 올라가지 않고 폰에서도 지워져요. 되돌릴 수 없어요.') / 확인 버튼 '지우기' / 알림 '{n}장을 지웠어요', '{k}장은 올리는 중이라 못 지웠어요'(둘 다면 '{n}장을 지웠어요 · {k}장은 올리는 중이라 못 지웠어요').

## Review Focus

1. 고르는 중에 고른 사진이 올라가기 시작하거나 목록에서 빠짐 — 장수와 지울 대상에서 빠져야 한다 (Task 2 테스트 6).
2. 고른 뒤 확인을 누르기 전에 올라가기 시작함 — 지우지 않고 '올리는 중이라 못 지웠어요' (Task 1 테스트 4, Task 2 테스트 12).
3. 신호가 약함 — 폰에서 지우기는 바로 끝나고 서버 정리를 기다리지 않는다 (Task 1 테스트 6).
4. 글을 만든 응답만 잃은 사진 — 서버 사진을 지우면 안 된다 (Task 1 테스트 1).
5. '취소' 뒤 다시 '선택', 보관함이 비었다 다시 생김 — 고른 것이 남지 않는다 (Task 2 테스트 7·8).

---

### Task 1: 여러 장 지우기 (데이터)

**Files:**
- Modify: `lib/features/catch_box/data/catch_submit_repository.dart` (`CatchSubmitApi`·`CatchSubmitRepository`)
- Modify: `lib/features/catch_box/data/catch_box_actions.dart`
- Modify: `lib/features/catch_box/presentation/catch_box_screen.dart` (휴지통 한 장 지우기가 새 함수를 쓰게만)
- Test: `test/features/catch_box/catch_box_actions_test.dart`, `catch_box_uploader_test.dart`·`catch_box_screen_test.dart` 의 가짜 서버

**Interfaces:**
- Produces:
  - `CatchSubmitApi.savedCaptureIds(List<String> captureIds) → Future<Set<String>>` — 서버에 글이 있는 촬영 ID. 빈 목록이면 서버를 부르지 않고 `{}`. 확인 못 하면 예외.
  - `CatchSubmitApi.discardPhotos(List<String> imageUrls) → Future<void>` — 한 번에 지운다(`removePostStorageFiles(imageUrls:)`). 빈 목록이면 부르지 않는다. 예외 없음.
  - (지움) `isCaptureSaved`, `discardPhoto`, `deleteCatchBoxItem`.
  - `typedef CatchBoxDeleteResult = ({int deleted, int busy, Future<void> cleanup});`
  - `deleteCatchBoxItems(CatchBoxStore store, CatchSubmitApi api, List<CatchBoxItem> items) → Future<CatchBoxDeleteResult>` — 하나씩 `removeIf(올리는 중이 아님)`. `deleted` = 이번에 지운 수, `busy` = 올리는 중이라 남긴 수(이미 없던 것은 어느 쪽에도 안 셈). 돌아올 때 폰에서는 다 지워져 있다. `cleanup` = 올려 둔 사진이 있는 것만 모아 `savedCaptureIds` 한 번 → 글 없는 것만 `discardPhotos` 한 번. 확인 실패면 사진을 남기고 끝(예외 없음).

- [ ] **Step 1: 실패하는 테스트 — `group('deleteCatchBoxItems')`** (가짜 서버는 부른 목록을 통째로 적고, `gate` 로 확인을 붙잡을 수 있다)
  1. '여러 장을 지우고, 올려 둔 사진은 서버에 한 번만 묻고 글 없는 것만 한 번에 지운다' — a(url1)·b(url2)·c(입력 전), `saved={b}` → `deleted 3, busy 0`, `await cleanup` 뒤 묻기 `[[a,b]]`, 지우기 `[[url1]]`, 보관함 빔.
  2. '서버에 확인할 수 없으면(인터넷 없음) 사진을 남긴다' — 확인이 SocketException → `cleanup` 이 예외 없이 끝남, 지우기 없음, 보관함 빔.
  3. '올린 사진이 없으면 서버를 부르지 않는다'.
  4. '올리는 중이면 지우지 않고 busy 로 센다' — a(올리는 중)·b(실패) → `deleted 1, busy 1`, a 만 남음.
  5. '이미 없는 사진은 세지 않는다' — 미리 지운 a → `deleted 0, busy 0`.
  6. '서버 확인을 기다리지 않고 돌아온다' — `gate` 를 안 열어도 함수가 끝나고 보관함이 비어 있다. 열면 `cleanup` 이 지우기를 부른다.
  7. (저장소) `CatchSubmitRepository(가짜 주소 클라이언트).savedCaptureIds([])` → `{}`, `discardPhotos([])` 는 예외 없이 끝남(서버를 부르면 주소가 없어 실패한다).

- [ ] **Step 2: 돌려서 실패 확인** — Run: `flutter test test/features/catch_box/catch_box_actions_test.dart` · Expected: 컴파일 실패(`deleteCatchBoxItems`·`savedCaptureIds` 없음).

- [ ] **Step 3: 구현** — 위 Interfaces 대로. 가짜 서버 두 곳(업로더·화면 테스트)의 한 장짜리 두 함수를 여러 장짜리로 바꾼다. 화면 `_BoxRow._delete` 는 `deleteCatchBoxItems(..., [item])` 를 부르고 `unawaited(r.cleanup)`, `r.busy > 0` 이면 지금 문구('올리는 중이라 지금은 지울 수 없어요').

- [ ] **Step 4: 통과 확인** — Run: `flutter test test/features/catch_box/` · Expected: 모두 통과.

### Task 2: 화면 — '선택'으로 골라 한 번에 지우기

**Files:**
- Modify: `lib/features/catch_box/presentation/catch_box_screen.dart`
- Test: `test/features/catch_box/catch_box_screen_test.dart`

**Interfaces:**
- Consumes: Task 1 `deleteCatchBoxItems`, `CatchBoxDeleteResult`.
- Produces: 화면 상태 `_selecting`(bool)·`_picked`(촬영 ID 모음)·`_deleting`(bool). 고를 수 있음 = `status != uploading`. 휴지통·`AppIconButton` 은 화면에서 빠진다.

- [ ] **Step 1: 실패하는 테스트** ('편집' 테스트 5개를 '선택'으로 바꾸고 새로 더한다. 고르기 표시는 `Semantics`/`find.byKey(ValueKey('pick-<id>'))` 로 찾는다)
  1. '선택을 누르면 줄마다 동그라미, 아래는 "사진을 선택하세요"(꺼짐)로 바뀐다' — '촬영하기'·'지금 올리기' 없음.
  2. '줄을 누르면 골라지고 다시 누르면 풀린다' — 둘 고르면 '2장 지우기', 하나 풀면 '1장 지우기'.
  3. '두 장 골라 지우면 확인 뒤 그 두 장만 지우고 고르기가 끝난다' — 제목 '2장을 보관함에서 지울까요?', 남은 것은 안 고른 하나, '2장을 지웠어요', 위는 다시 '선택'.
  4. '한 장이면 확인 문구가 예전 그대로'.
  5. '올라가는 중인 사진은 고를 수 없다' — 표시 없음, 눌러도 '사진을 선택하세요'.
  6. '고르는 중에 고른 사진이 올라가기 시작하면 장수에서 빠진다' (흐름으로 목록 바꾸기).
  7. '고르는 중에 사진이 다 없어지면 고르기를 끝내고, 다시 생겨도 고르기 아님'.
  8. '취소하면 고른 것이 풀린다 — 다시 선택해도 "사진을 선택하세요"'.
  9. '모두 선택은 그 묶음의 고를 수 있는 사진만, 다 골라지면 "선택 해제"'.
  10. '고르는 중에는 거절 사진의 버튼과 "모두 입력"이 숨는다'.
  11. '고르는 중에는 입력 전 줄을 눌러도 입력 화면이 안 열리고, 취소하면 다시 열린다' (길 깐 테스트).
  12. '확인 전에 올라가기 시작한 사진은 지우지 않고 알려 준다' — 저장소에서만 올리는 중으로 바꾸고 지우기 → '1장은 올리는 중이라 못 지웠어요', 그대로 남음.
  13. '비어 있으면 빈 상태, 선택 없음'.

- [ ] **Step 2: 돌려서 실패 확인** — Run: `flutter test test/features/catch_box/catch_box_screen_test.dart` · Expected: 새 테스트 실패('선택' 없음).

- [ ] **Step 3: 구현** — 스펙 "정한 것" 대로. 고른 줄은 `AppColors.info` 옅은 바탕 + 동그라미 체크(`LucideIcons.check`, `AppIconSize.xs`). 올라가는 중인 줄은 `AppTappable(enabled: false)` 의 흐림. 목록이 바뀌면 고를 수 없게 된 ID 를 뺀다. 비면 고르기 끝. 지우는 중에는 버튼이 돌고 다시 눌리지 않는다.

- [ ] **Step 4: 통과 확인** — Run: `flutter test test/features/catch_box/ test/features/phase6/ test/core/design_system_guard_test.dart` 그리고 `flutter test` · Expected: 모두 통과. `flutter analyze` 바뀐 파일 문제 없음.
