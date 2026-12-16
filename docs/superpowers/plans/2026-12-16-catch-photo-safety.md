# 사진 유실 막기 Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** 저장 공간·넣는 찰나 종료·일반 글 실패·안드로이드 글쓰기 카메라·늦은 리그 조과에서 사진이 사라지지 않게 한다.

**Architecture:** 보관함 저장소의 넣기 순서와 켤 때 정리, 촬영 흐름의 안내, 일반 글의 원본 지우는 시점, 앱 시작 때 되찾기 분기, 재시도 간격만 바꾼다.

**Tech Stack:** Flutter 3.41.9, Riverpod 2.6, image_picker 1.2.1, gal 1.9.1, flutter_test

**Spec:** docs/superpowers/specs/2026-12-16-catch-photo-safety-design.md

## Global Constraints

- 보이는 문구는 쉬운 한국어. 새 안내는 해요체, 종료 확인창은 기존 합니다체에 맞춘다.
- `dart format` 을 파일 전체에 돌리지 않는다(손으로 맞춘 파일).
- 화면 규칙 지킴 테스트 유지: features 안 `Colors.*`/`Color(0x…)` 새로 쓰지 않기, `Border.all(` 21개 유지.
- 커밋·푸시·빌드·설치 없음(사용자가 말할 때만).
- 테스트 명령: `flutter test <파일>`; 끝날 때 `flutter test` 전체(시작 기준 1049 통과).

## Review Focus

1. 옮기기가 실패하는 기기(저장소가 다름) → 복사로 넣고 원본 지움. (Task 1 테스트)
2. 앱이 꺼진 시점별 남은 파일(임시 정보만 / 사진+임시 정보 / 고쳐 쓰다 남은 임시) → 켤 때 정리. (Task 1)
3. 압축 실패로 원본이 그대로 돌아온 경우 → 원본을 지우지 않음. (Task 3)
4. 사진첩 권한 거절·저장 실패 → 실패 안내. (Task 4)
5. 30분 지난 표시·미래 시각 표시 → 무효. (Task 4)

---

### Task 1: 보관함 넣기 순서 + 켤 때 마저 끝내기

**Files:**
- Modify: `lib/features/catch_box/data/catch_box_store.dart`
- Test: `test/features/catch_box/catch_box_store_test.dart`

**Interfaces:**
- Produces: `CatchBoxStore({Future<Directory> Function()? baseDir, @visibleForTesting Future<File> Function(File photo, String to)? renamePhoto})`, `bool isDiskFull(Object error)` (top-level).

- [ ] **Step 1: 실패하는 테스트 작성**
  - `add: 정보를 임시 이름으로 먼저 적고, 사진을 옮긴 뒤 제 이름을 붙인다` — renamePhoto 안에서 `{id}.json.tmp` 있음·`{id}.json` 없음 확인 후 실제 rename.
  - `add: 옮기기가 안 되면 복사해서 넣고 원본은 지운다` — renamePhoto 가 FileSystemException → 사진 있음, 원본 없음, `.part` 없음.
  - `add: 사진을 못 넣으면 실패를 알리고 임시 정보도 남기지 않는다` — 없는 원본 → throws, 폴더에 `.json.tmp`·`.json` 없음.
  - `켤 때: 사진과 임시 정보만 남은 항목은 마저 끝내 목록에 다시 보인다`
  - `켤 때: 사진을 옮기기 전에 꺼져 남은 임시 정보는 지운다`
  - `켤 때: 고쳐 쓰다 남은 임시 정보는 지우고 원래 내용을 둔다`
  - `켤 때: 다 못 만든 복사본(.part)은 지운다`
  - `isDiskFull: 저장 공간 부족(오류 번호 28)만 가려낸다`
- [ ] **Step 2: 실패 확인** — Run: `flutter test test/features/catch_box/catch_box_store_test.dart` / Expected: 새 테스트 실패(이름 없음·순서 다름).
- [ ] **Step 3: 구현** — `add` 를 `_serial` 안에서: 임시 정보 쓰기(flush) → `_movePhoto`(rename, 안 되면 `.part` 복사 → rename → 원본 지움; 실패 시 임시 정보 지우고 다시 던짐) → 임시 정보 rename. `_box()` 가 처음 한 번 `_rescue` 실행(오류는 기록만). `isDiskFull`: `FileSystemException` 이고 `osError?.errorCode == 28` 또는 메시지에 `No space left`.
- [ ] **Step 4: 통과 확인** — 같은 명령 / Expected: 전부 통과.

