-- 오프라인 조과 촬영·업로드: 촬영 칼럼, submit_catch, 트리거 보강
-- 설계: docs/superpowers/specs/2026-12-14-offline-catch-capture-design.md
--
-- 왜 바꾸나
--   §5-2 촬영 시각은 폰 시계가 아니라 서버가 정한다. 앱은 "찍은 뒤 흐른 시간"
--        (켜진 뒤 흐른 시간 차이)과 폰 시계 차이를 보낸다. 서버는
--        now() − 흐른 시간 으로 촬영 시각을 정한다. 두 차이가 2분 넘게 다르면
--        (재부팅·시계 조작) '확인 안 됨'이고, 리그 조과는 보류(held)로 들어간다.
--   §5-3 사진이 중간에 사라지지 않게, 리그 검사·글 저장·개인 기록 인증 요청을
--        submit_catch 한 번에 한다. 같은 촬영 ID 는 한 번만 받는다.
--   §8   enforce_initial_review_status 가 리그 조과를 무조건 approved 로 바꾸던
--        것을, submit_catch 안에서만 held 로 넣을 수 있게 고친다.
--        작성자가 촬영 칼럼을 직접 써넣거나, 촬영 글의 사진·리그·측정값을
--        바꿔 인증 표시를 꾸미지 못하게 막는다.
--   리그 시작 시각(leagues.started_at): 호스트는 예정보다 일찍 시작할 수 있다.
--        시작한 뒤 찍은 조과가 예정 시작 전이라고 '시간 밖'으로 거절되지 않게,
--        실제로 진행 중이 된 시각을 트리거가 적고 submit_catch 가 쓴다.
--
-- 구버전 앱 영향 없음
--   직접 INSERT 는 지금처럼 들어간다(촬영 칼럼만 비워진다). 리그 조과는 지금처럼
--   approved 다. 앱에는 조과 글 편집 화면이 없어 UPDATE 제한도 영향이 없다.
--
-- 되돌리기
--   DROP FUNCTION public.submit_catch(uuid, uuid, text, text, double precision,
--     numeric, numeric, text, text, numeric, numeric, bigint, bigint, timestamptz);
--   enforce_posts_update_columns 는 20261213142141_fix_posts_update_columns_guard.sql 의
--   정의로, enforce_initial_review_status 는 20260508115651_remote_schema.sql 의 정의
--   (SECURITY INVOKER, SET search_path = public)로 CREATE OR REPLACE 한다.
--   DROP TRIGGER trg_stamp_league_started_at ON public.leagues;
--   DROP FUNCTION public.stamp_league_started_at();
--   ALTER TABLE public.leagues DROP COLUMN started_at;
--   DROP INDEX public.posts_capture_id_unique;
--   ALTER TABLE public.posts DROP COLUMN capture_id, DROP COLUMN captured_at,
--     DROP COLUMN capture_verified;

-- ── 1. 촬영 칼럼 ─────────────────────────────────────────────
ALTER TABLE public.posts
  ADD COLUMN IF NOT EXISTS capture_id uuid,
  ADD COLUMN IF NOT EXISTS captured_at timestamptz,
  ADD COLUMN IF NOT EXISTS capture_verified boolean;

COMMENT ON COLUMN public.posts.capture_id IS
  '낚스타 카메라 촬영 ID (앱이 만든 UUID). submit_catch 만 쓴다. 예전 글은 NULL.';
COMMENT ON COLUMN public.posts.captured_at IS
  '촬영 시각. 확인됨이면 서버 시각 − 흐른 시간, 확인 안 됨이면 폰이 기록한 시각.';
COMMENT ON COLUMN public.posts.capture_verified IS
  '서버가 촬영 시각을 확인했는가 ("낚스타 인증" 표시). submit_catch 만 쓴다.';

CREATE UNIQUE INDEX IF NOT EXISTS posts_capture_id_unique
  ON public.posts (capture_id)
  WHERE capture_id IS NOT NULL;

