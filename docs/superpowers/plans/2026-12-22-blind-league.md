# 블라인드 리그 + 자동 종료 '끝나는 날 23:59' 구현 계획

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** 개설자가 고르는 블라인드 리그(대회가 끝날 때까지 남의 조과·순위를 서버가 숨김)와, 모든 리그의 자동 종료를
끝나는 날 23:59(최소 1시간 뒤)로 늦추는 서버 스위치, 그리고 늦어진 만큼 필요한 막기를 만든다.

**Architecture:** 서버가 진짜 막는다 — `posts` 에 좁히는 읽기 규칙 하나, 순위·집계 함수의 가림, 트리거 몇 개.
자동 종료 시각은 서버 함수 `league_auto_end_at` 하나가 갖고 계산된 칸 `auto_end_at` 으로 앱에 내려준다.
서버 1(블라인드·막기, 시각은 지금 규칙) → 앱 1.0.10 → 서버 2(시각 함수만 23:59 규칙) 순서로 나간다.

**Tech Stack:** Supabase Postgres(마이그레이션 SQL, RLS, plpgsql), Flutter + Riverpod + freezed/json_serializable.

**Spec:** `docs/superpowers/specs/2026-12-22-blind-league-design.md`

## Global Constraints

- 사용자에게 보이는 글은 쉬운 한국어, 기존 화면 말투. 아래 각 작업의 문구를 **그대로** 쓴다.
- 가려짐 = `is_blind AND status = 'in_progress'` (앱: `League.resultsHidden`). 다른 정의를 새로 만들지 않는다.
- 블라인드가 아닌 리그에서 바뀌는 것은 자동 종료 시각, 끝나는 시각 뒤 카메라 버튼·'내 팀' 띠 숨김과 한 줄 안내,
  팀 잠금, 옛 앱 막기, 바뀐 두 문구뿐이다.
- 찍는 흐름(`capture_flow.dart`)에 단계·창을 더하지 않는다.
- 공통 위젯(`AppCard`, `AppListRow`, `AppButton`, `EmptyState`)과 `AppColors`·`AppTextStyles`·`AppSpacing` 만 쓴다.
  `Color(0xFF…)` 금지. 화면 전용 위젯은 그 기능 폴더에 둔다.
- 데이터는 저장소(Repository)로만 읽는다. `select('*')` 금지.
- 스키마 바꾸기는 `/Users/jun/.local/bin/supabase migration new <이름>` 으로 만든 파일로만. 운영 적용은 사용자 허락 뒤.
- SQL 시험은 운영 DB 에 `begin … rollback` 으로만 돌린다(`.superpowers/db.sh`). 비밀번호는 어떤 파일·출력에도 남기지 않는다.
- 트리거 함수는 클라이언트 실행 권한을 회수한다(`20261202060000_revoke_trigger_fn.sql` 과 같은 꼴).
- 파일 전체 `dart format` 금지(손으로 맞춘 파일이 많다). 새 파일만 포맷한다.
- `flutter analyze` 경고 0 (경고도 실패로 본다).
- 커밋 끝줄: `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>`

## Review Focus

1. 화면을 연 채로 블라인드 리그가 끝남(실시간) → 블라인드 탭이 최종 순위로 바뀌고, 5분 묵은 빈 순위가 보이면 안 된다
   (Task 12 `isRevealedBlindLeague` + Task 8 탭 시험).
2. 시작한 블라인드 리그를 수정 화면에서 저장 → `is_blind` 를 아예 보내지 않아 저장이 막히지 않는다
   (Task 10 `blindFieldForSave` 시험).
3. 자정 넘어 끝나는 리그(01:00 종료)를 02:00 에 볼 때 문구 → "오늘 23:59" (Task 7 `formatAutoEnd` 시험).
4. 관리자 여부를 아직 못 받은 순간 → 블라인드 탭으로 그렸다가 받으면 순위 탭으로 바뀐다. 탭 길이가 달라도 화면이
   깨지지 않는다(Task 8 `hidesResultsFor` 시험 + 기존 `_syncTabController`).
5. 블라인드가 아닌 리그의 순위·집계 숫자가 바뀌기 전과 똑같다(Task 2 "블라인드 아님 그대로" 시험).

---

## Task 0: 작업 폴더와 시험 도구

**Files:** (커밋되는 것) `docs/superpowers/specs/2026-12-22-blind-league-design.md`, `docs/superpowers/plans/2026-12-22-blind-league.md`
(무시되는 것) `.superpowers/pw.py`, `.superpowers/db.sh`

- [ ] **Step 1:** `git worktree add /Users/jun/Desktop/code/HUK/fishing_competition_wt_blind_league -b feat/blind-league develop`.
  메인 폴더의 커밋 안 된 설계·계획 문서 두 개를 새 폴더로 **옮기고**(메인에서는 지운다, 나중에 합칠 때 부딪히지 않게)
  메인의 `.env` 를 복사한다. `flutter pub get`.
- [ ] **Step 2:** `.superpowers/pw.py` — 대화 기록
  `/Users/jun/.claude/projects/-Users-jun-Desktop-code-HUK-fishing-competition/6aaca15f-92b5-4e0b-8099-8063be880c77.jsonl`
  에서 "id6770762785" 와 "비번" 이 함께 든 사용자 메시지를 찾아 "비번" 다음 낱말을 표준 출력으로만 내보낸다.
  `.superpowers/db.sh` — `PGPASSWORD="$(python3 …/pw.py)" exec psql "postgresql://postgres.zpcmpfrswlbnqkqrmvxu@aws-1-ap-south-1.pooler.supabase.com:5432/postgres" -v ON_ERROR_STOP=1 "$@"`.
