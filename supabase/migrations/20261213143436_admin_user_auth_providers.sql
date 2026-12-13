-- 관리자 대시보드: 회원별 로그인 수단(가입 경로) 조회
-- auth.identities 는 PostgREST 로 노출되지 않으므로 RPC 로 감싼다.
-- providers 는 연결된 순서대로 → 첫 원소가 가입 경로 (email / google / apple).
-- service_role(대시보드 서버) 전용. 앱 사용자는 호출 불가.

CREATE OR REPLACE FUNCTION public.admin_user_auth_providers(p_ids uuid[])
RETURNS TABLE (user_id uuid, providers text[])
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$
  SELECT i.user_id, array_agg(i.provider ORDER BY i.created_at)
  FROM auth.identities i
  WHERE i.user_id = ANY (p_ids)
  GROUP BY i.user_id;
$$;

REVOKE ALL ON FUNCTION public.admin_user_auth_providers(uuid[]) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.admin_user_auth_providers(uuid[]) TO service_role;
