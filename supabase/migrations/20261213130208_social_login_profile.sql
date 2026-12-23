-- 구글·애플 로그인으로 가입한 사용자를 위한 준비.
--
-- 이메일 가입은 가입 화면에서 닉네임·생년월일·성별·약관 동의를 받아
-- raw_user_meta_data 로 넘기고, handle_new_user 가 그걸 users 에 넣는다.
-- 구글·애플 로그인은 그 화면을 거치지 않는다. 그런데 handle_new_user 는
-- 약관 동의 시각을 **무조건 NOW()** 로 넣고 있었다 — 그대로 두면 동의한 적
-- 없는 사람이 동의한 것으로 기록된다.
--
-- 그래서:
--   1) users.profile_completed — 가입 정보를 다 받았는지. 기본 true 라
--      기존 회원(130명)은 건드리지 않는다. 기존 회원 중 약관 기록이 비어
--      있는 13명이 있으므로 terms_agreed_at IS NULL 을 기준으로 삼으면 그
--      사람들까지 추가 입력 화면에 걸린다. 그래서 칸을 따로 둔다.
--   2) handle_new_user — provider 가 email 이 아니면 profile_completed=false,
--      약관 동의 시각은 비운다. 닉네임 기본값은 구글 이름(full_name/name).
--   3) get_my_account_status — profile_completed 를 같이 돌려준다
--      (users 의 비공개 컬럼은 이 RPC 로만 읽는다. 20261201110000 참고).
--   4) complete_social_profile — 추가 입력 화면이 부르는 RPC.
--   5) enforce_users_update_columns — 사용자가 REST 로 profile_completed 를
--      직접 바꿔 약관 동의를 건너뛰지 못하게 한다. 4) 의 RPC 만 바꿀 수 있다.

-- ── 1) 칸 추가 ──────────────────────────────────────────
ALTER TABLE public.users
  ADD COLUMN IF NOT EXISTS profile_completed boolean NOT NULL DEFAULT true;


-- ── 2) 가입 트리거 ──────────────────────────────────────
CREATE OR REPLACE FUNCTION public.handle_new_user()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_is_social boolean;
  v_username text;
  v_birth_date date;
  v_gender text;
  v_marketing_agreed boolean;
  v_terms_version text;
  v_privacy_version text;
  v_marketing_version text;
  v_avatar_url text;
  v_user_key text;
  v_candidate text;
  v_suffix int := 2;
