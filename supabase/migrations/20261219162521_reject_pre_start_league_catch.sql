-- 리그 시작 전에 찍은 조과는 리그 조과로 받지 않는다 (2026-12-20 사용자 결정)
--
-- 왜 바꾸나
--   리그가 시작되지도 않았는데 미리 잡아 찍어 둔 사진을 리그에 올리는 건 반칙이다.
--   지금까지는 모집 중 리그에 보낸 조과를 앱이 '리그가 시작되면 올라가요'로 기다렸다
--   다시 보냈고, 호스트가 늦게 시작해도 예정 시작 시각부터 찍은 조과를 받았다
--   (예정과 실제 시작 중 이른 쪽부터).
--   이제 '시간 안'은 호스트가 실제로 시작한 시각(leagues.started_at)부터 예정 종료까지다.
--   그 전에 찍은 조과는 예정 시각이 지났어도 not_started 로 거절한다. 새 앱은 다시
--   보내지 않고 보관함에 "리그 시작 전에 찍은 사진이에요"와 '개인 기록으로 남기기'를
--   보여 준다.
--   시작 시각 칼럼이 생기기 전에 시작한 리그(started_at 없음)는 지금처럼 예정 시작부터.
--   시각을 확인하지 못한 조과(재부팅 등)는 지금처럼 보류(held) — 호스트가 확인한다.
--   거절 이유 문자열은 그대로다(not_started 가 '시작 전에 찍음'까지 넓어질 뿐).
--
-- 앱 영향
--   submit_catch 는 아직 출시 전 버전(1.0.9)만 부른다. 스토어 1.0.8 은 영향 없다.
--   예전 개발 빌드는 not_started 를 받으면 리그가 닫힐 때까지 1분마다 다시 보낸다
--   (새 빌드를 깔면 멈춘다).
--
-- 되돌리기
--   20261213184541_offline_catch_capture.sql 의 "4. submit_catch" 정의(CREATE OR REPLACE)를
--   그대로 다시 실행한다. 소유자·실행 권한·설명은 CREATE OR REPLACE 로 바뀌지 않는다.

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

    -- 모집 중 = 아직 시작 전. 시작 전에 찍은 조과는 리그 조과가 아니다(2026-12-20).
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

    -- 시간 안 = 호스트가 실제로 시작한 시각부터 예정 종료까지 (2026-12-20).
    -- 시작 전에 미리 잡아 찍은 조과는 반칙이라 예정 시각이 지났어도 받지 않는다.
    -- 시작 시각 칼럼이 생기기 전에 시작한 리그(started_at 없음)는 예정 시작부터.
    IF v_verified
       AND v_captured_at < COALESCE(v_league.started_at, v_league.start_time) THEN
      RETURN jsonb_build_object('result', 'rejected', 'reason', 'not_started');
    END IF;
    IF v_verified AND v_captured_at > v_league.end_time THEN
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
