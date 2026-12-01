-- 참가 비밀번호 해시를 권한 없는 별도 테이블로 옮긴다.
--
-- 20261201040000 은 해시를 leagues.join_password 에 두고 이렇게 막았다:
--   REVOKE SELECT (join_password) ON public.leagues FROM anon, authenticated;
-- 이것은 아무 일도 하지 않았다. PostgreSQL 은 테이블 단위 GRANT 가 있으면
-- 컬럼 단위 REVOKE 로 그 컬럼만 빼낼 수 없다 (컬럼 권한은 테이블 권한을
-- 깎는 수단이 아니라, 테이블 권한이 없을 때 따로 주는 수단이다).
-- anon·authenticated 는 leagues 에 arwdDxtm 를 그대로 들고 있었으므로
-- 실측 결과 has_column_privilege(...,'join_password','SELECT') = true,
-- 즉 bcrypt 해시가 모든 클라이언트에 내려가고 있었다. 비밀번호가 '1234'
-- 같은 것이면 오프라인 대조로 바로 풀린다.
--
-- 컬럼만 다시 막으려면 leagues 의 테이블 권한을 걷고 나머지 25개 컬럼에
-- 일일이 GRANT 해야 하고, 컬럼이 하나 늘 때마다 같이 손봐야 한다. 그래서
-- 해시 자체를 **권한을 아무에게도 주지 않은 테이블**로 옮긴다. 테이블이
-- 다르면 테이블 권한도 다르다 — 이쪽이 구조적으로 안전하다.
--
-- has_join_password 는 생성 컬럼(join_password IS NOT NULL)이었으므로
-- 평범한 불리언으로 바꾸고, 비밀 테이블의 트리거가 항상 맞춰 준다.
-- 앱은 이 불리언만 읽으므로 앱 코드는 바뀌지 않는다.
--
-- 되돌리기: 이 마이그레이션은 평문 해시 컬럼을 지운다. 되돌릴 일이 있으면
--   ALTER TABLE public.leagues ADD COLUMN join_password text;
--   UPDATE public.leagues l SET join_password = s.password_hash
--     FROM public.league_join_secrets s WHERE s.league_id = l.id;
--   DROP TABLE public.league_join_secrets CASCADE;

-- ── 비밀 테이블 ─────────────────────────────────────────
CREATE TABLE IF NOT EXISTS public.league_join_secrets (
  league_id     uuid PRIMARY KEY REFERENCES public.leagues(id) ON DELETE CASCADE,
  password_hash text NOT NULL,
  updated_at    timestamptz NOT NULL DEFAULT now()
);

COMMENT ON TABLE public.league_join_secrets IS
  '비번방의 bcrypt 해시. 어떤 클라이언트 롤에도 권한을 주지 않는다 — SECURITY DEFINER 함수로만 읽고 쓴다.';

-- RLS 를 켜고 정책을 하나도 두지 않는다(= 전면 거부). 권한 회수와 RLS,
-- 두 겹으로 막는다.
ALTER TABLE public.league_join_secrets ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON TABLE public.league_join_secrets FROM PUBLIC, anon, authenticated;

-- ── 기존 해시 이전 ──────────────────────────────────────
INSERT INTO public.league_join_secrets (league_id, password_hash)
SELECT id, join_password FROM public.leagues WHERE join_password IS NOT NULL
ON CONFLICT (league_id) DO NOTHING;

-- ── 생성 컬럼 → 평범한 불리언 ───────────────────────────
ALTER TABLE public.leagues DROP COLUMN IF EXISTS has_join_password;
ALTER TABLE public.leagues
  ADD COLUMN has_join_password boolean NOT NULL DEFAULT false;

UPDATE public.leagues l
   SET has_join_password = EXISTS (
         SELECT 1 FROM public.league_join_secrets s WHERE s.league_id = l.id);

COMMENT ON COLUMN public.leagues.has_join_password IS
  '비번방인지 여부만 공개한다. 해시는 league_join_secrets 에 있고 내려가지 않는다.';

