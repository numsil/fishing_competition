-- 일별 지표(가입자 수·DAU·WAU·MAU)를 누구나 받아 가던 것을 막는다.
--
--   GET /rest/v1/daily_active_snapshots?select=*
--   → 200, 서비스 시작일부터의 전체 지표
--
-- 개인정보는 아니지만 공개할 이유가 없는 경영 수치다. 앱은 이 테이블을
-- 읽지 않고, 관리자 웹은 service_role 로 읽으므로(src/lib/supabase.ts)
-- 클라이언트 롤의 정책을 없애도 둘 다 그대로 돈다. service_role 은 RLS 를
-- 우회한다.
--
-- 되돌리기:
--   CREATE POLICY snapshots_select_all ON public.daily_active_snapshots
--     FOR SELECT USING (true);

DROP POLICY IF EXISTS snapshots_select_all ON public.daily_active_snapshots;

COMMENT ON TABLE public.daily_active_snapshots IS
  '일별 지표. 정책을 두지 않는다 — service_role(관리자 웹)만 읽는다.';

NOTIFY pgrst, 'reload schema';