- [ ] **Step 3:** 확인. Run: `.superpowers/db.sh -c "select 1"` → `1`. Run: `flutter test` → 모두 통과(지금 1161개 안팎).
  Run: `flutter analyze` → No issues.
- [ ] **Step 4:** 커밋 `docs: 블라인드 리그 설계·계획`.

---

## Task 1: 블라인드 칸 · 지키기 · 조과 읽기 규칙

**Files:**
- Create: `supabase/migrations/<ts>_blind_league.sql` (`supabase migration new blind_league`)
- Create: `supabase/tests/blind_league_test.sql`

**Interfaces:**
- Produces: `leagues.is_blind boolean not null default false`;
  `public.caller_is_admin() returns boolean` (STABLE, SECURITY DEFINER, `search_path=public`, `auth.uid()` 가 `role='admin'` 인가);
  `public.league_hidden_from_me(p_league_id uuid) returns boolean` (STABLE, SECURITY DEFINER) =
  `coalesce(auth.role(),'') in ('authenticated','anon')` 이고 그 리그가 가려짐이고 `host_id` 가 `auth.uid()` 가 아니고
  `not caller_is_admin()`;
  트리거 `trg_guard_league_blind` (BEFORE UPDATE ON leagues, 함수 `guard_league_blind_change()` 부르는 사람 권한);
  `posts` RESTRICTIVE SELECT 규칙 `"blind league catches hidden while in progress"`.

- [ ] **Step 1: 시험 먼저** — `blind_league_test.sql` 머리: 기존 시험과 같은 `pg_temp.id`, `pg_temp.expect`, 그리고
  `pg_temp.as(code text)` = `set_config('request.jwt.claims', {"sub": id(code), "role":"authenticated"}, true)` +
  `set_config('role','authenticated',true)`. 사람 h(개설자)·a·b(참가자)·o(외부인)·m(관리자, `users.role='admin'` 으로 바꿈),
  리그 L1(블라인드·진행중), L2(블라인드 아님·진행중), L3(블라인드·완료), L4(블라인드·취소), L5(블라인드·모집중).
  조과: a·b 가 L1·L2·L3·L4 에 하나씩(postgres 로 넣는다). 사례(각각 `pg_temp.expect`):
  - 1-1 `as('b')`: L1 에서 a 조과 0건, 자기 것 1건. L2·L3·L4 에서 a 조과 1건씩.
  - 1-2 `as('h')`·`as('m')`: L1 조과 2건. `as('o')`: L1 0건. 익명(`role anon`, claims 없음): L1 0건, L2 2건.
  - 1-3 `league_hidden_from_me`: b→L1 true, h→L1 false, m→L1 false, b→L2·L3·L5 false, postgres(역할 없음)→L1 false.
  - 1-4 지키기: `as('h')` 로 L1 `is_blind=false` → 오류 문장 정확히 '대회가 시작되면 블라인드를 바꿀 수 없어요.';
    L1 `is_blind=true`(같은 값) + `title` 바꾸기 → 통과; L5 `is_blind=false` → 통과.
  - 끝에 `\echo PASS blind_league`.
- [ ] **Step 2: 실패 확인** — Run: `.superpowers/db.sh -c begin -f supabase/migrations/<ts>_blind_league.sql -f supabase/tests/blind_league_test.sql -c rollback`
  (마이그레이션이 빈 파일) Expected: `is_blind` 칸이 없다는 오류로 멈춤.
- [ ] **Step 3: 구현** — 칸, 두 함수, 지키기 트리거(`NEW.is_blind IS DISTINCT FROM OLD.is_blind AND OLD.status <> 'recruiting'`
  이고 `current_user` 가 postgres·supabase_admin 이 아니고 `auth.role()` 이 service_role 이 아니면 거부), 읽기 규칙:
  ```sql
  using (
    league_id is null
    or user_id = (select auth.uid())
    or not exists (select 1 from public.leagues l
                   where l.id = posts.league_id and l.is_blind and l.status = 'in_progress'
                     and l.host_id is distinct from (select auth.uid()))
    or (select public.caller_is_admin())
  )
  ```
  트리거 함수 실행 권한 회수. 파일 머리에 무엇을·왜·되돌리기 주석(기존 마이그레이션 꼴).
- [ ] **Step 4: 통과 확인** — 같은 명령. Expected: `PASS blind_league`.
- [ ] **Step 5: 느려지지 않았나** — 같은 트랜잭션에서 `as('b')` 뒤 `explain analyze select * from get_league_score_ranking(10)`
  을 마이그레이션 없이 한 번, 있이 한 번. Expected: 뒤의 실행 시간이 앞의 2배 이하이고 200ms 미만. 숫자를 원장에 적는다.
- [ ] **Step 6: 커밋** `feat(db): 블라인드 리그 칸과 조과 가리기`

---

## Task 2: 순위와 시즌·프로필 숫자

**Files:** Modify: `supabase/migrations/<ts>_blind_league.sql` · Test: `supabase/tests/blind_league_test.sql`

**Interfaces:**
- Consumes: `league_hidden_from_me(uuid)` (Task 1).
- Produces: `get_league_ranking(p_league_id)` 맨 앞 `IF public.league_hidden_from_me(p_league_id) THEN RETURN; END IF;`.
  `get_league_score_ranking`, `get_user_season_stats`, `get_user_profile_summary`, `get_following_with_max_score` 는
  리그 조과·리그 참가를 읽는 곳마다 `NOT (l.is_blind AND l.status = 'in_progress')` 를 더한다(`leagues` 를 안 붙인 곳은
  NOT EXISTS 로). 본문은 운영의 지금 정의(`pg_get_functiondef`)를 그대로 옮기고 이 조건만 더한다.