### Task 2: 저장 공간 안내 + 비율은 넣은 뒤에 (촬영 흐름)

**Files:**
- Modify: `lib/features/catch_box/presentation/capture_flow.dart`
- Test: `test/features/catch_box/capture_flow_test.dart`

**Interfaces:**
- Consumes: `isDiskFull` (Task 1)
- Produces: `String catchBoxAddErrorText(Object error)`, `Future<CatchBoxItem> attachAspectRatio(CatchBoxStore store, CatchBoxItem item, {Future<double> Function(File photo) measure = getAspectRatioForUpload})`

- [ ] **Step 1: 실패하는 테스트**
  - `catchBoxAddErrorText: 저장 공간 부족이면 이유와 할 일을 말한다` → `'저장 공간이 부족해서 사진을 넣지 못했어요. 폰 저장 공간을 비워 주세요.'`, 그 밖은 `'사진을 보관함에 넣지 못했어요.'`
  - `attachAspectRatio: 보관함 사진의 비율을 재서 적는다` (measure 가 보관함 사진 경로를 받는지 확인)
  - `attachAspectRatio: 못 재면 그대로 둔다`
- [ ] **Step 2: 실패 확인** — `flutter test test/features/catch_box/capture_flow_test.dart` / Expected: 이름 없음으로 실패.
- [ ] **Step 3: 구현** — 두 함수 추가, `_shoot` 은 비율 없이 넣고 → 실패 시 `catchBoxAddErrorText(e)` → 넣은 뒤 `attachAspectRatio`.
- [ ] **Step 4: 통과 확인** — 같은 명령 / Expected: 통과.

### Task 3: 일반 글 — 글 저장이 끝난 뒤에 원본 지우기

**Files:**
- Create: `lib/features/feed/data/picked_file_cleanup.dart`
- Modify: `lib/features/feed/data/feed_repository.dart` (createPost 이미지 3곳, updatePost 1곳)
- Test: `test/features/feed/data/picked_file_cleanup_test.dart`

**Interfaces:**
- Produces: `Future<void> deleteUploadCopy(File copy, File original)`, `Future<void> deletePickedFiles(Iterable<File> files)`

- [ ] **Step 1: 실패하는 테스트**
  - `deleteUploadCopy: 압축본만 지우고 원본은 둔다`
  - `deleteUploadCopy: 압축에 실패해 원본을 그대로 받았으면 지우지 않는다`
  - `deletePickedFiles: 있는 것은 지우고 없는 것은 넘어간다`
  - `feed_repository: 글 저장이 끝나기 전에는 고른 사진 원본을 지우지 않는다` — 파일 내용에 `m.file.delete()`·`imageFiles[i].delete()`·`imageFile.delete()`·`newImageFiles[i].delete()` 없음, createPost 의 `deletePickedFiles(` 가 `.from('posts').insert(` 뒤, updatePost 의 것이 `.from('posts').update(updates)` 뒤.
- [ ] **Step 2: 실패 확인** — `flutter test test/features/feed/data/picked_file_cleanup_test.dart` / Expected: 실패.
- [ ] **Step 3: 구현** — 루프의 지우기를 `deleteUploadCopy(compressed, 원본)` 로, 고른 원본은 `picked` 에 모아 insert/update 성공 직후 `deletePickedFiles`.
- [ ] **Step 4: 통과 확인** — 같은 명령 / Expected: 통과.

### Task 4: 앱이 꺼져 되찾은 사진 — 조과는 보관함, 글쓰기는 사진첩

**Files:**
- Modify: `lib/core/services/catch_camera_service.dart`, `lib/features/upload/presentation/screens/upload_screen.dart`, `lib/core/presentation/screens/main_screen.dart`
- Test: `test/core/services/catch_camera_service_test.dart`, `test/core/presentation/main_screen_catch_box_test.dart`

