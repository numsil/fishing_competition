# 시즌 한국 시각 수정 — 구현 계획

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** 시즌과 관리자 '하루'가 한국 시각 0시에 바뀌게 한다(서버 + 관리자 웹).

**Architecture:** 서버에 한국 시각 시즌 도우미 `season_range` 를 두고 시즌을 쓰는 다섯 함수가 그것을 쓴다. 보너스 시즌은 `LEAST(보너스 받은 시각, 리그 종료 시각)`. 하루 기록 함수와 크론은 한국 날짜로, 관리자 웹은 한국 날짜 도우미로 하루를 자른다.

**Tech Stack:** Postgres(Supabase, pg_cron 1.6.4), psql, Next.js 16(관리자 웹), Node 25 타입 제거 실행.

**Spec:** `docs/superpowers/specs/2026-12-22-season-kst-midnight-design.md`

## Global Constraints

- DB 비밀번호는 어떤 파일·문서·메모에도 쓰지 않는다. 명령의 `PGPASSWORD` 로만 넘긴다.
- 운영 주소: `postgresql://postgres.zpcmpfrswlbnqkqrmvxu@aws-1-ap-south-1.pooler.supabase.com:5432/postgres`. 시험은 `-v ON_ERROR_STOP=1 -c 'begin' -f … -c 'rollback'`, 적용은 `-v ON_ERROR_STOP=1 -1 -f <마이그레이션>`.
- 다섯 함수의 이름·인자·반환형·권한은 그대로. 바뀌는 곳은 시즌 경계와 보너스 시즌뿐.
- 기존 점수 불변. 적용 전 해시(2026-12-22 03:31 UTC): league2026 `0ee2782ae022f3e281644eee8d71a836`(51), personal2026 `a7ba138f28ab50779e7979d50ffe16a7`(15), profile `52e131dc647ee66909307431551feccc`(55), season_stats `9cd6b96b96e6c4ffa239bea9d07ade44`(55), following `f9f57795b17229f75054877d8754fbb1`(90).
- 커밋·푸시(관리자 웹 메인 푸시 = 배포 포함)는 사용자가 요청할 때만.
- 시험 아이디는 16진수 코드만(`pg_temp.id('e1')` 처럼) — 기존 시험과 같은 방식.

## Review Focus

1. 로그인 안 한 사람이 순위 화면을 열 때 `season_range` 실행 권한 — Task 1 시험에서 anon 역할로 순위 함수를 부른다.
2. 연도를 지정한 지난·다음 시즌 조회 — `season_range(2027)` 경계를 Task 1 시험에서 확인한다.
3. 관리자 웹을 한국 시간 컴퓨터에서 돌릴 때 — Task 3 확인 스크립트를 `TZ=UTC`, `TZ=Asia/Seoul` 두 번 돌린다.
4. 하루 기록 크론 — 실행 사용자 postgres 그대로, 일정만 `55 14 * * *` 인지 Task 2 시험에서 확인한다.
5. 보너스 받은 시각이 빈 행 — 운영 0건(보너스 96건 모두 시각 있음). `LEAST` 는 NULL 을 건너뛰어 종료 시각을 쓴다.

---

### Task 1: 시즌 경계 + 보너스 시즌 (서버)

**Files:**
- Create: `supabase/tests/season_kst_midnight_test.sql`
- Create: `supabase/migrations/<타임스탬프>_season_kst_midnight.sql` (`/Users/jun/.local/bin/supabase migration new season_kst_midnight`)

**Interfaces:**
- Produces: `public.season_range(p_year integer DEFAULT NULL, p_now timestamptz DEFAULT now()) RETURNS TABLE(season_start timestamptz, season_end timestamptz)` — STABLE, `search_path=public`.

- [ ] **Step 1: 실패하는 시험 쓰기** — 되돌리는 묶음 안에서 가짜 사용자 e1(개설자)·e2(측정 대상)·e3(e2 팔로워), 종료된 리그 f1(종료 12/31 23:30 KST, e2 보너스 3, 받은 시각 1/1 09:30 KST)·f2(시작 1/1 01:00, 종료 1/1 07:00 KST, e2 보너스 5, 받은 시각 1/1 08:00 KST), e2 조과 d1 개인 기록 50cm 12/31 23:30 KST, d2 개인 기록 45cm 1/1 00:30 KST, d3 f1 조과 40cm 12/31 23:00 KST, d4 f2 조과 55cm 1/1 01:30 KST. 개인 기록은 넣은 뒤 승인으로 바꾼다. 점수는 넣은 행의 score 를 읽어 기대값을 만든다. 확인:
  - 개인 순위 2026 = s(d1), 2027 = s(d2)
  - 리그 순위 2026 = s(d3)+3, 2027 = s(d4)+5
  - 프로필(지금 = 2026 시즌): league_score = s(d3)+3, angler_score = s(d1)
  - 내 시즌 현황: total_fish_count = 1, max_fish_length = 40
  - 팔로잉 점수(e3 → e2) = GREATEST(s(d3)+3, s(d1))
  - `season_range(NULL, '2026-12-31 14:59:59+00')` 시작 = `2025-12-31 15:00+00`, `season_range(NULL, '2026-12-31 15:00+00')` 시작 = `2026-12-31 15:00+00`, `season_range(2027)` = [`2026-12-31 15:00+00`, `2027-12-31 15:00+00`)
  - anon 역할로 `get_league_score_ranking(10, 2026)` 이 오류 없이 돈다
  - 끝에 `\echo PASS season_kst_midnight`
