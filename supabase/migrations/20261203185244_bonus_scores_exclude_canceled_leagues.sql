-- 시즌 점수의 보너스 합산이 리그 상태를 보지 않던 것.
--
-- get_league_score_ranking 은 조과 점수와 보너스를 더한다. 조과 쪽은
-- `l.status IN ('in_progress','completed')` 로 취소된 리그를 걸러내는데,
-- 보너스 쪽에는 leagues 조인이 아예 없었다. 그래서 **먼저 종료돼서 보너스가
-- 지급된 뒤에 취소되면** 그 보너스가 시즌 점수에 계속 남는다.
--
-- 지금 그 경로는 좁다:
--   * award_bonus_on_complete 는 status 가 'completed' 로 **바뀌는 순간**에만
--     발동한다 → 취소로는 보너스가 지급되지 않는다.
--   * cancel_league RPC 는 status='completed' 면 LEAGUE_COMPLETED 를 던진다.
--   * 어드민 화면도 종료된 리그에는 취소 버튼을 숨긴다.
-- 하지만 어드민 API(PATCH /api/leagues)는 VALID_STATUSES 검사만 하고
-- service_role 로 생짜 UPDATE 를 한다 — RPC 를 안 거치니 그 검사도 안 걸린다.
-- 경로를 하나하나 막는 대신 **집계가 결과를 정의**하게 한다.
--
-- 조건은 `= 'completed'` 다 ('IN (in_progress, completed)' 가 아니다).
-- 보너스가 정당하게 생기는 상태는 종료뿐이다 — 진행중인 리그에 rank_bonus 가
-- 박혀 있다면 그건 정상 경로로 생긴 값이 아니다.
--
-- 현재 영향은 0 이다: 취소된 리그가 하나도 없다 (적용 시점 실측).

CREATE OR REPLACE FUNCTION public.get_league_score_ranking(top_n integer DEFAULT 10, season_year integer DEFAULT NULL::integer)
 RETURNS TABLE(user_id uuid, username text, avatar_url text, score integer)
 LANGUAGE sql
 STABLE
 SET search_path TO 'public'
AS $function$
  WITH season AS (
    SELECT
      (COALESCE(season_year, EXTRACT(YEAR FROM NOW())::int)::text || '-01-01')::timestamp AS s,
      ((COALESCE(season_year, EXTRACT(YEAR FROM NOW())::int) + 1)::text || '-01-01')::timestamp AS e
  ),
  catch_scores AS (
    SELECT p.user_id AS uid, COALESCE(SUM(p.score), 0)::int AS s
    FROM posts p
    JOIN leagues l ON l.id = p.league_id
    , season
    WHERE l.status IN ('in_progress', 'completed')
      AND p.review_status = 'approved'
      AND COALESCE(p.is_deleted, false) = false
      AND p.created_at >= season.s
      AND p.created_at < season.e
    GROUP BY p.user_id
  ),
  bonus_scores AS (
    SELECT lp.user_id AS uid, COALESCE(SUM(lp.rank_bonus), 0)::int AS s
    FROM league_participants lp
    JOIN leagues l ON l.id = lp.league_id
    , season
    WHERE l.status = 'completed'
      AND lp.rank_bonus > 0
      AND lp.rank_bonus_earned_at >= season.s
      AND lp.rank_bonus_earned_at < season.e
    GROUP BY lp.user_id
  ),
  combined AS (
    SELECT uid, SUM(s)::int AS total
    FROM (
      SELECT uid, s FROM catch_scores
      UNION ALL
      SELECT uid, s FROM bonus_scores
    ) sub
    GROUP BY uid
  )
  SELECT u.id, u.username, u.avatar_url, c.total
  FROM combined c
  JOIN users u ON u.id = c.uid
  WHERE c.total > 0
  ORDER BY c.total DESC
  LIMIT top_n;
$function$;