- [ ] **Step 1: 시험 먼저** — 2-1 `as('b')`: `get_league_ranking(L1)` 0행; `as('h')`·`as('m')`: 2행; postgres: 2행.
  2-2 L1 을 `completed` 로 바꾼 뒤 `as('b')`: 2행(바꾸기는 postgres 로, 보너스 트리거가 돈다).
  2-3 블라인드 아님 그대로: L2 의 `get_league_ranking` 결과를 마이그레이션 **전**에 임시 표로 떠 두고(시험 파일 맨 앞,
  마이그레이션보다 먼저 도는 별도 파일 `supabase/tests/blind_league_before.sql` 에서) 뒤와 같음을 본다. 집계 네 개도
  사람 a 기준으로 같은 방식.
  2-4 가려진 L1 의 조과는 a 의 `get_user_profile_summary`(리그 점수·최대어·런커 수), `get_user_season_stats`
  (마릿수·최대어·최고 순위), `get_league_score_ranking`, b 가 a 를 팔로우한 `get_following_with_max_score` 에서 빠진다 —
  a 본인으로 불러도(`as('a')`). L1 을 끝내면 들어온다.
- [ ] **Step 2: 실패 확인** — Run: `.superpowers/db.sh -c begin -f supabase/tests/blind_league_before.sql -f supabase/migrations/<ts>_blind_league.sql -f supabase/tests/blind_league_test.sql -c rollback`
  Expected: `FAIL 2-1 …` (지금은 b 에게 1행이 나온다).
- [ ] **Step 3: 구현** — 위 Interfaces 대로 다섯 함수 CREATE OR REPLACE.
- [ ] **Step 4: 통과 확인** — 같은 명령 → `PASS blind_league`.
- [ ] **Step 5: 커밋** `feat(db): 블라인드 리그 순위·시즌 숫자 가리기`

---

## Task 3: 피드 공유 막기와 결과 공개 알림

**Files:** Modify: 같은 마이그레이션 · Test: 같은 시험

**Interfaces:**
- Produces: 트리거 `posts_block_hidden_blind_share` (BEFORE INSERT ON posts, 함수 `block_hidden_blind_share()` 부르는 사람
  권한): `NEW.league_id IS NULL AND NEW.image_url IS NOT NULL` 이고 같은 `user_id`·같은 `image_url` 의 가려진 리그 조과가
  있으면 '블라인드 리그 조과는 대회가 끝난 뒤에 공유할 수 있어요.'.
  트리거 `trg_blind_league_result_notify` (AFTER UPDATE OF status ON leagues, 함수 `on_blind_league_completed()` 소유자
  권한): `NEW.status='completed' AND OLD.status IS DISTINCT FROM 'completed' AND NEW.is_blind` 이면 승인된 참가자마다
  `create_notification(user_id, 'league_result', NEW.host_id, NEW.id, '''' || coalesce(NEW.title,'리그') || '''')`.
  `create_notification` 의 제목 CASE 에 `WHEN 'league_result' THEN '결과 공개'` 한 줄(나머지는 운영 정의 그대로).

- [ ] **Step 1: 시험 먼저** — 3-1 `as('a')` 로 L1 의 자기 조과와 같은 `image_url`, `league_id` 없는 새 글 → 그 문장으로 거부.
  3-2 같은 사진으로 L2 조과 복사 → 들어감. 3-3 `image_url` 이 다른 일반 글 → 들어감. 3-4 L1 끝낸 뒤 같은 복사 → 들어감.
  3-5 L1 을 `completed` 로 → `notifications` 에 `type='league_result'`, `target_id=L1` 이 a·b 에게 한 줄씩, h 에게 없음.
  3-6 L2(블라인드 아님) 완료, L4 취소 → `league_result` 없음. 3-7 이미 완료된 L3 의 제목만 바꿈 → 새 알림 없음.
  3-8 L1 완료 뒤 a·b 의 `rank_bonus_earned_at` 이 채워짐(보너스는 지금처럼 한 번).
- [ ] **Step 2: 실패 확인** — Expected: `FAIL 3-1 …`.
- [ ] **Step 3: 구현** — 위대로. 트리거 함수 실행 권한 회수.
- [ ] **Step 4: 통과 확인** — `PASS blind_league`.
- [ ] **Step 5: 커밋** `feat(db): 블라인드 리그 공유 막기·결과 공개 알림`

---

## Task 4: 자동 종료 시각 함수 · 팀 잠금 · 옛 앱 막기

**Files:** Modify: 같은 마이그레이션 · Test: 같은 시험

**Interfaces:**
- Produces: `public.league_auto_end_at(p_end timestamptz) returns timestamptz` (STABLE, `search_path=public`) =
  `p_end + interval '1 hour'` (서버 1);
  `public.auto_end_at(public.leagues) returns timestamptz` (STABLE SQL, 이름 없는 인자) = `public.league_auto_end_at($1.end_time)`;
  `auto_complete_expired_leagues()` 의 고르기 = `status = 'in_progress' AND NOW() >= public.league_auto_end_at(end_time)`
  (나머지 본문 그대로);
  `lock_team_after_end()` = 지금 조건 **또는** `NOW() >= end_time` 이면 같은 문장 '끝난 대회의 팀은 바꿀 수 없습니다.';
  트리거 `posts_cap_legacy_league_catch` (BEFORE INSERT ON posts, 함수 `cap_legacy_league_catch()` 부르는 사람 권한):
  `current_user` 가 postgres·supabase_admin 이 아니고 `auth.role()` 이 service_role 이 아니고 `NEW.league_id` 가 있으면,
  그 리그가 `in_progress` 이고 `NOW() <= end_time + interval '1 hour'` 일 때만 통과, 아니면
  '대회 조과를 올릴 수 있는 시간이 지났어요.' (오류 코드 기본값 P0001).

