-- 피드 검색에서 낙스타 가입자를 찾는다.
--
-- 지금까지 피드 검색은 **이미 받아 온 게시물 안에서만** 찾았다. 그래서
-- 아직 피드에 글이 없거나 내가 불러온 범위 밖인 사람은 아무리 쳐도 안
-- 나왔다. 사람을 찾는 검색이 따로 필요하다.
--
-- search_invitable_users 와 거의 같지만 **본인을 빼지 않는다**. 초대는
-- 자기를 부를 일이 없어 뺐지만, 사람 찾기에서 자기 이름을 쳤는데 안
-- 나오면 고장으로 보인다.
--
-- 되돌리기: DROP FUNCTION public.search_users(text, integer);

CREATE OR REPLACE FUNCTION public.search_users(
  p_query text,
  p_limit integer DEFAULT 20
)
RETURNS TABLE(id uuid, username text, user_key text, avatar_url text)
LANGUAGE sql
SECURITY DEFINER
SET search_path TO 'public'
AS $function$
  WITH q AS (
    -- 앞의 @ 는 떼고 본다. 프로필·피드에 '@빌런' 으로 보이므로 그대로
    -- 따라 치는 사람이 있다.
    SELECT NULLIF(btrim(ltrim(btrim(p_query), '@')), '') AS term
  )
  SELECT u.id, u.username, u.user_key, u.avatar_url
  FROM public.users u, q
  WHERE q.term IS NOT NULL
    AND (u.username ILIKE '%' || q.term || '%'
      OR u.user_key ILIKE '%' || q.term || '%')
    AND u.status = 'active'
    AND COALESCE(u.is_deleted, false) = false
  ORDER BY
    -- 정확히 맞는 것을 맨 위로, 그다음 앞에서부터 맞는 것.
    (lower(u.user_key)  = lower(q.term)) DESC,
    (lower(u.username)  = lower(q.term)) DESC,
    (u.user_key ILIKE q.term || '%')     DESC,
    (u.username ILIKE q.term || '%')     DESC,
    u.username
  LIMIT GREATEST(1, LEAST(p_limit, 50));
$function$;

COMMENT ON FUNCTION public.search_users(text, integer) IS
  '가입자를 닉네임/고유 유저명 부분 일치로 찾는다. 탈퇴·정지 계정만 제외(본인은 포함).';

REVOKE ALL ON FUNCTION public.search_users(text, integer) FROM public, anon;
GRANT EXECUTE ON FUNCTION public.search_users(text, integer) TO authenticated;
