# 스토어용 앱 업데이트 창 Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** 1.0.9 부터 스토어용 앱도 켤 때 새 버전을 확인해 안내/강제 창을 띄우고, '업데이트' 는 스토어 화면을 연다.

**Architecture:** 있는 `AppUpdateService.checkForUpdate()` 의 production 조기 종료를 없애고 3초 제한을 건다. 결과에 '스토어용인지'와 패키지 이름을 실어 창이 스토어 주소를 고르게 한다. 시험용 앱의 설치 파일 경로는 그대로.

**Tech Stack:** Flutter · package_info_plus · url_launcher · Supabase(`app_versions` 표) · 관리자 웹(Next.js)

**Spec:** `docs/superpowers/specs/2026-12-22-store-update-dialog-design.md`

## Global Constraints

- 확인 제한 시간 3초(`Duration(seconds: 3)`), 넘기거나 오류면 `null`(창 없음).
- 문구 그대로: "계속 쓰려면 업데이트가 필요해요." · "앱스토어에서 낚스타를 업데이트해 주세요." · "플레이 스토어에서 낚스타를 업데이트해 주세요."
- 플레이 주소: `https://play.google.com/store/apps/details?id=<packageName>`
- 앱스토어 주소: `https://apps.apple.com/kr/app/%EB%82%9A%EC%8A%A4%ED%83%80-nakstar/id6770762785`
- 기존 파일에 `dart format` 통째로 돌리지 않기(손으로 맞춘 파일). `flutter analyze` 기준 info 13개에서 늘지 않기.
- 커밋·푸시·빌드·설치·관리자 웹 배포는 사용자 요청 시. 운영 production 줄의 `build_number`·`force_update` 는 건드리지 않음.

## Review Focus

1. 인터넷 없는/느린 낚시터에서 켤 때 — 3초 뒤 창 없이 넘어간다(Task 1 시간 초과 시험).
2. 스토어용 안드로이드에서 서버 줄에 설치 파일 주소가 있어도 내려받지 않고 플레이 화면을 연다(Task 2 시험).
3. 스토어 앱이 없거나 열기 실패 — 조용히 끝나지 않고 안내 문구(Task 2 시험).
4. 강제 창은 바깥 누르기·뒤로 가기로 안 닫힌다(Task 2 시험: 바깥 눌러도 남음).
5. 아이폰 `ios_url` 이 비었을 때 — 안내 문구(Task 2 시험).

---

### Task 1: 업데이트 확인 (서비스)

**Files:**
- Modify: `lib/core/services/app_update_service.dart`
- Test: `test/core/services/app_update_service_test.dart`

**Interfaces:**
- Produces: `AppVersionInfo` 에 `final bool storeBuild` (기본 false), `final String packageName` (기본 '').
- Produces: `AppUpdateService(SupabaseClient supabase, {String? env, Future<Map<String, dynamic>?> Function(String env)? fetchRow, Duration timeout = const Duration(seconds: 3)})` — `env`·`fetchRow` 는 시험용 주입, 없으면 지금처럼 dotenv·supabase.

- [ ] **Step 1: 실패하는 시험** — `PackageInfo.setMockInitialValues(packageName: 'com.glution.nakstar', buildNumber: '63', …)`.
  - '스토어용도 서버 빌드가 더 크면 안내 정보를 준다': env production, 줄 build 64·force false·ios_url X → buildNumber 64, storeBuild true, packageName 'com.glution.nakstar', iosUrl X, fetchRow 가 받은 env == 'production'
  - '서버 빌드가 같거나 작으면 null': 63 → null
  - '서버 줄이 없으면 null'
  - '3초 안에 답이 없으면 null' (testWidgets, 끝나지 않는 fetchRow, `pump(3초)` 뒤 null)
  - '오류가 나면 null'
  - '시험용 앱은 storeBuild false': env staging
- [ ] **Step 2: 실행해 실패 확인** — `flutter test test/core/services/app_update_service_test.dart` → 컴파일 오류(없는 매개변수·필드).
- [ ] **Step 3: 구현** — production 조기 종료 삭제, 전체 확인을 `.timeout(timeout)` 로 감싸고 시간 초과·오류는 null.
- [ ] **Step 4: 통과 확인** — 같은 명령 PASS.

### Task 2: 스토어 주소 + 창

**Files:**
- Modify: `lib/core/widgets/update_dialog.dart`
- Test: `test/core/widgets/update_dialog_test.dart`

**Interfaces:**
- Consumes: Task 1 의 `storeBuild`, `packageName`.
- Produces: `String? storeUpdateUrl({required bool isAndroid, required String packageName, String? iosUrl})`
- Produces: `showUpdateDialog(context, info, service, {Future<bool> Function(Uri uri)? launcher})` — 기본은 `launchUrl(uri, mode: LaunchMode.externalApplication)`.

- [ ] **Step 1: 실패하는 시험**
  - 주소: 안드로이드 → 플레이 주소 · 아이폰 주소 있음 → 그 주소 · 아이폰 null/빈 값 → null · 안드로이드 패키지 이름 빈 값 → null
  - 강제 창: 강제 줄 보임, '나중에' 없음, 바깥 눌러도 창 남음
  - 안내 창: '나중에' 보임, 강제 줄 없음
  - 스토어용·아이폰(`TargetPlatformVariant.only(TargetPlatform.iOS)`)·주소 있음 → 그 주소로 열고 안내 창 닫힘
  - 스토어용·아이폰·주소 없음 → "앱스토어에서 낚스타를 업데이트해 주세요."
  - 스토어용·안드로이드·서버 줄에 설치 파일 주소 있음 → 플레이 주소로 열기(내려받기 아님)
  - 강제 + 스토어 열기 → 창 남음
  - 열기 실패(launcher false) → 안드로이드 "플레이 스토어에서 낚스타를 업데이트해 주세요."
- [ ] **Step 2: 실행해 실패 확인** — `flutter test test/core/widgets/update_dialog_test.dart` → 컴파일 오류.
- [ ] **Step 3: 구현** — 스토어용이면 `defaultTargetPlatform` 으로 주소 골라 열기, 시험용 경로는 그대로.
- [ ] **Step 4: 통과 확인** — 같은 명령 PASS, `flutter analyze` info 13, 전체 `flutter test` 통과.

### Task 3: 서버 표 `ios_url` + 관리자 공유 링크

**Files:**
- Modify: `admin/src/components/DeepLinkRedirect.tsx` (APP_STORE_URL)
- 운영 DML(파일 없음): `update public.app_versions set ios_url = '<앱스토어 주소>' where env = 'production';`

- [ ] **Step 1: 확인 질의** — production 줄 ios_url 이 null(지금 값) → 바꾼 뒤 앱스토어 주소, build_number 49·force_update false 그대로.
- [ ] **Step 2: 관리자 웹** — APP_STORE_URL 을 앱스토어 주소로, 자리표시자 주석 삭제. `npx tsc --noEmit` 오류 없음, `next build` 통과.
- [ ] **Step 3: 커밋·배포** — 사용자 요청 시.
