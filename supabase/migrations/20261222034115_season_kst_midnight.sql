-- 시즌을 한국 시각 1월 1일 0시에 바꾼다.
-- 지금은 서버 시계(세계 표준시) 기준이라 한국 아침 9시에 시즌이 바뀐다.
-- 리그 보너스는 "리그가 끝난 시각" 기준으로 시즌을 정한다(마감 처리가 해를 넘겨 늦어져도):
--   LEAST(rank_bonus_earned_at, leagues.end_time)
-- 조과는 지금처럼 올린 시각(created_at), 최고 순위는 지금처럼 리그 시작 시각(start_time) 기준.
-- 시험: supabase/tests/season_kst_midnight_test.sql

-- 1. 시즌 경계 도우미: 한국 시각 그해 1월 1일 0시 ~ 다음 해 1월 1일 0시 전
CREATE OR REPLACE FUNCTION public.season_range(p_year integer DEFAULT NULL, p_now timestamptz DEFAULT now())
 RETURNS TABLE(season_start timestamptz, season_end timestamptz)
 LANGUAGE sql
 STABLE
 SET search_path TO 'public'
AS $function$
  SELECT make_timestamptz(y.yr, 1, 1, 0, 0, 0, 'Asia/Seoul'),
         make_timestamptz(y.yr + 1, 1, 1, 0, 0, 0, 'Asia/Seoul')
  FROM (SELECT COALESCE(p_year, EXTRACT(YEAR FROM (p_now AT TIME ZONE 'Asia/Seoul'))::int) AS yr) y;
$function$;

-- 2. 리그 점수 순위
CREATE OR REPLACE FUNCTION public.get_league_score_ranking(top_n integer DEFAULT 10, season_year integer DEFAULT NULL::integer)
 RETURNS TABLE(user_id uuid, username text, avatar_url text, score integer)
 LANGUAGE sql
 STABLE
 SET search_path TO 'public'