-- ── 1-1. 리그가 실제로 진행 중이 된 시각 ─────────────────────
ALTER TABLE public.leagues
  ADD COLUMN IF NOT EXISTS started_at timestamptz;

COMMENT ON COLUMN public.leagues.started_at IS
  '실제로 진행 중(in_progress)이 된 시각. 트리거만 쓴다. 이 칼럼 전에 시작한 리그는 NULL.';

-- 진행 중으로 넘어가는 순간 한 번 적고, 그 뒤로는 누구도 바꾸지 못한다
-- (호스트가 손으로 앞당겨 '시간 안' 범위를 넓히지 못하게).
CREATE OR REPLACE FUNCTION public.stamp_league_started_at()
RETURNS trigger
LANGUAGE plpgsql
SECURITY INVOKER
SET search_path TO 'public'
AS $function$
BEGIN
  IF TG_OP = 'INSERT' THEN
    NEW.started_at := CASE WHEN NEW.status = 'in_progress' THEN now() END;
  ELSIF NEW.status = 'in_progress' AND OLD.status IS DISTINCT FROM 'in_progress' THEN
    NEW.started_at := COALESCE(OLD.started_at, now());
  ELSE
    NEW.started_at := OLD.started_at;
  END IF;
  RETURN NEW;
END;
$function$;

DROP TRIGGER IF EXISTS trg_stamp_league_started_at ON public.leagues;
CREATE TRIGGER trg_stamp_league_started_at
  BEFORE INSERT OR UPDATE ON public.leagues
  FOR EACH ROW
  EXECUTE FUNCTION public.stamp_league_started_at();

-- ── 2. INSERT 트리거: 촬영 칼럼은 검증된 경로만, held 는 submit_catch 만 ──
CREATE OR REPLACE FUNCTION public.enforce_initial_review_status()
RETURNS trigger
LANGUAGE plpgsql
SECURITY INVOKER
SET search_path TO 'public'
AS $function$
DECLARE
  -- SECURITY INVOKER 라서 current_user 가 실제 호출자다.
  -- submit_catch(SECURITY DEFINER) 안의 INSERT 는 소유자 postgres 로 잡힌다.
  v_privileged boolean := current_user IN ('postgres', 'supabase_admin')
                          OR auth.role() = 'service_role';
BEGIN
  IF NOT v_privileged THEN
    NEW.capture_id := NULL;
    NEW.captured_at := NULL;
    NEW.capture_verified := NULL;
  END IF;

  IF NEW.is_personal_record = true THEN
    NEW.review_status := 'pending';
  ELSIF v_privileged AND NEW.review_status = 'held' THEN
    NULL;  -- submit_catch 가 촬영 시각을 확인하지 못한 리그 조과
  ELSE
    NEW.review_status := 'approved';
  END IF;
  RETURN NEW;
END;
$function$;

-- ── 3. UPDATE 트리거: 작성자도 촬영 칼럼과 촬영 글의 사진·측정값은 못 바꾼다 ──
CREATE OR REPLACE FUNCTION public.enforce_posts_update_columns()
RETURNS trigger
LANGUAGE plpgsql
SECURITY INVOKER
SET search_path TO 'public'
AS $function$
DECLARE
  v_privileged boolean;
  v_expected   public.posts;
