# HUK Project Rules

## 🧠 Architecture

UI → Provider → Repository → Supabase

- UI / Provider에서 직접 쿼리 금지
- 모든 데이터 접근은 Repository를 통해서만

---

## Supabase 금지 규칙

- 반복문 안에서 쿼리 금지 (N+1)
- select('*') 사용 금지
- 동일 조건 중복 조회 금지

---

## Supabase 규칙

- 필요한 컬럼만 select
- 관계 데이터는 join(users!inner)
- 동일 데이터는 1회 조회 후 재사용

---

## 성능 규칙 (Egress)

- 집계(COUNT/SUM/RANK/Top N)는 RPC로, 클라 fold/reduce 금지
- 리스트는 항상 .limit() 또는 페이지네이션 (커서 기반 권장)
- 카운트는 `participants(count)` 사용 (ID 배열 length X)
- `ref.watch(authStateProvider)` 직접 X → `.select((a) => a.valueOrNull?.session?.user.id)`
- AppLifecycle.resumed에서 무거운 RPC invalidate 금지 (keepAlive로 자동 갱신)

---

## 캐싱 규칙

- 리스트: 5분 TTL
- 프로필: 3분 TTL
- 유저: keepAlive 유지

---

## Refactoring Rules

- 기존 기능 절대 유지
- 기능 하나에 필요한 파일은 함께 고친다 (어떤 파일을 고칠지는 수정 전 설명에 적는다)

---

## Working Style

- 최소 범위 수정
- 전체 프로젝트 수정 금지
- 분석 후 수정
- **코드 수정 전 항상 사용자 확인**: 어떤 파일을 어떻게 바꿀지 먼저 설명하고 동의 받은 뒤 진행. 분석/조사/검색은 확인 없이 수행 가능. 사용자가 명시적으로 "구현해줘", "수정해줘" 등을 말한 경우는 즉시 진행

---

## Domain Rules

- posts.league_id != null → 리그 전용
- feed/profile 쿼리 → league_id null 필수

---

## UI Rules

- 공통 UI는 core/widgets 사용
- 중복 UI 구현 금지

---

## 공통 위젯 사용 규칙

### 원칙
모든 UI 요소는 `lib/core/widgets/` 의 통합 위젯을 우선 사용한다.
직접 Flutter 기본 위젯(TextField, ElevatedButton, Container 등)을 스타일링하여 쓰는 것을 금지한다.

### 적용 대상 (반드시 통합 위젯 사용)
- 텍스트 입력: `AppTextField` (TextField/TextFormField 직접 사용 금지)
- 버튼: `AppButton` (ElevatedButton/TextButton/OutlinedButton 직접 사용 금지)
- 카드/패널: `AppCard` (Container + BoxDecoration로 카드 직접 만들기 금지)
- 아바타: `UserAvatar` (CircleAvatar 직접 사용 금지)
- 빈 상태: `EmptyState`
- SVG 에셋: `AppSvg` (Image.asset으로 SVG 직접 사용 금지) / lucide_icons는 직접 사용 허용
- 텍스트 스타일: `AppTextStyles` 토큰 사용

### 적용 제외 (통합 위젯 만들지 말 것)
- Padding, SizedBox, Row, Column, Stack 등 레이아웃 프리미티브
- 한 화면에서만 쓰이는 화면 전용 위젯 (해당 screen 폴더에 둘 것)
- 외부 패키지 위젯을 그대로 쓰는 경우 (예: CachedNetworkImage)

### 통합 위젯이 없는 경우
1. 기존 통합 위젯의 props 확장으로 해결 가능한지 먼저 검토
   - 예: AppCard에 variant 추가 vs 새 위젯 만들기 → 변형이면 props 추가 우선
2. props 확장으로 안 되면 새 통합 위젯을 `lib/core/widgets/` 에 추가
3. 새 위젯 추가 시 사용자에게 먼저 확인 후 진행. 임의로 만들지 말 것

### 디자인 토큰
- 색상: `AppColors` 만 사용. `Color(0xFF...)` 하드코딩 금지
- 간격: `AppSpacing` 토큰 사용 권장 (없으면 8의 배수)
- 폰트: `AppTextStyles` 만 사용