-- ── 평문 해시 컬럼 제거 ─────────────────────────────────
ALTER TABLE public.leagues DROP COLUMN IF EXISTS join_password;

-- ── 불리언 동기화 트리거 ────────────────────────────────
CREATE OR REPLACE FUNCTION public.sync_has_join_password()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  IF TG_OP = 'DELETE' THEN
    UPDATE public.leagues SET has_join_password = false WHERE id = OLD.league_id;
    RETURN OLD;
  END IF;
  UPDATE public.leagues SET has_join_password = true WHERE id = NEW.league_id;
  RETURN NEW;
END;
$$;

REVOKE ALL ON FUNCTION public.sync_has_join_password() FROM PUBLIC, anon, authenticated;

DROP TRIGGER IF EXISTS trg_sync_has_join_password ON public.league_join_secrets;
CREATE TRIGGER trg_sync_has_join_password
  AFTER INSERT OR UPDATE OR DELETE ON public.league_join_secrets
  FOR EACH ROW EXECUTE FUNCTION public.sync_has_join_password();

-- ── 비밀번호 설정 (호스트 전용) ─────────────────────────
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
  v_pw   text := btrim(coalesce(p_password, ''));
BEGIN
  SELECT host_id INTO v_host FROM public.leagues WHERE id = p_league_id;
  IF v_host IS NULL THEN
    RAISE EXCEPTION '리그를 찾을 수 없습니다.' USING ERRCODE = 'no_data_found';
  END IF;
  IF v_host <> auth.uid() THEN
    RAISE EXCEPTION '개설자만 참가 비밀번호를 바꿀 수 있습니다.'
      USING ERRCODE = 'insufficient_privilege';
  END IF;

  -- 빈 값이면 비번방을 해제한다.
  IF v_pw = '' THEN
    DELETE FROM public.league_join_secrets WHERE league_id = p_league_id;
    RETURN;
  END IF;

  INSERT INTO public.league_join_secrets (league_id, password_hash)
  VALUES (p_league_id, extensions.crypt(v_pw, extensions.gen_salt('bf')))
  ON CONFLICT (league_id)
  DO UPDATE SET password_hash = EXCLUDED.password_hash, updated_at = now();
END;
$$;

-- ── 비밀번호로 참가 ─────────────────────────────────────
-- 반환값: joined | already | wrong | no_password | full | not_recruiting | not_found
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
  v_me    uuid := auth.uid();
  v_league public.leagues%ROWTYPE;
  v_hash  text;
  v_count int;
BEGIN
  IF v_me IS NULL THEN
    RAISE EXCEPTION '로그인이 필요합니다.' USING ERRCODE = 'insufficient_privilege';
  END IF;

  SELECT * INTO v_league FROM public.leagues WHERE id = p_league_id;
  IF NOT FOUND THEN RETURN 'not_found'; END IF;

  -- 이미 들어가 있으면 비밀번호를 묻지 않는다.
  PERFORM 1 FROM public.league_participants
   WHERE league_id = p_league_id AND user_id = v_me;
  IF FOUND THEN RETURN 'already'; END IF;

  IF v_league.status <> 'recruiting' THEN RETURN 'not_recruiting'; END IF;

  -- 개설자는 자기 방에 비번 없이 들어간다. 자기가 정한 비번을 자기가 다시
  -- 치게 만들 이유가 없다.
  IF v_league.host_id = v_me THEN
    INSERT INTO public.league_participants (league_id, user_id, status)
    VALUES (p_league_id, v_me, 'approved');
    RETURN 'joined';
  END IF;

  SELECT password_hash INTO v_hash
    FROM public.league_join_secrets WHERE league_id = p_league_id;
  IF v_hash IS NULL THEN RETURN 'no_password'; END IF;

  IF extensions.crypt(btrim(coalesce(p_password, '')), v_hash) <> v_hash THEN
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

-- PostgREST 가 컬럼 변경을 알아채게 한다.
NOTIFY pgrst, 'reload schema';
