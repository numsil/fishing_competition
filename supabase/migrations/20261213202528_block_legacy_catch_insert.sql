-- 구버전 앱의 조과 등록 차단 (오프라인 조과 계획 Task 15, 스펙 §9 출시 순서 3번)
--
-- ⚠️ 적용 시점: 안드로이드·iOS 두 스토어 모두에 새 버전이 나온 뒤, 사용자가
--    "켜자"고 할 때만 prod 에 적용한다. 먼저 적용하면 아직 업데이트하지 않은
--    사람은 조과를 올릴 수 없다.
--
-- ⚠️ 위험: 구버전은 사진을 스토리지에 올린 뒤, 글을 저장하기 **전에** 폰의
--    사진을 지운다(feed_repository.dart createPost 의 "업로드 후 로컬 임시파일
--    정리"). 그래서 차단을 켠 뒤 구버전으로 찍은 사진은 등록에 실패하면서
--    폰에서도 사라진다. → 공지에서 "업데이트한 뒤에 찍기"를 강조하고, 켜는
--    시점은 사용자가 정한다.
--
-- 동작
--   - 리그 조과(league_id 있음)나 개인 기록(is_personal_record)을 직접 INSERT 하면
--     막는다. 새 버전은 이 둘을 submit_catch(SECURITY DEFINER, 소유자 postgres)로만
--     만들므로 영향이 없다. 일반 피드 글·피드 공유(league_id 없음, 개인 아님)는 그대로다.
--   - 구버전 앱은 이 문장을 그대로 보여 준다(load_error_text.dart serverMessage).
--     오류 코드는 기본값 P0001 이라, 구버전이 정지 계정(42501)으로 오인해
--     로그아웃시키지 않는다(banned_error_handler.dart).
--   - 묶음 공유의 리그 태그(league_id 를 넣는 직접 INSERT)도 함께 막힌다. 새 버전은
--     태그를 없앴다.
--   - 판별은 enforce_initial_review_status 와 같다: SECURITY INVOKER 라서
--     current_user 가 실제 호출자다.
--
-- 되돌리기: DROP TRIGGER posts_block_legacy_catch_insert ON public.posts;

CREATE OR REPLACE FUNCTION public.block_legacy_catch_insert()
RETURNS trigger
LANGUAGE plpgsql
SECURITY INVOKER
SET search_path TO 'public'
AS $function$
BEGIN
  IF (NEW.league_id IS NOT NULL OR NEW.is_personal_record IS TRUE)
     AND NOT (current_user IN ('postgres', 'supabase_admin')
              OR auth.role() = 'service_role') THEN
    RAISE EXCEPTION '새 버전으로 업데이트해야 조과를 올릴 수 있어요.';
  END IF;
  RETURN NEW;
END;
$function$;

COMMENT ON FUNCTION public.block_legacy_catch_insert() IS
  '구버전 앱의 리그 조과·개인 기록 직접 INSERT 차단. 새 버전은 submit_catch 로만 만든다.';

-- 이름 순으로 posts_enforce_initial_review_status 보다 먼저 돈다.
DROP TRIGGER IF EXISTS posts_block_legacy_catch_insert ON public.posts;
CREATE TRIGGER posts_block_legacy_catch_insert
  BEFORE INSERT ON public.posts
  FOR EACH ROW EXECUTE FUNCTION public.block_legacy_catch_insert();
