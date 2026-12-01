-- 비공개 리그를 '비번방' 으로 열 수 있게 한다.
--
-- 지금까지 비공개 리그는 초대받은 사람만 들어갈 수 있었다. 그래서 동호회
-- 단톡방에 리그를 알리고 "비번 1234" 하고 싶어도 한 명씩 초대해야 했고,
-- 더 나쁜 건 **개설자 본인조차 들어갈 방법이 없었다** (상세 화면이 호스트
-- 에게도 '초대받은 사람만 참여할 수 있어요' 를 보여 줬다).
--
-- 설계
-- - 비밀번호는 **선택**이다. 안 걸면 지금까지처럼 초대 전용으로 남는다.
-- - 비밀번호가 맞으면 **바로 참가**(approved)다. 호스트 승인을 또 기다리면
--   비번을 아는 의미가 없다.
-- - 비밀번호는 **해시로만** 저장한다. 앱으로 절대 내려가지 않는다.
--   잊으면 호스트가 새로 정한다 — 원문을 보여 줄 방법은 두지 않는다.
-- - 걸렸는지 여부만 `has_join_password` 로 공개한다. 앱이 참가 버튼을
--   무엇으로 그릴지 정하려면 그것만 알면 된다.
--
-- 되돌리기:
--   DROP FUNCTION public.join_league_with_password(uuid, text);
--   DROP FUNCTION public.set_league_join_password(uuid, text);
--   ALTER TABLE public.leagues DROP COLUMN has_join_password, DROP COLUMN join_password;

-- ── 컬럼 ────────────────────────────────────────────────
ALTER TABLE public.leagues
  ADD COLUMN IF NOT EXISTS join_password text;

ALTER TABLE public.leagues
  ADD COLUMN IF NOT EXISTS has_join_password boolean
  GENERATED ALWAYS AS (join_password IS NOT NULL) STORED;

COMMENT ON COLUMN public.leagues.join_password IS
  'bcrypt 해시. 클라이언트는 읽지도 쓰지도 못한다 — set_league_join_password 로만 바꾼다.';

-- 해시를 읽어 가거나 평문을 직접 써 넣지 못하게 막는다.
REVOKE SELECT (join_password), INSERT (join_password), UPDATE (join_password)
  ON public.leagues FROM anon, authenticated;

-- ── 비밀번호 설정 (호스트 전용) ──────────────────────────
-- 빈 값이면 비밀번호를 없앤다(= 초대 전용으로 되돌린다).
CREATE OR REPLACE FUNCTION public.set_league_join_password(
  p_league_id uuid,
  p_password text
)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, extensions
AS $$
DECLARE
  v_host uuid;
BEGIN
  SELECT host_id INTO v_host FROM public.leagues WHERE id = p_league_id;
  IF v_host IS NULL THEN
    RAISE EXCEPTION '리그를 찾을 수 없습니다.' USING ERRCODE = 'no_data_found';
  END IF;
  IF v_host <> auth.uid() THEN
    RAISE EXCEPTION '개설자만 참가 비밀번호를 바꿀 수 있습니다.'
      USING ERRCODE = 'insufficient_privilege';
  END IF;

  UPDATE public.leagues
     SET join_password = CASE
           WHEN p_password IS NULL OR btrim(p_password) = '' THEN NULL
           ELSE extensions.crypt(btrim(p_password), extensions.gen_salt('bf'))
         END
   WHERE id = p_league_id;
END;
$$;

-- ── 비밀번호로 참가 ─────────────────────────────────────
-- 반환값은 앱이 문구를 고르는 데 쓰는 코드다.
--   joined | already | wrong | no_password | full | not_recruiting | not_found
CREATE OR REPLACE FUNCTION public.join_league_with_password(
  p_league_id uuid,
  p_password text
)
RETURNS text
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, extensions
AS $$
DECLARE
  v_me uuid := auth.uid();
  v_league public.leagues%ROWTYPE;
  v_count int;
  v_existing text;
BEGIN
  IF v_me IS NULL THEN
    RAISE EXCEPTION '로그인이 필요합니다.' USING ERRCODE = 'insufficient_privilege';
  END IF;

  SELECT * INTO v_league FROM public.leagues WHERE id = p_league_id;
  IF NOT FOUND THEN RETURN 'not_found'; END IF;

  -- 이미 들어가 있으면 비밀번호를 묻지 않는다.
  SELECT status INTO v_existing
    FROM public.league_participants
   WHERE league_id = p_league_id AND user_id = v_me;
  IF FOUND THEN RETURN 'already'; END IF;

  IF v_league.status <> 'recruiting' THEN RETURN 'not_recruiting'; END IF;
  IF v_league.join_password IS NULL THEN RETURN 'no_password'; END IF;

  IF extensions.crypt(btrim(coalesce(p_password, '')), v_league.join_password)
     <> v_league.join_password THEN
    RETURN 'wrong';
  END IF;

  -- 정원은 승인된 사람만 센다.
  SELECT count(*) INTO v_count
    FROM public.league_participants
   WHERE league_id = p_league_id AND status = 'approved';
  IF v_league.max_participants > 0 AND v_count >= v_league.max_participants THEN
    RETURN 'full';
  END IF;

  INSERT INTO public.league_participants (league_id, user_id, status)
  VALUES (p_league_id, v_me, 'approved');

  RETURN 'joined';
END;
$$;

REVOKE ALL ON FUNCTION public.set_league_join_password(uuid, text) FROM PUBLIC, anon;
REVOKE ALL ON FUNCTION public.join_league_with_password(uuid, text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.set_league_join_password(uuid, text) TO authenticated;
GRANT EXECUTE ON FUNCTION public.join_league_with_password(uuid, text) TO authenticated;