### 기존 코드는 고치는 김에 맞춘다
파일을 고칠 때, 그 파일 안에 남은 옛 부품(기본 버튼·입력칸, 직접 적은 색 코드 등)은 통합 위젯·토큰으로 같이 바꾼다. "최소 범위 수정"의 예외다.
- 손대지 않는 파일은 그대로 둔다.
- 바꿀 곳이 많거나 화면 모양이 눈에 띄게 달라지면 먼저 사용자에게 알리고 진행한다.
- 줄어든 만큼 `test/core/design_system_guard_test.dart` 의 래칫 숫자도 낮춘다 (테스트가 알려 준다).

### 카탈로그
모든 통합 위젯은 `lib/dev/widget_catalog_screen.dart` 에 추가하여 시각적으로 검증 가능하게 한다.

## Supabase 스키마 관리

- **SQL Editor에서 직접 DDL 실행 금지** (CREATE/ALTER/DROP 등). 모든 스키마 변경은 마이그레이션 파일로 관리한다.
- 변경 절차:
  1. `/Users/jun/.local/bin/supabase migration new <설명>` 으로 파일 생성
  2. `supabase/migrations/<timestamp>_<설명>.sql` 에 SQL 작성
  3. prod 적용 (Docker 없이 psql 직접 사용):
     ```
     PGPASSWORD='<DB_PW>' psql "postgresql://postgres.zpcmpfrswlbnqkqrmvxu@aws-1-ap-south-1.pooler.supabase.com:5432/postgres" -f supabase/migrations/<파일>.sql
     ```
- DB 비밀번호는 코드/문서에 절대 하드코딩 금지. 사용자가 직접 입력한다.
- 베이스라인 dump: `supabase/migrations/20260508115651_remote_schema.sql` (prod 전체 스키마, 참고용)
- `supabase_old/` 는 구 마이그레이션 백업 폴더 (gitignored, 건드리지 말 것)
- `supabase db push` / `supabase db pull` 은 Docker 필요 → 사용 X. psql 직접 사용
- DML(INSERT/UPDATE/DELETE)은 SQL Editor 사용 가능 (스키마 변경 아님)

---

## Git Rules

- 기본 push는 항상 `develop` 브랜치
- `main` push는 친구들 배포 시에만 (명시적으로 요청할 때만)
- main 배포 순서: `git checkout main → git merge develop → git push origin main → git checkout develop`
- **push는 사용자가 명시적으로 요청할 때만 실행** (코드 수정 후 자동 push 금지)
- **main 배포 시 항상 `pubspec.yaml` 빌드 번호 +1** (예: `1.0.0+6` → `1.0.0+7`). 빌드 번호 안 올리면 GitHub Actions가 같은 태그로 빌드 실패하고 업데이트 팝업이 안 뜸

---

## 버전 규칙 (Versioning)

`pubspec.yaml`의 `version: X.Y.Z+B` = 마케팅 버전(`X.Y.Z`, 사용자에게 보임) + 빌드번호(`+B`, 내부용).

- **스토어 배포 시 마케팅 버전과 빌드번호를 세트로 함께 +1**, 안드로이드·iOS 동일하게 맞춘다.
  - 예: `1.0.1+55` → `1.0.2+56` → `1.0.3+57`
- **빌드번호(+B)는 절대 생략 금지.** 안드로이드 플레이스토어는 versionCode(빌드번호)가 이전보다 커야만 업로드가 되고, 버전명은 정렬에 관여하지 않는다.
- **iOS 앱스토어는 정식 출시마다 마케팅 버전(X.Y.Z)이 반드시 증가해야 한다.** 이미 출시된 버전명(예: `1.0.0`)은 "닫혀서(train closed)" 같은 버전명으로는 새 빌드를 못 올린다 → 업데이트할 땐 무조건 `1.0.1`, `1.0.2` …로 올린다.
- 정리: **배포 = 앞(마케팅) 한 칸 + 뒤(빌드) 한 칸, 둘 다 같이 올리기.** 안드로이드/iOS 버전을 항상 일치시켜 관리한다.
- iOS 앱스토어용 빌드: `flutter build ipa --release` → `build/ios/ipa/*.ipa` 생성 → Transporter 앱으로 업로드 (자동 서명, 팀 `DGQB2M7XR6`, 번들 `com.glution.nakstar`).

---

## Docs Reference

- 디자인 시스템: docs/DESIGN_SYSTEM.md
- 컴포넌트: docs/COMPONENTS.md
- 아키텍처: docs/ARCHITECTURE.md

필요 시 해당 문서를 참고해서 구현한다.