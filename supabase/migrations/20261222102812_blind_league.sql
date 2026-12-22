-- 블라인드 리그 + 자동 종료 준비 (서버 1, 앱 1.0.10 보다 먼저 운영에 적용)
--
-- 설계: docs/superpowers/specs/2026-12-22-blind-league-design.md
-- 시험: supabase/tests/blind_league_before.sql → 이 파일 → supabase/tests/blind_league_test.sql
--       (begin … rollback 안에서, 실행 줄은 blind_league_before.sql 맨 위)
--
-- ## 왜
--
-- 개설자가 리그를 만들 때 '블라인드'를 고르면, 대회가 끝날 때까지 남의 조과·순위를
-- 개설자(와 관리자)만 본다. 참가자는 자기 조과만 보고 자기 등수도 모른다.
-- 조과 읽기 규칙 "Posts are viewable by everyone." 이 true 라서 앱에서만 숨기면 폰까지
-- 그대로 내려온다 — 그래서 **서버가** 내주지 않는다. 옛 앱(1.0.8·1.0.9)도 같이 막힌다.
--
-- 가려짐 = is_blind AND status = 'in_progress'. 이 조건은 아래 league_hidden_from_me 와
-- 조과 읽기 규칙, 그리고 집계 함수의 '가려진 리그 빼기'에만 쓴다.
-- 대회 종료(개설자 '대회 종료' 또는 자동 종료) = 결과 공개. 따로 공개 버튼은 없다.
--
-- ## 함정 (보안 점검 기록)
--
-- 소유자 권한(SECURITY DEFINER) 함수·트리거 안에서는 current_user 가 늘 소유자다.
-- 그래서 '부른 사람이 앱 사용자인가'는 auth.role() 로 가리고, 지키기 트리거는 부르는 사람
-- 권한(SECURITY INVOKER)으로 두어 current_user 를 본다.
--
-- ## 되돌리려면 (이 파일의 1 부분)
--
--   DROP POLICY "blind league catches hidden while in progress" ON public.posts;
--   DROP TRIGGER trg_guard_league_blind ON public.leagues;
--   DROP FUNCTION public.guard_league_blind_change();
--   DROP FUNCTION public.league_hidden_from_me(uuid);
--   DROP FUNCTION public.caller_is_admin();
--   ALTER TABLE public.leagues DROP COLUMN is_blind;

-- ── 1-1 칸 ──────────────────────────────────────────────────────────────

ALTER TABLE public.leagues
  ADD COLUMN IF NOT EXISTS is_blind boolean NOT NULL DEFAULT false;

COMMENT ON COLUMN public.leagues.is_blind IS
  '블라인드 리그. 진행중(in_progress)인 동안 남의 조과·순위를 개설자·관리자만 본다. '
  '대회가 시작되면 바꿀 수 없다(trg_guard_league_blind).';

-- ── 1-2 판단 함수 ────────────────────────────────────────────────────────

-- 부른 사람이 관리자인가. users.role 을 읽기 규칙과 상관없이 보려고 소유자 권한이다.
CREATE OR REPLACE FUNCTION public.caller_is_admin()
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path TO 'public'
AS $function$
  SELECT EXISTS (
    SELECT 1 FROM public.users u
    WHERE u.id = auth.uid() AND u.role = 'admin'
  );
$function$;

GRANT EXECUTE ON FUNCTION public.caller_is_admin() TO anon, authenticated;

-- 이 리그의 조과·순위가 부른 사람에게 가려졌는가.
-- 앱 사용자(authenticated·anon)이고, 리그가 블라인드·진행중이고, 개설자도 관리자도
-- 아니면 true. service_role 과 서버 내부 호출(역할 없음, 예: 종료 순간 보너스 계산)은 false.
CREATE OR REPLACE FUNCTION public.league_hidden_from_me(p_league_id uuid)
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path TO 'public'
AS $function$
  SELECT COALESCE(auth.role(), '') IN ('authenticated', 'anon')
     AND EXISTS (
       SELECT 1 FROM public.leagues l
       WHERE l.id = p_league_id
         AND l.is_blind
         AND l.status = 'in_progress'
         AND l.host_id IS DISTINCT FROM auth.uid()
     )
     AND NOT public.caller_is_admin();
$function$;

GRANT EXECUTE ON FUNCTION public.league_hidden_from_me(uuid) TO anon, authenticated;

-- ── 1-3 지키기: 대회가 시작되면 블라인드를 바꿀 수 없다 ──────────────────

-- 개설자는 자기 리그의 아무 칸이나 바꿀 수 있어서(리그 수정 규칙) 트리거로 지킨다.
-- 같은 값을 다시 보내는 건 통과한다(앱의 수정 화면이 모든 칸을 보낸다).
-- SECURITY DEFINER 로 바꾸지 말 것 — current_user 가 postgres 가 되어 늘 통과한다.
CREATE OR REPLACE FUNCTION public.guard_league_blind_change()
RETURNS trigger
LANGUAGE plpgsql
SECURITY INVOKER
SET search_path TO 'public'
AS $function$
BEGIN
  IF NEW.is_blind IS DISTINCT FROM OLD.is_blind
     AND COALESCE(OLD.status, 'recruiting') <> 'recruiting'
     AND current_user NOT IN ('postgres', 'supabase_admin')
     AND COALESCE(auth.role(), '') <> 'service_role' THEN
    RAISE EXCEPTION '대회가 시작되면 블라인드를 바꿀 수 없어요.';
  END IF;
  RETURN NEW;
END;
$function$;

REVOKE EXECUTE ON FUNCTION public.guard_league_blind_change() FROM anon, authenticated, PUBLIC;

DROP TRIGGER IF EXISTS trg_guard_league_blind ON public.leagues;
CREATE TRIGGER trg_guard_league_blind
  BEFORE UPDATE ON public.leagues
  FOR EACH ROW
  EXECUTE FUNCTION public.guard_league_blind_change();

-- ── 1-4 조과 읽기 규칙: 가려진 리그의 남의 조과는 내주지 않는다 ───────────

-- 기존 허용 규칙(true)은 두고 좁히는 규칙(RESTRICTIVE) 하나를 더한다.
-- 시즌 순위처럼 조과를 많이 훑는 함수가 느려지지 않게, 가려진 리그 목록은 줄마다
-- 다시 찾지 않고 한 번만 계산되는 꼴(NOT IN + 상관없는 하위 질의)로 쓴다.
-- 소유자 권한 함수(submit_catch·측정 수정·리그 삭제·피드)와 service_role 은 읽기 규칙을
-- 건너뛰므로 그대로다. 수정·삭제도 이 규칙을 거치지만 본인 글·개설자 심사는 볼 수 있는
-- 사람이라 영향 없다.
DROP POLICY IF EXISTS "blind league catches hidden while in progress" ON public.posts;
CREATE POLICY "blind league catches hidden while in progress"
  ON public.posts
  AS RESTRICTIVE
  FOR SELECT
  TO public
  USING (
    league_id IS NULL
    OR user_id = (SELECT auth.uid())
    OR league_id NOT IN (
      SELECT l.id FROM public.leagues l
      WHERE l.is_blind
        AND l.status = 'in_progress'
        AND l.host_id IS DISTINCT FROM (SELECT auth.uid())
    )
    OR (SELECT public.caller_is_admin())
  );