**Interfaces:**
- Consumes: `catchBoxAddErrorText`, `attachAspectRatio` (Task 2)
- Produces: `class LostMedia {File file; bool isVideo}`, `sealed class LostRecovery`, `RecoveredCapture extends LostRecovery`, `RecoveredFeedMedia extends LostRecovery {File file; bool isVideo}`, `class FeedCameraMarker {write(DateTime) / read() → DateTime? / clear()}`, `RecoveredFeedMedia? matchLostFeedMedia({required DateTime? openedAt, required LostMedia? lost, required DateTime now, Duration maxAge})`, `CatchCamera.openFeedCamera<T>(Future<T> Function() open)`, `CatchCamera.recover() → Future<LostRecovery?>`, 테스트용 `CatchCamera.feedMarker`·`lostMediaReader`·`saveToGallery`·`debugReset()`.

- [ ] **Step 1: 실패하는 테스트**
  - 짝짓기: 표시+사진 → 사진첩 대상 / 표시 없음 → null / 30분 지난 표시 → null / 미래 표시 → null / 동영상도 대상.
  - 표시 저장소: 쓰기→읽기→지우기, 깨진 파일 null.
  - `openFeedCamera: 카메라가 열려 있는 동안만 표시가 있다`(실패해도 지움).
  - `recover`: 조과 기록+사진 → RecoveredCapture / 글쓰기 표시+동영상 → RecoveredFeedMedia / 조과 기록+동영상 → 조과로 쓰지 않음 / 둘 다 없음 → null, 기록·표시 모두 지움.
  - 메인 화면: `되찾은 글쓰기 동영상은 사진첩에 저장하고 알린다`, `사진첩에 못 넣으면 실패를 알린다`, `되찾은 조과 사진을 저장 공간이 없어 못 넣으면 이유를 알린다`.
- [ ] **Step 2: 실패 확인** — `flutter test test/core/services/catch_camera_service_test.dart test/core/presentation/main_screen_catch_box_test.dart` / Expected: 실패.
- [ ] **Step 3: 구현** — 위 인터페이스. 글쓰기 카메라 두 곳을 `openFeedCamera` 로 감쌈. 메인 화면은 되찾은 종류별로 처리: 조과 → 비율 없이 넣고 `attachAspectRatio`, 실패 시 `catchBoxAddErrorText`; 글쓰기 → `saveToGallery` → `'올리던 사진을 사진첩에 저장해 뒀어요'`/`'올리던 동영상을 사진첩에 저장해 뒀어요'`, 실패 `'올리던 사진을 사진첩에 저장하지 못했어요'`.
- [ ] **Step 4: 통과 확인** — 같은 명령 / Expected: 통과.

### Task 5: 늦은 조과 — 바로 보내기·최대 1분·호스트 안내

**Files:**
- Modify: `lib/features/catch_box/data/catch_box_uploader.dart`, `lib/core/presentation/screens/main_screen.dart`, `lib/features/league/presentation/screens/league_manage_screen.dart`
- Test: `test/features/catch_box/catch_box_uploader_test.dart`, `test/core/presentation/main_screen_catch_box_test.dart`, `test/features/league/league_manage_canceled_test.dart`

**Interfaces:**
- Produces: `backoffFor` 30초 → 1분에서 멈춤, `const String leagueEndConfirmText`

- [ ] **Step 1: 실패하는 테스트**
  - `backoffFor: 30초 다음부터는 1분에서 멈춘다` (기존 10분 테스트를 바꿈)
  - 메인 화면: `켤 때와 다시 열 때는 기다리지 않고 바로 보낸다` (force 기록)
  - `leagueEndConfirmText: 아직 못 올린 참가자와 자동 종료를 알린다`
- [ ] **Step 2: 실패 확인** — 세 파일 / Expected: 실패.
- [ ] **Step 3: 구현** — 간격 함수, 메인 화면 두 곳 `force: true`, 종료 확인창 문구 상수화.
- [ ] **Step 4: 통과 확인** — 세 파일 + 마지막에 `flutter test` 전체, `flutter analyze` 새 경고 없음.
