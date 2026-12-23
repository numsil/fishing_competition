-- posts 컬럼 보호 트리거가 **아무도 막지 못하고 있던 것**을 고친다.
--
-- 무엇이 잘못됐나
--   enforce_posts_update_columns 는 SECURITY DEFINER 였다. 그러면 트리거
--   본문의 current_user 가 호출자가 아니라 함수 소유자(postgres)로 잡히고,
--   함수 첫 줄의
--       IF current_user IN ('postgres','supabase_admin') THEN RETURN NEW;
--   이 **항상 참**이 되어 모든 UPDATE 가 검사 없이 통과했다. 2026-07
--   보안감사에서 같은 함정을 다른 함수에서 찾았는데, 이 함수는 남아 있었다.
--
--   그 결과 posts 의 UPDATE 정책 세 개가 컬럼 제한 없이 작동했다:
--     - league host can update review_status
--     - verifier can update review_status
--     - admin can update review_status
--   이름은 review_status 지만 WITH CHECK 에 컬럼 조건이 없어, 정책 통과만
--   하면 아무 컬럼이나 바꿀 수 있었다.
--
-- 왜 문제인가
--   리그 호스트의 조과 수치 수정은 **의도된 기능**이다. 다만 설계
--   (docs/superpowers/specs/2026-10-05-league-catch-measure-edit-design.md)는
--   그 권한을 host_edit_catch_measure RPC 한 경로로만 주기로 했다. RPC 는
--   original_length 에 최초 값을 보존하고, measure_edited_by/at 에 수정자를
--   남기고, 작성자에게 알림을 보낸다. 설계의 표현대로 "흔적을 남기고
--   당사자에게 통보하는" 장치다.
--
--   트리거가 무효라서 그 RPC 를 건너뛰고 posts 를 직접 UPDATE 할 수 있었다.
--   원본도 수정자도 알림도 없이 길이만 바뀌고, 순위는 바뀌는데 당사자는
--   모른다. 설계가 막으려던 바로 그 상황이다. 리그는 누구나 열 수 있으므로
--   호스트가 되는 것 자체에는 문턱이 없다.
--
-- 어떻게 고치나 (1) SECURITY INVOKER 로 바꾼다
--   그러면 current_user 가 실제 호출자가 된다:
--     - 앱의 일반 UPDATE          → 'authenticated' → 검사가 작동한다
--     - host_edit_catch_measure 안 → 'postgres'      → 통과한다 (RPC 유지)
--     - service_role (어드민 웹·백필) → auth.role() 분기로 통과한다
--   설계가 트리거를 못 건드린 이유가 "고치면 RPC 가 깨진다" 였는데,
--   SECURITY DEFINER 인 RPC 안에서는 current_user 가 소유자이므로 둘 다 된다.
--   트리거 함수는 실행 시 EXECUTE 권한을 검사하지 않으므로
--   20261201090000 의 REVOKE 와 충돌하지 않는다 (적용 전 실증했다).
--
-- 어떻게 고치나 (2) 비소유자 검사를 금지 목록 → 허용 목록으로
--   기존 검사는 컬럼을 하나씩 열거하는 방식이어서 11개가 빠져 있었다:
--     depth, temperature, is_deleted, hidden_by_withdrawal, youtube_url,
--     media, image_hash, original_length, original_weight,
--     measure_edited_by, measure_edited_at
--   트리거가 작동했더라도 비소유자가 남의 글을 is_deleted 로 지우거나,
--   original_length·measure_edited_* 를 덮어 **수정 흔적을 지울** 수 있었다.
--   그래서 "review_status 외에 한 컬럼이라도 달라지면 거부" 로 바꾼다.
--   앞으로 컬럼이 새로 생겨도 자동으로 보호된다.
--
--   앱이 비소유자로 바꾸는 것은 review_status 하나뿐이다
--   (league_repository.dart:392,400 / verification_repository.dart:137).
--   삭제는 하드 DELETE 이고 is_deleted 는 INSERT 때만 쓴다. 기능 영향 없다.
--
-- 이번 범위에서 뺀 것
--   작성자 본인 경로는 그대로 둔다. 본인은 review_status 를 뺀 모든 컬럼을
--   바꿀 수 있고, 그래서 score 를 직접 써넣을 수 있다
--   (trg_calc_post_score 는 length 가 바뀔 때만 재계산한다). 피드 노출
--   순서에 영향을 주지만 리그 순위는 길이로 매기므로 별건이고, 조이려면
--   게시물 수정 기능 전반을 함께 봐야 한다.
--
-- 되돌리기: 이 파일 이전의 함수 정의(20260508115651_remote_schema.sql:80)로
--   CREATE OR REPLACE 하고 SECURITY DEFINER 로 돌린다.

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

  -- 작성자 본인: review_status 만 검증 절차를 거쳐야 한다.
  IF auth.uid() = OLD.user_id THEN
    IF NEW.review_status IS DISTINCT FROM OLD.review_status THEN
      SELECT (role = 'admin' OR is_verifier = true)
        INTO v_privileged
        FROM users
       WHERE id = auth.uid();

      IF NOT COALESCE(v_privileged, false) THEN
        RAISE EXCEPTION
          'Post owner cannot change review_status (USE_VERIFICATION_FLOW)';
      END IF;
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

COMMENT ON FUNCTION public.enforce_posts_update_columns() IS
  'posts 비소유자 UPDATE 는 review_status 만 허용. SECURITY INVOKER 여야 '
  'current_user 가 실제 호출자로 잡혀 검사가 작동한다 (DEFINER 로 두면 '
  'current_user 가 postgres 라 항상 통과). 호스트의 수치 수정은 '
  'host_edit_catch_measure RPC 로만 — 원본 보존·수정자 기록·당사자 알림이 '
  '그 안에 있다.';