- [ ] **Step 2: 운영 함수 그대로 돌려 실패 확인** — `-c 'begin' -f <시험> -c 'rollback'`. Expected: `FAIL 개인 순위 2026 …`(1/1 00:30 조과가 2026 에 섞임).
- [ ] **Step 3: 마이그레이션 쓰기** — `season_range` + 다섯 함수 `CREATE OR REPLACE`(운영 정의를 그대로 옮기고 시즌 CTE/변수만 `season_range(...)` 로, 보너스 세 곳은 `JOIN leagues` 후 `LEAST(lp.rank_bonus_earned_at, l.end_time)` 로).
- [ ] **Step 4: 마이그레이션 + 시험을 되돌리는 묶음에서** — Expected: `PASS season_kst_midnight`.
- [ ] **Step 5: 운영 적용** — `-1 -f <마이그레이션>`. Expected: 오류 없음.
- [ ] **Step 6: 적용 뒤 확인** — 시험만 되돌리는 묶음에서 다시 → PASS. 해시 다섯 개가 Global Constraints 값과 같다.
- [ ] **Step 7: 커밋** — 사용자 요청 시.

### Task 2: 관리자 하루 기록 (서버)

**Files:**
- Create: `supabase/tests/daily_snapshot_kst_test.sql`
- Create: `supabase/migrations/<타임스탬프>_daily_snapshot_kst.sql`

- [ ] **Step 1: 실패하는 시험 쓰기** — 가짜 사용자 e1 의 일반 글을 '오늘 한국 0시 30분'에 넣고 `record_daily_snapshot()` 실행. 확인: 그 행의 `snapshot_date` = 한국 오늘 날짜, `posts_today` = 한국 오늘 0시~내일 0시 사이 글 수(직접 센 값), 크론 `record_daily_snapshot_job` 일정 = `55 14 * * *`. 끝에 `\echo PASS daily_snapshot_kst`.
- [ ] **Step 2: 운영 그대로 돌려 실패 확인** — Expected: `FAIL posts_today …`.
- [ ] **Step 3: 마이그레이션 쓰기** — `record_daily_snapshot` 의 `v_today` 를 `(now() AT TIME ZONE 'Asia/Seoul')::date`, 하루 범위를 `v_today::timestamp AT TIME ZONE 'Asia/Seoul'` ~ 다음 날로. `cron.alter_job(job_id := (그 이름의 jobid), schedule := '55 14 * * *')`.
- [ ] **Step 4: 되돌리는 묶음에서 PASS 확인**
- [ ] **Step 5: 운영 적용 · Step 6: 적용 뒤 시험 PASS + `cron.job` 일정 확인 · Step 7: 커밋은 사용자 요청 시**

### Task 3: 관리자 웹 '오늘' (admin 저장소)

**Files:**
- Create: `admin/src/lib/kst-day.ts`
- Modify: `admin/src/lib/dashboard-queries.ts:3-16` (지역 도우미 세 개를 새 모듈로 대체, 호출부 그대로)
- Modify: `admin/src/app/dashboard/manual/page.tsx:234` (크론 시각 안내 문구 → 한국 23:55 (UTC 14:55))
- Test: 일회용 확인 스크립트(작업 공간, 커밋 안 함)

**Interfaces:**
- Produces: `kstStartOfDay(d: Date): Date`, `kstDaysAgo(n: number, now?: Date): Date`, `kstIsoDate(d: Date): string` — 한국은 서머타임이 없어 +9시간 고정.

- [ ] **Step 1: 확인 스크립트 쓰기** — `kstStartOfDay(2026-12-31T15:30Z)` = `2026-12-31T15:00:00.000Z`, `kstStartOfDay(2026-12-31T14:59:59Z)` = `2026-12-30T15:00:00.000Z`, `kstIsoDate(2026-12-31T15:30Z)` = `2027-01-01`, `kstIsoDate(2026-12-31T14:59:59Z)` = `2026-12-31`, `kstDaysAgo(1, 2026-12-31T15:30Z)` = `2026-12-30T15:00:00.000Z`.
- [ ] **Step 2: 실행해 실패 확인** — 모듈 없음.
- [ ] **Step 3: `kst-day.ts` 구현, `dashboard-queries.ts` 가 가져다 씀, 안내 문구 수정**
- [ ] **Step 4: `TZ=UTC`, `TZ=Asia/Seoul` 두 번 PASS + `npx tsc --noEmit` 오류 없음**
- [ ] **Step 5: 커밋·메인 푸시(=배포)는 사용자 요청 시**