- [ ] **Step 1: 시험 먼저** —
  4-1 `league_auto_end_at('2026-12-22 14:00+09')` = `'2026-12-22 15:00+09'`. `select auto_end_at(l) from leagues l where id=L2`
  = `end_time + 1시간`.
  4-2 자동 종료: 진행중 리그 E1(`end_time = now()-2시간`) → `auto_complete_expired_leagues()` 뒤 `completed`;
  E2(`now()-30분`) → 그대로 `in_progress`. (실제 리그도 같은 트랜잭션에서 바뀔 수 있으니 시험 리그만 본다.)
  4-3 팀 잠금: 팀전 리그 T1(진행중, `end_time = now()+1시간`) 에서 `as('h')` 로 a 의 `team_id` 바꾸기 → 됨.
  T2(진행중, `end_time = now()-10분`) → '끝난 대회의 팀은 바꿀 수 없습니다.'. `as('a')` 의 `set_my_league_team(T2,…)` → 같은 문장.
  4-4 옛 앱 막기(`as('a')` 직접 INSERT, `league_id` 있음): 진행중 + `end_time = now()+1시간` → 들어감;
  진행중 + `end_time = now()-30분` → 들어감; 진행중 + `end_time = now()-2시간` → 그 문장; 모집중 → 그 문장; 완료 → 그 문장;
  오류 코드가 42501 이 아님. `league_id` 없는 글 → 들어감.
  4-5 `submit_catch`(기존 시험의 `pg_temp.submit` 꼴, 촬영은 끝나기 전) 로 `end_time = now()-2시간` 진행중 리그 → `created`.
- [ ] **Step 2: 실패 확인** — Expected: `FAIL 4-1 …` (함수 없음).
- [ ] **Step 3: 구현** — 위대로. 트리거 함수 실행 권한 회수.
- [ ] **Step 4: 통과 확인** — `PASS blind_league`.
- [ ] **Step 5: 옛 시험이 그대로인가** — Run, 각각:
  `.superpowers/db.sh -c begin -f supabase/migrations/<ts>_blind_league.sql -f supabase/tests/<기존>.sql -c rollback`
  (`season_kst_midnight_test`, `daily_snapshot_kst_test`, `offline_catch_capture_test`, 그리고
  `block_legacy_catch_insert_test` 는 그 마이그레이션 `-f` 도 함께). Expected: 넷 다 `PASS …`.
- [ ] **Step 6: 커밋** `feat(db): 자동 종료 시각 함수·끝난 뒤 팀 잠금·옛 앱 늦은 올리기 막기`

---

## Task 5: 서버 2 — 자동 종료를 끝나는 날 23:59 로

**Files:**
- Create: `supabase/migrations/<ts>_auto_end_day_end.sql` (`supabase migration new auto_end_day_end`)
- Create: `supabase/tests/auto_end_day_end_test.sql`

**Interfaces:**
- Consumes: `league_auto_end_at` (Task 4).
- Produces: 같은 함수의 본문만 바꾼다:
  `GREATEST(p_end + interval '1 hour', ((p_end AT TIME ZONE 'Asia/Seoul')::date + time '23:59') AT TIME ZONE 'Asia/Seoul')`.
  파일 머리에 "1.0.10 이 두 스토어에 나온 뒤, 사용자가 켜자고 할 때만 운영 적용" 과 되돌리기(서버 1 본문) 주석.

- [ ] **Step 1: 시험 먼저** — 한국 시각으로: 14:00 → 같은 날 23:59; 23:30 → 다음 날 00:30; 23:00 → 다음 날 00:00;
  00:00 → 같은 날 23:59; 01:00 → 같은 날 23:59; 22:58 → 같은 날 23:59.
  자동 종료: 진행중 리그 `end_time = (오늘 한국 날짜 - 2일) 14:00` → 끝남; `end_time = now()-30분` → 그대로.
  `auto_end_at(리그)` 가 같은 값. 끝에 `\echo PASS auto_end_day_end`.
- [ ] **Step 2: 실패 확인** — Run: `.superpowers/db.sh -c begin -f supabase/migrations/<ts>_blind_league.sql -f supabase/migrations/<ts>_auto_end_day_end.sql -f supabase/tests/auto_end_day_end_test.sql -c rollback`
  (두 번째 파일이 비어 있음) Expected: `FAIL 14:00 …`.
- [ ] **Step 3: 구현** — 위 본문.
- [ ] **Step 4: 통과 확인** — `PASS auto_end_day_end`. 서버 1 시험도 서버 2 를 얹은 채 다시 돌려 `PASS blind_league`
  (4-1·4-2 가 23:59 규칙에서도 맞는지 — 맞지 않으면 4-1 은 서버 1 만의 시험으로 남기고 원장에 적는다).
- [ ] **Step 5: 커밋** `feat(db): 자동 종료를 끝나는 날 23시 59분으로 (나중에 켬)`

---

## Task 6: 리그 모델과 읽기 칸

