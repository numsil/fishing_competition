-- 회원 실명. 리그 시상 때 본인 확인용으로 관리자 대시보드에서만 본다.
--
-- 앱(anon·authenticated)은 이 칸을 읽을 수 없다. users 의 SELECT 권한은
-- 20261201110000_lock_user_columns 에서 공개 컬럼에만 다시 줬기 때문에,
-- 새 칸은 따로 GRANT 하지 않으면 자동으로 막힌다. 대시보드는 service_role
-- 키로 읽는다. 본인 것을 돌려주는 get_my_account_status 에도 넣지 않는다.
--
-- 받는 곳:
--   - 이메일 가입: raw_user_meta_data.real_name → handle_new_user
--   - 구글·애플 가입: complete_social_profile(p_real_name)
-- 필수 여부:
--   - 이메일·구글은 필수. 단 트리거에서는 막지 않는다 — 실명 칸이 없는 옛
--     앱 버전의 이메일 가입까지 실패하게 되기 때문. 앱 화면에서 막는다.
--   - 애플은 선택. 애플 로그인 뒤 이름을 다시 입력하게 하면 앱스토어 심사
--     거절 사유다. complete_social_profile 이 provider 를 보고 판단한다.

-- ── 1) 칸 추가 ──────────────────────────────────────────
ALTER TABLE public.users ADD COLUMN IF NOT EXISTS real_name text;


-- ── 2) 가입 트리거: real_name 추가 ─────────────────────
-- 20261213130208 본문 그대로 + v_real_name.
CREATE OR REPLACE FUNCTION public.handle_new_user()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_is_social boolean;
  v_username text;
  v_real_name text;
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
  v_real_name := NULLIF(LEFT(TRIM(COALESCE(NEW.raw_user_meta_data->>'real_name', '')), 30), '');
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

  -- 소셜 가입: 구글 이름을 닉네임 임시값으로. 추가 입력 화면에서 바꾼다.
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
    real_name,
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
    v_real_name,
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


-- ── 3) 소셜 가입 추가 정보 저장: p_real_name 추가 ──────
-- 인자 목록이 바뀌므로 옛 것(7개)을 지우고 새로 만든다.
DROP FUNCTION IF EXISTS public.complete_social_profile(text, date, text, boolean, text, text, text);

CREATE FUNCTION public.complete_social_profile(
  p_username text,
  p_birth_date date,
  p_gender text,
  p_marketing_agreed boolean,
  p_terms_version text,
  p_privacy_version text,
  p_marketing_version text,
  p_real_name text DEFAULT NULL
)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_uid uuid := auth.uid();
  v_username text := TRIM(COALESCE(p_username, ''));
  v_real_name text := NULLIF(TRIM(COALESCE(p_real_name, '')), '');
  v_is_apple boolean;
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

  -- 실명: 애플 가입자만 선택, 나머지는 필수
  SELECT COALESCE(raw_app_meta_data->>'provider', '') = 'apple'
    INTO v_is_apple
    FROM auth.users WHERE id = v_uid;
  IF v_real_name IS NULL AND NOT COALESCE(v_is_apple, false) THEN
    RAISE EXCEPTION 'real_name_required';
  END IF;
  IF v_real_name IS NOT NULL AND LENGTH(v_real_name) > 30 THEN
    RAISE EXCEPTION 'invalid_real_name';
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

  -- enforce_users_update_columns 가 이 RPC 에서 온 변경만 profile_completed 를 허용한다.
  PERFORM set_config('app.completing_profile', 'on', true);

  UPDATE public.users
  SET username = v_username,
      real_name = v_real_name,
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
REVOKE ALL ON FUNCTION public.complete_social_profile(text, date, text, boolean, text, text, text, text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.complete_social_profile(text, date, text, boolean, text, text, text, text) TO authenticated;

NOTIFY pgrst, 'reload schema';