AS $function$
  WITH season AS (
    SELECT season_start AS s, season_end AS e FROM season_range(season_year)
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
      AND LEAST(lp.rank_bonus_earned_at, l.end_time) >= season.s
      AND LEAST(lp.rank_bonus_earned_at, l.end_time) < season.e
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

-- 3. 개인 기록 점수 순위
CREATE OR REPLACE FUNCTION public.get_personal_score_ranking(top_n integer DEFAULT 10, season_year integer DEFAULT NULL::integer)
 RETURNS TABLE(user_id uuid, username text, avatar_url text, score integer)
 LANGUAGE sql
 STABLE
 SET search_path TO 'public'
AS $function$
  WITH season AS (
    SELECT season_start AS s, season_end AS e FROM season_range(season_year)
  ),
  user_scores AS (
    SELECT p.user_id AS uid, COALESCE(SUM(p.score), 0)::int AS total
    FROM posts p, season
    WHERE p.is_personal_record = true
      AND p.review_status = 'approved'
      AND COALESCE(p.is_deleted, false) = false
      AND p.created_at >= season.s
      AND p.created_at < season.e
    GROUP BY p.user_id
  )
  SELECT u.id, u.username, u.avatar_url, us.total
  FROM user_scores us
  JOIN users u ON u.id = us.uid
  WHERE us.total > 0
  ORDER BY us.total DESC
  LIMIT top_n;
$function$;

-- 4. 프로필 요약 (지금 시즌)
CREATE OR REPLACE FUNCTION public.get_user_profile_summary(p_user_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE
 SET search_path TO 'public'
AS $function$
    DECLARE
      v_season_start timestamptz;
      v_season_end   timestamptz;
      v_user record;
      v_catch_score int;
      v_bonus_score int;
      v_angler_score int;
      v_max_fish record;
      v_stats record;
      v_lunker_count int;
      v_follower_count int;
      v_following_count int;
      v_is_following boolean;
      v_likes_received int;
      v_viewer_id uuid := auth.uid();
    BEGIN
      SELECT season_start, season_end INTO v_season_start, v_season_end FROM season_range();

      SELECT id, username, user_key, avatar_url, manner_temperature, is_lunker_club
      INTO v_user
      FROM users WHERE id = p_user_id;
      IF NOT FOUND THEN RETURN NULL; END IF;

      SELECT COALESCE(SUM(p.score), 0)::int INTO v_catch_score
      FROM posts p
      JOIN leagues l ON l.id = p.league_id
      WHERE p.user_id = p_user_id
        AND p.review_status = 'approved' AND COALESCE(p.is_deleted, false) = false
        AND p.created_at >= v_season_start AND p.created_at < v_season_end
        AND l.status IN ('in_progress', 'completed');

      SELECT COALESCE(SUM(lp.rank_bonus), 0)::int INTO v_bonus_score
      FROM league_participants lp
      JOIN leagues l ON l.id = lp.league_id
      WHERE lp.user_id = p_user_id AND lp.rank_bonus > 0
        AND LEAST(lp.rank_bonus_earned_at, l.end_time) >= v_season_start
        AND LEAST(lp.rank_bonus_earned_at, l.end_time) < v_season_end;

      SELECT COALESCE(SUM(score), 0)::int INTO v_angler_score
      FROM posts
      WHERE user_id = p_user_id AND is_personal_record = true
        AND review_status = 'approved' AND COALESCE(is_deleted, false) = false
        AND created_at >= v_season_start AND created_at < v_season_end;

      SELECT p.id, p.image_url, p.fish_type, p.length, p.location, p.created_at
      INTO v_max_fish
      FROM posts p
      LEFT JOIN leagues l ON l.id = p.league_id
      WHERE p.user_id = p_user_id AND p.review_status = 'approved'
        AND COALESCE(p.is_deleted, false) = false AND p.length IS NOT NULL
        AND (p.league_id IS NULL OR l.status IN ('in_progress', 'completed'))
      ORDER BY p.length DESC LIMIT 1;

      SELECT COUNT(*)::int INTO v_lunker_count
      FROM posts
      WHERE user_id = p_user_id
        AND is_lunker = true
        AND review_status = 'approved'
        AND COALESCE(is_deleted, false) = false
        AND (league_id IS NOT NULL OR is_personal_record = true);

      SELECT * INTO v_stats FROM get_user_league_stats(p_user_id);

      SELECT COUNT(*)::int INTO v_follower_count
      FROM follows f
      JOIN users u ON u.id = f.follower_id
      WHERE f.followee_id = p_user_id
        AND COALESCE(u.is_deleted, false) = false;

      SELECT COUNT(*)::int INTO v_following_count
      FROM follows f
      JOIN users u ON u.id = f.followee_id
      WHERE f.follower_id = p_user_id
        AND COALESCE(u.is_deleted, false) = false;

      -- 받은 총 좋아요: 본인 비삭제 게시물에 달린 좋아요 합계
      SELECT COUNT(*)::int INTO v_likes_received
      FROM post_likes pl
      JOIN posts p ON p.id = pl.post_id
      WHERE p.user_id = p_user_id
        AND COALESCE(p.is_deleted, false) = false;

      IF v_viewer_id IS NULL OR v_viewer_id = p_user_id THEN
        v_is_following := false;
      ELSE
        SELECT EXISTS(
          SELECT 1 FROM follows
          WHERE follower_id = v_viewer_id AND followee_id = p_user_id
        ) INTO v_is_following;
      END IF;

      RETURN jsonb_build_object(
        'id', v_user.id,
        'username', v_user.username,
        'user_key', v_user.user_key,
        'avatar_url', v_user.avatar_url,
        'manner_temperature', v_user.manner_temperature,
        'is_lunker_club', COALESCE(v_user.is_lunker_club, false),
        'league_score', v_catch_score + v_bonus_score,
        'angler_score', v_angler_score,
        'participation_count', COALESCE(v_stats.participation_count, 0),
        'win_count', COALESCE(v_stats.win_count, 0),
        'lunker_count', v_lunker_count,
        'follower_count', v_follower_count,
        'following_count', v_following_count,
        'is_following', v_is_following,
        'total_likes_received', v_likes_received,
        'max_fish', CASE
          WHEN v_max_fish.id IS NULL THEN NULL
          ELSE jsonb_build_object(
            'id', v_max_fish.id,
            'image_url', v_max_fish.image_url,
            'fish_type', v_max_fish.fish_type,
            'length', v_max_fish.length,
            'location', v_max_fish.location,
            'created_at', v_max_fish.created_at
          )
        END
      );
    END;
$function$;

-- 5. 내 시즌 현황 (지금 시즌)
CREATE OR REPLACE FUNCTION public.get_user_season_stats(p_user_id uuid)
 RETURNS TABLE(best_rank integer, max_fish_length numeric, total_fish_count integer)
 LANGUAGE sql
 STABLE
 SET search_path TO 'public'
AS $function$
  WITH season AS (
    SELECT season_start AS s, season_end AS e FROM season_range()
  ),
  max_fish AS (
    SELECT MAX(p.length) AS m
    FROM posts p
    JOIN leagues l ON l.id = p.league_id, season
    WHERE p.user_id = p_user_id
      AND p.review_status = 'approved'
      AND COALESCE(p.is_deleted, false) = false
      AND p.length IS NOT NULL
      AND p.created_at >= season.s
      AND p.created_at < season.e
      AND l.status IN ('in_progress', 'completed')
  ),
  total_fish AS (
    SELECT COUNT(*)::int AS cnt
    FROM posts p
    JOIN leagues l ON l.id = p.league_id, season
    WHERE p.user_id = p_user_id
      AND p.review_status = 'approved'
      AND COALESCE(p.is_deleted, false) = false
      AND p.created_at >= season.s
      AND p.created_at < season.e
      AND l.status IN ('in_progress', 'completed')
  ),
  my_leagues AS (
    SELECT lp.league_id, l.rule, COALESCE(l.catch_limit, 1) AS catch_limit
    FROM league_participants lp
    JOIN leagues l ON l.id = lp.league_id, season
    WHERE lp.user_id = p_user_id
      AND l.start_time >= season.s
      AND l.start_time < season.e
      AND l.status != 'canceled'
  ),
  ranks AS (
    SELECT
      ml.league_id,
      league_user_score(ml.league_id, p_user_id, ml.rule, ml.catch_limit) AS my_score,
      ml.rule,
      ml.catch_limit
    FROM my_leagues ml
  ),
  rank_values AS (
    SELECT
      r.league_id,
      (SELECT COUNT(*) FROM league_participants lp
       WHERE lp.league_id = r.league_id
         AND lp.user_id != p_user_id
         AND league_user_score(r.league_id, lp.user_id, r.rule, r.catch_limit) > r.my_score
      ) + 1 AS rk
    FROM ranks r
  )
  SELECT
    (SELECT MIN(rk)::int FROM rank_values) AS best_rank,
    (SELECT m FROM max_fish) AS max_fish_length,
    (SELECT cnt FROM total_fish) AS total_fish_count;
$function$;

-- 6. 팔로잉 목록 (지금 시즌 최고 점수)
CREATE OR REPLACE FUNCTION public.get_following_with_max_score(p_user_id uuid, p_limit integer DEFAULT 100)
 RETURNS TABLE(user_id uuid, username text, user_key text, avatar_url text, is_lunker_club boolean, is_following boolean, followed_at timestamp with time zone, max_score integer, last_post_at timestamp with time zone)
 LANGUAGE sql
 STABLE
 SET search_path TO 'public'
AS $function$
  WITH season AS (
    SELECT season_start, season_end FROM season_range()
  ),
  base AS (
    SELECT
      u.id,
      u.username,
      u.user_key,
      u.avatar_url,
      COALESCE(u.is_lunker_club, false) AS is_lunker_club,
      f.created_at                       AS followed_at
    FROM follows f
    JOIN users u ON u.id = f.followee_id
    WHERE f.follower_id = p_user_id
      AND COALESCE(u.is_deleted, false) = false
    ORDER BY f.created_at DESC
    LIMIT p_limit
  )
  SELECT
    b.id,
    b.username,
    b.user_key,
    b.avatar_url,
    b.is_lunker_club,
    CASE
      WHEN auth.uid() IS NULL OR auth.uid() = b.id THEN false
      ELSE EXISTS(
        SELECT 1 FROM follows f2
        WHERE f2.follower_id = auth.uid() AND f2.followee_id = b.id
      )
    END AS is_following,
    b.followed_at,
    GREATEST(
      COALESCE((
        SELECT SUM(p.score)::int
        FROM posts p
        JOIN leagues l ON l.id = p.league_id
        WHERE p.user_id = b.id
          AND p.review_status = 'approved'
          AND COALESCE(p.is_deleted, false) = false
          AND p.created_at >= (SELECT season_start FROM season)
          AND p.created_at <  (SELECT season_end FROM season)
          AND l.status IN ('in_progress', 'completed')
      ), 0)
      + COALESCE((
        SELECT SUM(lp.rank_bonus)::int
        FROM league_participants lp
        JOIN leagues l ON l.id = lp.league_id
        WHERE lp.user_id = b.id AND lp.rank_bonus > 0
          AND LEAST(lp.rank_bonus_earned_at, l.end_time) >= (SELECT season_start FROM season)
          AND LEAST(lp.rank_bonus_earned_at, l.end_time) <  (SELECT season_end FROM season)
      ), 0),
      COALESCE((
        SELECT SUM(score)::int
        FROM posts
        WHERE user_id = b.id AND is_personal_record = true
          AND review_status = 'approved'
          AND COALESCE(is_deleted, false) = false
          AND created_at >= (SELECT season_start FROM season)
          AND created_at <  (SELECT season_end FROM season)
      ), 0)
    ) AS max_score,
    -- 가장 최근 피드 게시물 시각 (리그 전용·개인기록 제외)
    (
      SELECT MAX(created_at)
      FROM posts
      WHERE user_id = b.id
        AND league_id IS NULL
        AND is_personal_record = FALSE
        AND (is_deleted IS NULL OR is_deleted = FALSE)
    ) AS last_post_at
  FROM base b
  ORDER BY last_post_at DESC NULLS LAST, b.followed_at DESC;
$function$;