**Files:**
- Modify: `lib/features/league/data/league_model.dart` (+ 생성 파일 `league_model.freezed.dart`, `league_model.g.dart`)
- Modify: `lib/features/league/data/league_repository.dart` (`createLeague`, `getLeague`, `getLeagues`, `getMyJoinedLeagues`, `updateLeague`)
- Modify: `lib/features/my_league/data/my_league_repository.dart` (select 두 곳)
- Test: `test/features/league/league_model_blind_test.dart`, `test/features/league/league_select_columns_test.dart`

**Interfaces:**
- Produces: `League.isBlind` (`@JsonKey(name: 'is_blind') @Default(false) bool`),
  `League.autoEndAt` (`@JsonKey(name: 'auto_end_at') @LocalDateTimeNullableConverter() DateTime?`),
  `bool get resultsHidden => isBlind && status == 'in_progress'`,
  `bool isPastEndTime(DateTime now) => !now.isBefore(endTime)`,
  `bool teamLocked(DateTime now)` = 완료·취소이거나 `isPastEndTime(now)`.
  `LeagueRepository.createLeague({…, bool isBlind = false})` 가 `'is_blind': isBlind` 를 넣고,
  `updateLeague({…, bool? isBlind})` 는 null 이 아닐 때만 `update['is_blind']`.

- [ ] **Step 1: 시험 먼저** —
  `league_model_blind_test.dart`: `fromJson` 에 `is_blind: true`, `auto_end_at: '2026-12-22T14:59:00Z'` → `isBlind` true,
  `autoEndAt == DateTime.parse('2026-12-22T14:59:00Z').toLocal()`; 두 키가 없으면 false·null;
  `resultsHidden`: (블라인드, in_progress) true / (블라인드, recruiting·completed·canceled) false / (아님, in_progress) false;
  `isPastEndTime`: now == endTime → true, 1초 전 → false; `teamLocked`: completed → true, in_progress+지남 → true,
  in_progress+전 → false.
  `league_select_columns_test.dart`(소스 읽기 시험, `test/core/design_system_guard_test.dart` 꼴): 두 저장소 파일에서
  이어 붙은 문자열 조각(`'…'\s*'…'`)을 합친 뒤, `id, host_id, title` 로 시작하는 select 문자열이 정확히 5개이고 모두
  `is_blind` 를 품고, `id, host_id, title, description` 로 시작하는 것(`getLeague`)은 `auto_end_at` 도 품는다.
  `createLeague` 안에 `'is_blind': isBlind`, `updateLeague` 안에 `update['is_blind']` 가 있다.
- [ ] **Step 2: 실패 확인** — Run: `flutter test test/features/league/league_model_blind_test.dart test/features/league/league_select_columns_test.dart`
  Expected: 컴파일 오류(`isBlind` 없음)와 소스 시험 실패.
- [ ] **Step 3: 구현** — 모델 필드·getter, `dart run build_runner build --delete-conflicting-outputs`, select 다섯 곳에
  `is_blind`(getLeague 는 `is_blind, auto_end_at`), 저장소 두 메서드.
- [ ] **Step 4: 통과 확인** — 같은 명령 → All tests passed. `flutter analyze` → No issues.
- [ ] **Step 5: 커밋** `feat(league): 리그에 블라인드·자동 종료 시각 칸`

---

## Task 7: 시각 문구

**Files:**
- Create: `lib/features/league/data/league_end_time.dart`
- Modify: `lib/features/league/presentation/screens/league_manage_screen.dart` (`leagueEndConfirmText` → 함수, 부르는 곳)
- Modify: `lib/features/catch_box/data/league_end_reminder.dart` (`reminderBody`)
- Test: `test/features/league/league_end_time_test.dart`, `test/features/league/league_manage_canceled_test.dart`,
  `test/features/catch_box/league_end_reminder_test.dart`

**Interfaces:**
- Consumes: `League.autoEndAt`, `League.isBlind` (Task 6).
- Produces:
  `String formatAutoEnd(DateTime at, DateTime now)` — 둘 다 로컬. 같은 날 '오늘 HH:mm', 다음 날 '내일 HH:mm', 그 밖 'M/d HH:mm'.
  `String pastEndNotice(DateTime? autoEndAt, DateTime now)` —
  있음·아직: '대회 시간이 끝났어요 · 찍어 둔 사진은 {formatAutoEnd}까지 보관함에서 올릴 수 있어요';
  있음·지남: '대회 시간이 끝났어요 · 곧 마감돼요';
  없음: '대회 시간이 끝났어요 · 찍어 둔 사진은 대회가 마감되기 전에 보관함에서 올려 주세요'.
  `String blindNoticeBody(DateTime? autoEndAt, DateTime now)` — '순위와 조과는 대회가 끝나면 공개돼요' 에, 있으면
  ' · 늦어도 {formatAutoEnd}' 를 붙인다.
  `String leagueEndConfirmText({DateTime? autoEndAt, required bool isBlind, required DateTime now})` —
  '대회를 종료하면 더 이상 조과를 등록할 수 없고\n최종 결과가 확정됩니다.\n\n'
  '인터넷이 안 되는 곳에서 찍어 아직 올리지 못한 참가자가 있을 수 있습니다.\n'
  + (있으면 '종료하지 않아도 {formatAutoEnd}에 자동으로 종료됩니다.\n\n', 없으면 '종료하지 않아도 자동으로 종료됩니다.\n\n')
  + (isBlind 면 '블라인드 리그라서 종료하면 참가자에게 결과가 공개됩니다.\n\n')
  + '지금 종료하시겠습니까?'.
  `reminderBody(int count)` = '올리지 못한 조과 $count건이 있어요. 대회가 마감되기 전에 인터넷 되는 곳에서 낚스타를 열어주세요'.