BEGIN
  -- 이메일 가입은 provider = 'email'. 구글은 'google', 애플은 'apple'.
  v_is_social := COALESCE(NEW.raw_app_meta_data->>'provider', 'email') <> 'email';

  v_username := NEW.raw_user_meta_data->>'username';
  v_gender := NEW.raw_user_meta_data->>'gender';
  v_marketing_agreed := COALESCE(
    (NEW.raw_user_meta_data->>'marketing_agreed')::boolean,
    false
  );
  v_terms_version := NEW.raw_user_meta_data->>'terms_version';
  v_privacy_version := NEW.raw_user_meta_data->>'privacy_version';
  v_marketing_version := NEW.raw_user_meta_data->>'marketing_version';

  -- birth_date 안전 캐스팅 (잘못된 형식이면 NULL)
  BEGIN
    v_birth_date := (NEW.raw_user_meta_data->>'birth_date')::date;
  EXCEPTION WHEN OTHERS THEN
    v_birth_date := NULL;
  END;

  -- 소셜 가입: 구글 이름을 닉네임 기본값으로. 추가 입력 화면에서 바꾼다.
  IF v_username IS NULL OR LENGTH(TRIM(v_username)) = 0 THEN
    v_username := LEFT(TRIM(COALESCE(
      NULLIF(TRIM(NEW.raw_user_meta_data->>'full_name'), ''),
      NULLIF(TRIM(NEW.raw_user_meta_data->>'name'), ''),
      NULLIF(SPLIT_PART(NEW.email, '@', 1), ''),
      'user_' || SUBSTRING(NEW.id::text, 1, 8)
    )), 20);
  END IF;

  IF v_is_social THEN
    v_avatar_url := COALESCE(
      NULLIF(NEW.raw_user_meta_data->>'avatar_url', ''),
      NULLIF(NEW.raw_user_meta_data->>'picture', '')
    );
  END IF;

  -- user_key 유니크 생성 (같은 닉네임 충돌 시 숫자 접미사)
  v_candidate := v_username;
  LOOP
    EXIT WHEN NOT EXISTS (
      SELECT 1 FROM public.users WHERE user_key = v_candidate
    );
    v_candidate := v_username || v_suffix::text;
    v_suffix := v_suffix + 1;
    IF v_suffix > 1000 THEN
      v_candidate := v_username || '_' || SUBSTRING(NEW.id::text, 1, 6);
      EXIT;
    END IF;
  END LOOP;
  v_user_key := v_candidate;

  INSERT INTO public.users (
    id,
    email,
    username,
    user_key,
    avatar_url,
    birth_date,
    gender,
    terms_agreed_at,
    privacy_agreed_at,
    marketing_agreed_at,
    terms_version,
    privacy_version,
    marketing_version,
    profile_completed
  )
  VALUES (
    NEW.id,
    NEW.email,
    v_username,
    v_user_key,
    v_avatar_url,
    v_birth_date,
    v_gender,
    -- 소셜 가입은 아직 동의 전 — complete_social_profile 이 채운다.
    CASE WHEN v_is_social THEN NULL ELSE NOW() END,
    CASE WHEN v_is_social THEN NULL ELSE NOW() END,
    CASE WHEN NOT v_is_social AND v_marketing_agreed THEN NOW() ELSE NULL END,
    v_terms_version,
    v_privacy_version,
    CASE WHEN v_marketing_agreed THEN v_marketing_version ELSE NULL END,
    NOT v_is_social
  );

  RETURN NEW;
END;
$$;

REVOKE ALL ON FUNCTION public.handle_new_user() FROM PUBLIC, anon, authenticated;


-- ── 3) 본인 계정 상태 RPC ──────────────────────────────
-- 반환 컬럼이 바뀌므로 DROP 후 다시 만든다.
DROP FUNCTION IF EXISTS public.get_my_account_status();

CREATE FUNCTION public.get_my_account_status()
RETURNS TABLE (
  status text,
  is_deleted boolean,
  role text,
  is_verifier boolean,
  location_agreed_at timestamptz,
  email text,
  profile_completed boolean
)
LANGUAGE sql
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT
    u.status,
    u.is_deleted,
    u.role,
    u.is_verifier,
    u.location_agreed_at,
    u.email,
    u.profile_completed
  FROM public.users u
  WHERE u.id = auth.uid();
$$;
REVOKE EXECUTE ON FUNCTION public.get_my_account_status() FROM PUBLIC, anon;
GRANT  EXECUTE ON FUNCTION public.get_my_account_status() TO authenticated;


-- ── 4) 소셜 가입 추가 정보 저장 ────────────────────────
-- 이미 끝낸 사람은 다시 부를 수 없다(약관 동의 시각을 덮어쓰지 않도록).
CREATE OR REPLACE FUNCTION public.complete_social_profile(
  p_username text,
  p_birth_date date,
  p_gender text,
  p_marketing_agreed boolean,
  p_terms_version text,
  p_privacy_version text,
  p_marketing_version text
)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_uid uuid := auth.uid();
  v_username text := TRIM(COALESCE(p_username, ''));
  v_candidate text;
  v_suffix int := 2;