BEGIN
  -- DB 슈퍼유저 / service_role / SECURITY DEFINER RPC 는 통과.
  -- 검증된 경로이고, RPC 안에서는 current_user 가 함수 소유자다.
  IF current_user IN ('postgres', 'supabase_admin')
     OR auth.role() = 'service_role' THEN
    RETURN NEW;
  END IF;

  -- 작성자 본인
  IF auth.uid() = OLD.user_id THEN
    -- review_status 는 검증 절차를 거쳐야 한다.
    IF NEW.review_status IS DISTINCT FROM OLD.review_status THEN
      SELECT (role = 'admin' OR is_verifier = true)
        INTO v_privileged
        FROM users
       WHERE id = auth.uid();

      -- 호스트의 자기 보류 조과도 마찬가지(스스로 풀면 보류가 뜻이 없다).
      -- 앱이 그대로 보여 주도록 한국어로 쓴다. 정지(42501)가 아닌 P0001.
      IF NOT COALESCE(v_privileged, false) THEN
        RAISE EXCEPTION
          '내 조과의 심사 상태는 직접 바꿀 수 없어요. 관리자에게 요청해 주세요.';
      END IF;
    END IF;

    -- 촬영 칼럼은 submit_catch 만 쓴다.
    IF NEW.capture_id IS DISTINCT FROM OLD.capture_id
       OR NEW.captured_at IS DISTINCT FROM OLD.captured_at
       OR NEW.capture_verified IS DISTINCT FROM OLD.capture_verified THEN
      RAISE EXCEPTION
        'Capture columns are written only by submit_catch (USE_SUBMIT_CATCH)';
    END IF;

    -- 낚스타 카메라로 찍은 글은 사진·리그·측정값을 바꿀 수 없다.
    IF OLD.capture_id IS NOT NULL AND (
         NEW.image_url IS DISTINCT FROM OLD.image_url
      OR NEW.image_urls IS DISTINCT FROM OLD.image_urls
      OR NEW.media IS DISTINCT FROM OLD.media
      OR NEW.video_url IS DISTINCT FROM OLD.video_url
      OR NEW.image_hash IS DISTINCT FROM OLD.image_hash
      OR NEW.league_id IS DISTINCT FROM OLD.league_id
      OR NEW.is_personal_record IS DISTINCT FROM OLD.is_personal_record
      OR NEW.length IS DISTINCT FROM OLD.length
      OR NEW.weight IS DISTINCT FROM OLD.weight) THEN
      RAISE EXCEPTION
        'Captured catch photo, league and measures cannot be changed (USE_SUBMIT_CATCH)';
    END IF;
    RETURN NEW;
  END IF;

  -- 비소유자: review_status 하나만 허용한다.
  -- OLD 에 NEW 의 review_status 만 옮겨 담고 나머지가 같은지 통째로 본다.
  -- 컬럼을 열거하지 않으므로 새 컬럼도 자동으로 막힌다.
  v_expected := OLD;
  v_expected.review_status := NEW.review_status;

  IF to_jsonb(NEW) IS DISTINCT FROM to_jsonb(v_expected) THEN
    RAISE EXCEPTION
      'Only review_status can be changed by non-owner (USE_RPC_FOR_MEASURE)';
  END IF;

  RETURN NEW;
END;
$function$;