- [ ] **Step 1: 시험 먼저** — `formatAutoEnd`: (12/22 23:59, now 12/22 15:00) '오늘 23:59'; (12/23 00:30, now 12/22 23:40)
  '내일 00:30'; (12/25 23:59, now 12/22 10:00) '12/25 23:59'; **(12/22 23:59, now 12/22 02:00 — 01:00 에 끝난 리그)
  '오늘 23:59'**. `pastEndNotice` 세 갈래 문장 그대로. `blindNoticeBody` 두 갈래. `leagueEndConfirmText` 네 조합
  (시각 있음/없음 × 블라인드/아님) 문장 그대로 — 기존 시험의 상수 비교를 이것으로 바꾼다. `reminderBody(2)` 새 문장.
- [ ] **Step 2: 실패 확인** — Run: `flutter test test/features/league/league_end_time_test.dart test/features/league/league_manage_canceled_test.dart test/features/catch_box/league_end_reminder_test.dart`
  Expected: 컴파일 오류·문장 불일치.
- [ ] **Step 3: 구현** — 위대로. 리그 관리의 `_endLeague` 는 `leagueDetailProvider` 의 리그 값으로
  `leagueEndConfirmText(autoEndAt: l?.autoEndAt, isBlind: l?.isBlind ?? false, now: DateTime.now())`.
- [ ] **Step 4: 통과 확인** — 같은 명령 → All tests passed.
- [ ] **Step 5: 커밋** `feat(league): 자동 종료 시각 문구를 서버 시각으로`

---

## Task 8: 탭 규칙

**Files:** Modify: `lib/features/league/data/league_detail_tabs.dart`, `lib/features/league/presentation/screens/league_detail_screen.dart`
(`isRankingTabIndex` 를 지우고 아래 함수로) · Test: `test/features/league/league_detail_tabs_test.dart`, `test/features/league/league_team_fix_test.dart`

**Interfaces:**
- Consumes: `League.resultsHidden`, `League.isPastEndTime` (Task 6).
- Produces:
  `enum LeagueDetailTab { team, participants, blind, review, info }`;
  `leagueDetailTabs({…기존, bool hideResults = false})` — `hideResults && status == 'in_progress'` 이면 `[blind, info]`, 아니면 지금 그대로;
  `leagueDetailTabLabel(LeagueDetailTab.blind, _)` = '블라인드';
  `bool showsCatchButton(List<LeagueDetailTab> tabs, int index)` — 범위 안이고 `team`·`participants`·`blind` 일 때 true;
  `bool hidesResultsFor({required League league, required bool isHost, required bool isAdmin})` = `league.resultsHidden && !isHost && !isAdmin`;
  `enum CatchBarMode { none, captureButton, pastEndNotice }`,
  `CatchBarMode catchBarMode({required League league, required bool isApprovedParticipant, required DateTime now})` —
  진행중이 아니거나 승인 참가자가 아니면 none, 끝나는 시각 전이면 captureButton, 지나면 pastEndNotice.

- [ ] **Step 1: 시험 먼저** — `leagueDetailTabs(status:'in_progress', isTeamMode:true, isHost:false, myStatus:'approved', hideResults:true)`
  == `[blind, info]`; 같은 것 `recruiting` → 지금 그대로 `[team, participants, info]`; `completed` → `[team, participants, info]`.
  `showsCatchButton([team, participants, info], 0/1/2)` = true/true/false; `([blind, info], 0/1)` = true/false;
  `([participants, review, info], 0/1)` = true/false; `([info], 5)` = false.
  `hidesResultsFor`: (블라인드 진행중, 개설자) false, (관리자) false, (둘 다 아님) true, (블라인드 아님) false.
  `catchBarMode`: 진행중·승인·전 → captureButton; 진행중·승인·지남(now == endTime) → pastEndNotice; 진행중·대기 → none;
  모집중·승인 → none. `league_team_fix_test.dart` 의 `isRankingTabIndex` 묶음은 `showsCatchButton` 묶음으로 바꾼다.
- [ ] **Step 2: 실패 확인** — Run: `flutter test test/features/league/league_detail_tabs_test.dart test/features/league/league_team_fix_test.dart`
  Expected: 컴파일 오류(`blind`·`showsCatchButton` 없음).
- [ ] **Step 3: 구현** — 위대로. 상세 화면은 `showCatchButton: showsCatchButton(_tabs, _currentTabIndex)` 로 바꾼다.
  `_tabBody` 의 `switch` 에 `blind` 자리는 Task 9 까지 `_InfoTab` 이 아니라 `const SizedBox.shrink()` 로 둔다(컴파일용).
- [ ] **Step 4: 통과 확인** — 같은 명령 → All tests passed. `flutter analyze` → No issues.
- [ ] **Step 5: 커밋** `feat(league): 블라인드 탭 규칙과 끝난 뒤 버튼 규칙`

---

## Task 9: 블라인드 탭과 리그 상세

**Files:**
- Create: `lib/features/league/presentation/widgets/league_blind_tab.dart`
- Modify: `lib/features/league/presentation/screens/league_detail_screen.dart`
- Test: `test/features/league/league_blind_tab_test.dart`, `test/features/league/league_detail_catch_bar_test.dart`

**Interfaces:**
- Consumes: Task 6·7·8 의 것 전부, `leagueUserPostsProvider(leagueId, userId)`, `myParticipantStatusProvider(leagueId)`,
  `leagueTeamsProvider(leagueId)`, `currentUserProvider`, `isAdminUserProvider`, `shouldShowMyTeamBanner`, `LeagueMyTeamBanner`.