BEGIN
  IF v_uid IS NULL THEN
    RAISE EXCEPTION 'not_authenticated';
  END IF;
  IF LENGTH(v_username) < 2 OR LENGTH(v_username) > 20 THEN
    RAISE EXCEPTION 'invalid_username';
  END IF;
  IF p_gender IS NULL OR p_gender NOT IN ('M', 'F') THEN
    RAISE EXCEPTION 'invalid_gender';
  END IF;
  IF p_birth_date IS NULL OR p_birth_date > (CURRENT_DATE - INTERVAL '14 years') THEN
    RAISE EXCEPTION 'under_14';
  END IF;
  IF COALESCE(p_terms_version, '') = '' OR COALESCE(p_privacy_version, '') = '' THEN
    RAISE EXCEPTION 'consent_required';
  END IF;

  -- user_key 를 새 닉네임 기준으로 다시 만든다 (본인 것은 충돌에서 뺀다)
  v_candidate := v_username;
  LOOP
    EXIT WHEN NOT EXISTS (
      SELECT 1 FROM public.users WHERE user_key = v_candidate AND id <> v_uid
    );
    v_candidate := v_username || v_suffix::text;
    v_suffix := v_suffix + 1;
    IF v_suffix > 1000 THEN
      v_candidate := v_username || '_' || SUBSTRING(v_uid::text, 1, 6);
      EXIT;
    END IF;
  END LOOP;

  -- 5) 의 트리거가 이 RPC 에서 온 변경만 profile_completed 를 허용한다.
  PERFORM set_config('app.completing_profile', 'on', true);

  UPDATE public.users
  SET username = v_username,
      user_key = v_candidate,
      birth_date = p_birth_date,
      gender = p_gender,
      terms_agreed_at = NOW(),
      privacy_agreed_at = NOW(),
      marketing_agreed_at = CASE WHEN p_marketing_agreed THEN NOW() ELSE NULL END,
      terms_version = p_terms_version,
      privacy_version = p_privacy_version,
      marketing_version = CASE WHEN p_marketing_agreed THEN p_marketing_version ELSE NULL END,
      profile_completed = true
  WHERE id = v_uid
    AND profile_completed = false;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'already_completed';
  END IF;
END;
$$;
REVOKE ALL ON FUNCTION public.complete_social_profile(text, date, text, boolean, text, text, text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.complete_social_profile(text, date, text, boolean, text, text, text) TO authenticated;


-- ── 5) users 직접 수정 제한에 profile_completed 추가 ────
-- 기존 본문(라이브 정의) 그대로 + profile_completed 한 줄.
CREATE OR REPLACE FUNCTION public.enforce_users_update_columns()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO 'public'
AS $$
DECLARE
  v_is_admin boolean;
BEGIN
  -- JWT 없는 서버/백필 또는 service_role(엣지 함수)은 통과
  IF auth.role() IS DISTINCT FROM 'authenticated'
     AND auth.role() IS DISTINCT FROM 'anon' THEN
    RETURN NEW;
  END IF;

  -- 기존 관리자는 통과(권한 관리 목적)
  SELECT (role = 'admin') INTO v_is_admin FROM users WHERE id = auth.uid();
  IF COALESCE(v_is_admin, false) THEN
    RETURN NEW;
  END IF;

  -- 일반 사용자: 권한/상태/평판 컬럼 변경 차단
  IF NEW.role               IS DISTINCT FROM OLD.role               THEN RAISE EXCEPTION 'role 변경 불가'; END IF;
  IF NEW.is_verifier        IS DISTINCT FROM OLD.is_verifier        THEN RAISE EXCEPTION 'is_verifier 변경 불가'; END IF;
  IF NEW.status             IS DISTINCT FROM OLD.status             THEN RAISE EXCEPTION 'status 변경 불가'; END IF;
  IF NEW.manner_temperature IS DISTINCT FROM OLD.manner_temperature THEN RAISE EXCEPTION 'manner_temperature 변경 불가'; END IF;
  IF NEW.is_lunker_club     IS DISTINCT FROM OLD.is_lunker_club     THEN RAISE EXCEPTION 'is_lunker_club 변경 불가'; END IF;
  -- 가입 정보 완료 표시는 complete_social_profile 만 바꾼다
  IF NEW.profile_completed IS DISTINCT FROM OLD.profile_completed
     AND COALESCE(current_setting('app.completing_profile', true), '') <> 'on' THEN
    RAISE EXCEPTION 'profile_completed 변경 불가';
  END IF;

  RETURN NEW;
END;
$$;

NOTIFY pgrst, 'reload schema';