-- ── 4. submit_catch: 검사 + 글 저장 + 개인 기록 인증 요청을 한 트랜잭션에서 ──
CREATE OR REPLACE FUNCTION public.submit_catch(
  p_capture_id uuid,
  p_league_id uuid,
  p_image_url text,
  p_image_hash text,
  p_aspect_ratio double precision,
  p_length numeric,
  p_weight numeric,
  p_caption text,
  p_location text,
  p_lat numeric,
  p_lng numeric,
  p_mono_elapsed_ms bigint,
  p_wall_elapsed_ms bigint,
  p_device_captured_at timestamptz
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $function$
DECLARE
  v_uid uuid := auth.uid();
  v_existing record;
  v_league record;
  v_verified boolean;
  v_captured_at timestamptz;
  v_review_status text;
  v_post record;
  v_constraint text;
  v_verification_id uuid;
BEGIN
  IF v_uid IS NULL THEN
    RAISE EXCEPTION 'Not authenticated' USING ERRCODE = '28000';
  END IF;

  -- 앱의 handleIfBanned 가 42501 로 정지 계정을 알아본다.
  IF NOT public.is_active_user(v_uid) THEN
    RAISE EXCEPTION '이용이 정지된 계정입니다.' USING ERRCODE = '42501';
  END IF;

  -- 촬영 ID 가 없으면 같은 조과를 두 번 받을 수 있고, 촬영 글 잠금도
  -- 걸리지 않는다. 앱은 늘 보낸다.
  IF p_capture_id IS NULL THEN
    RAISE EXCEPTION 'capture_id is required' USING ERRCODE = '22004';
  END IF;

  -- 이미 받은 촬영 ID: 리그 검사보다 먼저 본다. 응답만 잃은 재시도가
  -- 리그 마감 뒤에 와도 성공해야 사진이 보관함에서 빠진다.
  SELECT id, user_id, review_status, captured_at, capture_verified, created_at
    INTO v_existing
    FROM public.posts
   WHERE capture_id = p_capture_id;
  IF FOUND THEN
    IF v_existing.user_id <> v_uid THEN
      RAISE EXCEPTION 'capture_id belongs to another user';
    END IF;
    RETURN jsonb_build_object(
      'result', 'exists',
      'post_id', v_existing.id,
      'review_status', v_existing.review_status,
      'capture_verified', COALESCE(v_existing.capture_verified, false),
      'captured_at', COALESCE(v_existing.captured_at, v_existing.created_at));
  END IF;

  -- 촬영 시각: 두 차이가 2분 안으로 같으면 확인됨. 재부팅하면 흐른 시간이
  -- 0 부터 다시 시작해 촬영 시각이 늘 실제보다 늦게 나오므로 앞당길 수 없다.
  v_verified := COALESCE(
    p_mono_elapsed_ms >= 0
    AND abs(p_mono_elapsed_ms - p_wall_elapsed_ms) <= 120000, false);
  v_captured_at := CASE
    WHEN v_verified THEN now() - p_mono_elapsed_ms * interval '1 millisecond'
    ELSE COALESCE(p_device_captured_at, now())
  END;

  -- 측정값 범위. 없으면 chk_posts_length 위반 예외가 나서 앱이 같은 항목을
  -- 끝없이 다시 보낸다.
  IF (p_length IS NOT NULL AND (p_length <= 0 OR p_length > 200))
     OR (p_weight IS NOT NULL AND p_weight <= 0) THEN
    RETURN jsonb_build_object('result', 'rejected', 'reason', 'invalid_input');
  END IF;

  IF p_league_id IS NOT NULL THEN
    SELECT id, status, rule, start_time, end_time, started_at
      INTO v_league
      FROM public.leagues
     WHERE id = p_league_id;
    IF NOT FOUND THEN
      RETURN jsonb_build_object('result', 'rejected', 'reason', 'league_closed');
    END IF;

    IF NOT EXISTS (
      SELECT 1 FROM public.league_participants
       WHERE league_id = p_league_id
         AND user_id = v_uid
         AND status = 'approved') THEN
      RETURN jsonb_build_object('result', 'rejected', 'reason', 'not_participant');
    END IF;

    -- 모집 중 리그는 시작되면 다시 받는다(앱이 기다렸다 재전송).
    IF v_league.status = 'recruiting' THEN
      RETURN jsonb_build_object('result', 'rejected', 'reason', 'not_started');
    END IF;
    -- 업로드 마감 = 리그 종료 처리(호스트 종료 버튼 또는 종료 1시간 뒤 자동).
    IF v_league.status IS DISTINCT FROM 'in_progress' THEN
      RETURN jsonb_build_object('result', 'rejected', 'reason', 'league_closed');
    END IF;

    IF v_league.rule = '무게' THEN
      IF COALESCE(p_weight, 0) <= 0 THEN
        RETURN jsonb_build_object('result', 'rejected', 'reason', 'invalid_input');
      END IF;
    ELSIF COALESCE(p_length, 0) <= 0 THEN
      RETURN jsonb_build_object('result', 'rejected', 'reason', 'invalid_input');
    END IF;

    -- 시간 안 = 예정 시작과 실제 시작 중 이른 쪽부터 예정 종료까지.
    -- 호스트가 일찍 시작했으면 그때부터 찍은 조과도 받는다.
    IF v_verified AND (
         v_captured_at < LEAST(v_league.start_time,
                               COALESCE(v_league.started_at, v_league.start_time))
      OR v_captured_at > v_league.end_time) THEN
      RETURN jsonb_build_object('result', 'rejected', 'reason', 'outside_window');
    END IF;

    v_review_status := CASE WHEN v_verified THEN 'approved' ELSE 'held' END;
  ELSE
    v_review_status := 'pending';  -- 개인 기록은 트리거가 pending 으로 정한다
  END IF;

  BEGIN
    INSERT INTO public.posts (
      user_id, league_id, image_url, image_hash, aspect_ratio,
      length, weight, caption, location, lat, lng,
      fish_type, catch_count, is_deleted, is_personal_record, is_lunker,
      review_status, capture_id, captured_at, capture_verified)
    VALUES (
      v_uid, p_league_id, p_image_url, p_image_hash, p_aspect_ratio,
      p_length, p_weight, p_caption, p_location, p_lat, p_lng,
      '배스', 1, false, p_league_id IS NULL, COALESCE(p_length, 0) >= 50,
      v_review_status, p_capture_id, v_captured_at, v_verified)
    RETURNING id, review_status, captured_at, capture_verified INTO v_post;
  EXCEPTION WHEN unique_violation THEN
    GET STACKED DIAGNOSTICS v_constraint = CONSTRAINT_NAME;
    IF v_constraint = 'posts_capture_id_unique' THEN
      -- 같은 촬영 ID 가 동시에 두 번 왔다. 먼저 들어간 글로 답한다.
      SELECT id, user_id, review_status, captured_at, capture_verified, created_at
        INTO v_existing
        FROM public.posts
       WHERE capture_id = p_capture_id;
      IF v_existing.user_id IS DISTINCT FROM v_uid THEN
        RAISE EXCEPTION 'capture_id belongs to another user';
      END IF;
      RETURN jsonb_build_object(
        'result', 'exists',
        'post_id', v_existing.id,
        'review_status', v_existing.review_status,
        'capture_verified', COALESCE(v_existing.capture_verified, false),
        'captured_at', COALESCE(v_existing.captured_at, v_existing.created_at));
    ELSIF v_constraint IN ('posts_personal_image_hash_unique',
                           'posts_league_image_hash_unique') THEN
      RETURN jsonb_build_object('result', 'rejected', 'reason', 'duplicate_photo');
    END IF;
    RAISE;
  END;

  -- 개인 기록: 같은 트랜잭션에서 인증 요청과 인증 담당 전원의 투표 행을 만든다
  -- (verification_repository.dart createVerificationRequest 와 같은 결과).
  IF p_league_id IS NULL THEN
    INSERT INTO public.catch_verifications (post_id, submitter_id)
    VALUES (v_post.id, v_uid)
    RETURNING id INTO v_verification_id;

    INSERT INTO public.verification_votes (verification_id, voter_id)
    SELECT v_verification_id, u.id
      FROM public.users u
     WHERE u.is_verifier = true
       AND u.id <> v_uid;
  END IF;

  RETURN jsonb_build_object(
    'result', 'created',
    'post_id', v_post.id,
    'review_status', v_post.review_status,
    'capture_verified', v_post.capture_verified,
    'captured_at', v_post.captured_at);
END;
$function$;

COMMENT ON FUNCTION public.submit_catch(uuid, uuid, text, text, double precision,
  numeric, numeric, text, text, numeric, numeric, bigint, bigint, timestamptz) IS
  '낚스타 카메라 조과 등록 (오프라인 보관함 업로드). 리그 검사·촬영 시각 확인·'
  '글 저장·개인 기록 인증 요청을 한 번에 한다. 같은 capture_id 는 한 번만 받는다. '
  '반환: {result: created|exists, post_id, review_status, capture_verified, captured_at} '
  '또는 {result: rejected, reason: not_participant|not_started|league_closed|'
  'outside_window|duplicate_photo|invalid_input}';

REVOKE ALL ON FUNCTION public.submit_catch(uuid, uuid, text, text, double precision,
  numeric, numeric, text, text, numeric, numeric, bigint, bigint, timestamptz)
  FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.submit_catch(uuid, uuid, text, text, double precision,
  numeric, numeric, text, text, numeric, numeric, bigint, bigint, timestamptz)
  TO authenticated;