- Produces: `class LeagueBlindTab extends ConsumerWidget { const LeagueBlindTab({super.key, required this.league}); }`.
  위에서 아래로: (자율 선택 팀전이고 `shouldShowMyTeamBanner(isSelfPick, isApproved: 참가상태=='approved',
  isPending: =='pending', isEnded: league.teamLocked(now))` 이면) `LeagueMyTeamBanner` →
  `AppCard` 안내(자물쇠 아이콘 `LucideIcons.lock`, 굵은 줄 '블라인드 리그예요', 연한 줄 `blindNoticeBody(league.autoEndAt, now)`) →
  승인·대기 참가자면 '내 조과' 제목과 내 조과 목록(작은 사진, 규칙대로 'NNcm' 또는 'NNg', `held` 면 '보류', `rejected` 면
  '거부'), 없으면 '아직 올린 조과가 없어요'. 줄을 누르면 `context.push(AppRoutes.postDetail, extra: post)`.
  당겨서 새로고침은 내 조과와 팀 목록을 버린다.

- [ ] **Step 1: 시험 먼저** — `league_blind_tab_test.dart` (`ProviderScope` 덮어쓰기: `currentUserProvider`,
  `leagueUserPostsProvider('L1','U1')`, `myParticipantStatusProvider('L1')`, `leagueTeamsProvider('L1')`;
  `MaterialApp(theme: AppTheme.darkTheme)`):
  ① 진행중 블라인드 리그, 승인 참가자, 조과 2개(45cm 승인, 30cm `held`) → '블라인드 리그예요',
  `blindNoticeBody(...)` 문장, '내 조과', '45cm', '30cm', '보류' 가 보인다.
  ② 조과 0개 → '아직 올린 조과가 없어요'. ③ 참가자가 아님(상태 null) → '내 조과' 가 없다.
  ④ 자율 선택 팀전 + 승인 → '내 팀' 띠(`LeagueMyTeamBanner`)가 있다; 끝나는 시각이 지난 리그면 없다.
  `league_detail_catch_bar_test.dart`: `LeagueDetailScreen` 전체 대신 하단을 그리는 부분을 시험할 수 있게
  `@visibleForTesting Widget leagueCatchBar({required CatchBarMode mode, required League league, required DateTime now, required VoidCallback onCapture})`
  를 상세 화면 파일에 꺼내고: captureButton → '조과 사진 등록' 버튼; pastEndNotice → `pastEndNotice(...)` 문장, 버튼 없음;
  none → 아무것도 없음.
- [ ] **Step 2: 실패 확인** — Run: `flutter test test/features/league/league_blind_tab_test.dart test/features/league/league_detail_catch_bar_test.dart`
  Expected: 컴파일 오류.
- [ ] **Step 3: 구현** —
  탭: `hideResults = hidesResultsFor(league: league, isHost: _isHost, isAdmin: ref.watch(isAdminUserProvider).valueOrNull ?? false)` 를
  `leagueDetailTabs` 에 넘기고, `blind` 탭 본문은 `LeagueBlindTab(league: league)`.
  하단: 진행중 갈래를 `catchBarMode(league: league, isApprovedParticipant: status == 'approved', now: DateTime.now())` →
  `leagueCatchBar(...)` 로. 버튼이 보이는 탭 조건(`showCatchButton`)은 그대로 먼저 본다.
  개설자 안내 띠: 블라인드이고 모집중·진행중이며 개설자이거나 관리자면 제목 아래에 '블라인드 리그 · 참가자에게는 순위가 안 보여요'
  (`AppCard` 작은 꼴).
  대회 정보 탭: 블라인드 리그만 `AppListRow(label: '순위 공개', value: '대회가 끝나면 공개')` 를 '공개' 줄 다음에.
- [ ] **Step 4: 통과 확인** — 같은 명령 → All tests passed. `flutter test test/features/league` → 모두 통과.
- [ ] **Step 5: 커밋** `feat(league): 블라인드 탭과 끝난 뒤 한 줄 안내`

---

## Task 10: 만들기·수정 화면 스위치

**Files:** Modify: `lib/features/league/presentation/screens/league_create_screen.dart` · Test: `test/features/league/league_edit_lock_test.dart`

**Interfaces:**
- Consumes: `createLeague(isBlind:)`, `updateLeague(isBlind:)` (Task 6).
- Produces: `bool blindSwitchLocked(String? status)` = `status != null && status != 'recruiting'`;
  `bool? blindFieldForSave({required String? status, required bool value})` = 잠겼으면 null, 아니면 value.
  상태 `_isBlind`(수정이면 `l.isBlind` 로 채움). '공개 리그' 스위치 바로 아래 같은 카드 안에 `SwitchListTile`:
  제목 '블라인드 리그', 설명은 잠기지 않았으면 '대회가 끝날 때까지 순위와 조과를 개설자만 봐요', 잠겼으면
  '대회가 시작되면 바꿀 수 없어요'. 잠기면 `onChanged: null`.

- [ ] **Step 1: 시험 먼저** — `blindSwitchLocked`: null false, 'recruiting' false, 'in_progress'·'completed'·'canceled' true.
  `blindFieldForSave(status:'in_progress', value:true)` null; `(status:'recruiting', value:true)` true; `(status:null, value:false)` false.
- [ ] **Step 2: 실패 확인** — Run: `flutter test test/features/league/league_edit_lock_test.dart` → 컴파일 오류.
- [ ] **Step 3: 구현** — 위대로. 개설은 `isBlind: _isBlind`, 수정은 `isBlind: blindFieldForSave(status: widget.league!.status, value: _isBlind)`.
- [ ] **Step 4: 통과 확인** — 같은 명령 → All tests passed.
- [ ] **Step 5: 커밋** `feat(league): 리그 만들 때 블라인드 고르기`

