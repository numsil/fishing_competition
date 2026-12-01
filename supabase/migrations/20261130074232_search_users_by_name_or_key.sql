-- 리그 초대 검색: 닉네임과 고유 유저명을 함께, 부분 일치로 찾는다.
--
-- 기존 find_invitable_user 는 user_key 정확 일치(대소문자 구분)로 한 명만
-- 찾았다. 프로필에 보이는 닉네임으로는 아예 찾을 수 없고, 고유 유저명도
-- 끝까지 정확히 쳐야 했다.
--
-- 닉네임은 중복이 가능하므로 결과는 여러 행이다. 호출부(초대 화면)가
-- 목록으로 받는다.
--
-- find_invitable_user 는 남겨 둔다 — 지우면 구버전 앱이 초대 검색에서
-- 바로 깨진다. 새 앱만 search_invitable_users 를 쓴다.

CREATE OR REPLACE FUNCTION public.search_invitable_users(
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
    AND u.id <> auth.uid()
  ORDER BY
    -- 정확히 맞는 것을 맨 위로, 그다음 앞에서부터 맞는 것.
    (lower(u.user_key)  = lower(q.term)) DESC,
    (lower(u.username)  = lower(q.term)) DESC,
    (u.user_key ILIKE q.term || '%')     DESC,
    (u.username ILIKE q.term || '%')     DESC,
    u.username
  LIMIT GREATEST(1, LEAST(p_limit, 50));
$function$;

COMMENT ON FUNCTION public.search_invitable_users(text, integer) IS
  '초대 가능한 사용자를 닉네임/고유 유저명 부분 일치로 찾는다. 본인·탈퇴·정지 계정은 제외.';

REVOKE ALL ON FUNCTION public.search_invitable_users(text, integer) FROM public;
GRANT EXECUTE ON FUNCTION public.search_invitable_users(text, integer) TO authenticated;

-- ── 리그 랭킹에 고유 유저명을 싣는다 ─────────────────────────
--
-- 팀원 추가·팀 간 이동 시트가 이 결과로 검색한다. user_key 가 없어서
-- 닉네임으로만 찾을 수 있었다.
--
-- RETURNS TABLE 이 바뀌므로 DROP 후 재생성한다. save_league_rank_bonuses
-- 가 이 함수를 쓰지만 plpgsql 은 실행 시점에 이름을 찾으므로, 같은
-- 트랜잭션에서 지우고 다시 만들면 된다. 컬럼이 늘기만 해서 기존
-- 호출부(r.user_id, r.total_score …)는 그대로 동작한다.
DROP FUNCTION IF EXISTS public.get_league_ranking(uuid);

CREATE FUNCTION public.get_league_ranking(p_league_id uuid)
RETURNS TABLE(
  user_id uuid, username text, user_key text, avatar_url text,
  best_length numeric, total_length numeric, total_count integer,
  total_score integer, best_score integer, fish_type text, is_lunker boolean
)
LANGUAGE plpgsql
STABLE
AS $function$
  DECLARE
    v_rule text;
    v_limit int;
  BEGIN
    SELECT COALESCE(l.rule, '합산 길이'), COALESCE(l.catch_limit, 1)
    INTO v_rule, v_limit
    FROM leagues l WHERE l.id = p_league_id;

    IF v_rule IS NULL THEN
      RETURN;
    END IF;

    RETURN QUERY
    WITH user_posts AS (
      SELECT
        p.user_id AS uid,
        p.score AS sc,
        CASE WHEN v_rule = '무게' THEN p.weight ELSE p.length END AS measure,
        p.fish_type AS ft,
        p.is_lunker AS lunker_flag
      FROM posts p
      WHERE p.league_id = p_league_id
        AND p.review_status = 'approved'
        AND COALESCE(p.is_deleted, false) = false
    ),
    user_aggregates AS (
      SELECT
        up.uid,
        MAX(up.measure) AS max_measure,
        COUNT(*)::int AS cnt,
        COALESCE(MAX(up.sc), 0)::int AS max_score,
        bool_or(COALESCE(up.lunker_flag, false)) AS lunker
      FROM user_posts up
      GROUP BY up.uid
    ),
    top_measures AS (
      SELECT
        uids.uid,
        COALESCE(SUM(t.m), 0) AS sum_top_measure
      FROM (SELECT DISTINCT uid FROM user_posts) uids
      LEFT JOIN LATERAL (
        SELECT up.measure AS m
        FROM user_posts up
        WHERE up.uid = uids.uid AND up.measure IS NOT NULL
        ORDER BY up.measure DESC
        LIMIT NULLIF(v_limit, 0)
      ) t ON true
      GROUP BY uids.uid
    ),
    top_scores AS (
      SELECT
        uids.uid,
        COALESCE(SUM(t.s), 0)::int AS sum_top_score
      FROM (SELECT DISTINCT uid FROM user_posts) uids
      LEFT JOIN LATERAL (
        SELECT up.sc AS s
        FROM user_posts up
        WHERE up.uid = uids.uid
        ORDER BY up.sc DESC
        LIMIT NULLIF(v_limit, 0)
      ) t ON true
      GROUP BY uids.uid
    ),
    user_fish AS (
      SELECT DISTINCT ON (up.uid) up.uid, up.ft AS chosen_ft
      FROM user_posts up
      ORDER BY up.uid, up.ft
    )
    SELECT
      p.user_id,
      u.username,
      u.user_key,
      u.avatar_url,
      ua.max_measure,
      COALESCE(tm.sum_top_measure, 0::numeric),
      COALESCE(ua.cnt, 0),
      COALESCE(ts.sum_top_score, 0),
      COALESCE(ua.max_score, 0),
      COALESCE(uf.chosen_ft, '배스'),
      COALESCE(ua.lunker, false)
    FROM league_participants p
    JOIN users u ON u.id = p.user_id
    LEFT JOIN user_aggregates ua ON ua.uid = p.user_id
    LEFT JOIN top_measures tm ON tm.uid = p.user_id
    LEFT JOIN top_scores ts ON ts.uid = p.user_id
    LEFT JOIN user_fish uf ON uf.uid = p.user_id
    WHERE p.league_id = p_league_id
      AND p.status = 'approved'
    ORDER BY
      -- 마릿수: count 우선
      CASE WHEN v_rule = '마릿수' THEN COALESCE(ua.cnt, 0) ELSE 0 END DESC,
      -- 무게(g) / 길이(cm) 모두 실측 합산값 기준 (표시값과 일치)
      COALESCE(tm.sum_top_measure, 0) DESC,
      COALESCE(ua.cnt, 0) DESC,
      COALESCE(ua.max_score, 0) DESC;
  END;
$function$;