---

## Task 11: 끝난 뒤 '내 팀' 띠 · 참가자 상세 공유 숨김

**Files:**
- Modify: `lib/features/league/presentation/widgets/league_team_ranking_tab.dart` (`isEnded` 를 `league.teamLocked(DateTime.now())` 로, 참가자 상세로 갈 때 `resultsHidden` 넘김)
- Modify: `lib/features/league/presentation/widgets/league_ranking_tab.dart` (참가자 상세로 갈 때 `resultsHidden` 넘김)
- Modify: `lib/features/league/presentation/screens/league_participant_detail_screen.dart`, `lib/core/router/app_router.dart`
- Test: `test/features/league/participant_share_hidden_test.dart`

**Interfaces:**
- Consumes: `League.teamLocked`, `League.resultsHidden` (Task 6).
- Produces: `LeagueParticipantArgs({…, this.resultsHidden = false})`, `LeagueParticipantDetailScreen({…, this.resultsHidden = false})`,
  `bool canShareCatchToFeed({required bool isMyPost, required bool resultsHidden})` = `isMyPost && !resultsHidden`
  — 조과 메뉴의 '피드에 공유' 를 이 값으로 가린다.

- [ ] **Step 1: 시험 먼저** — `canShareCatchToFeed` 네 조합. 화면 시험(`participant_catch_sort_test.dart` 꼴, 본인 계정으로
  덮어쓰기): `resultsHidden: true` 로 열고 조과 메뉴를 열면 '피드에 공유' 가 없고 '사진 저장' 은 있다; false 면 있다.
- [ ] **Step 2: 실패 확인** — Run: `flutter test test/features/league/participant_share_hidden_test.dart` → 컴파일 오류.
- [ ] **Step 3: 구현** — 위대로, 라우터는 `resultsHidden: args.resultsHidden`.
- [ ] **Step 4: 통과 확인** — 같은 명령 + `flutter test test/features/league` → All tests passed.
- [ ] **Step 5: 커밋** `feat(league): 끝난 뒤 팀 바꾸기 버튼 숨김·블라인드 중 공유 숨김`

---

## Task 12: 결과 공개 알림과 공개 순간 새로 받기

**Files:**
- Modify: `lib/features/notifications/presentation/screens/notification_screen.dart` (`_label` 의 switch 를 최상위 함수로)
- Modify: `lib/core/notifications/notification_banner.dart`, `lib/core/deep_link/deep_link_service.dart`, `lib/features/league/data/league_live_sync.dart`
- Test: `test/features/notifications/notification_label_test.dart`, `test/core/notifications/notification_banner_test.dart`,
  `test/core/deep_link/notification_route_test.dart`, `test/features/league/league_live_sync_test.dart`

**Interfaces:**
- Produces: `@visibleForTesting String notificationLabel(String type, String actor)` (지금 `_label` 과 같은 결과 +
  `'league_result'` → '리그 결과가 공개됐어요'); 배너 아이콘 `'league_result'` → `LucideIcons.trophy`, 보낸 사람 없을 때 제목 '결과 공개';
  `routeFromNotification('league_result', id)` → `'/league/detail/$id'`;
  `bool isRevealedBlindLeague(Map<String, dynamic> row)` = `row['is_blind'] == true && row['status'] == 'completed'` —
  리그 변경 콜백에서 참이면 `invalidateChangedLeague` 뒤에 `ref.invalidate(leagueRankingProvider(id))`.

- [ ] **Step 1: 시험 먼저** — `notificationLabel('league_result', '홍길동')` == '리그 결과가 공개됐어요';
  `('league_start', '홍길동')` == '홍길동님이 리그를 시작했습니다'(그대로). 배너: `type: 'league_result'`, 보낸 사람 이름 없음
  → '결과 공개' 가 보이고 트로피 아이콘. 경로: `routeFromNotification('league_result', uuid)` == `'/league/detail/$uuid'`.
  `isRevealedBlindLeague`: ({is_blind:true, status:'completed'}) true; ({is_blind:true, status:'in_progress'}) false;
  ({is_blind:false, status:'completed'}) false; ({}) false. 기존 "순위는 버리지 않는다" 시험은 그대로 통과해야 한다.
- [ ] **Step 2: 실패 확인** — Run: `flutter test test/features/notifications/notification_label_test.dart test/core/notifications/notification_banner_test.dart test/core/deep_link/notification_route_test.dart test/features/league/league_live_sync_test.dart`
  Expected: 컴파일 오류·불일치.
- [ ] **Step 3: 구현** — 위대로.
- [ ] **Step 4: 통과 확인** — 같은 명령 → All tests passed.
- [ ] **Step 5: 전체 확인** — `flutter analyze` → No issues. `flutter test` → 모두 통과(개수를 원장에 적는다).
- [ ] **Step 6: 커밋** `feat(notifications): 블라인드 리그 결과 공개 알림`

---

## 끝난 뒤 (계획 밖, 사용자에게 묻고 한다)

- 운영 적용: 서버 1 → (허락) → 적용 뒤 읽기 확인(`select is_blind, auto_end_at(l) from leagues l limit 1`, 익명 키로
  `rest/v1/leagues?select=id,is_blind,auto_end_at&limit=1`).
- develop 에 합치기 전에 1.0.9 출시 여부를 묻는다(합치면 1.0.9 에 섞인다).
- 서버 2 는 1.0.10 이 두 스토어에 나온 뒤 사용자가 켜자고 할 때.
