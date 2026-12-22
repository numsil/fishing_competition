-- 블라인드 리그 + 자동 종료 준비 (서버 1, 앱 1.0.10 보다 먼저 운영에 적용)
--
-- 설계: docs/superpowers/specs/2026-12-22-blind-league-design.md
-- 시험: supabase/tests/blind_league_before.sql → 이 파일 → supabase/tests/blind_league_test.sql
--       (begin … rollback 안에서, 실행 줄은 blind_league_before.sql 맨 위)
--
-- ## 왜
--
-- 개설자가 리그를 만들 때 '블라인드'를 고르면, 대회가 끝날 때까지 남의 조과·순위를
-- 개설자(와 관리자)만 본다. 참가자는 자기 조과만 보고 자기 등수도 모른다.
-- 조과 읽기 규칙 "Posts are viewable by everyone." 이 true 라서 앱에서만 숨기면 폰까지
-- 그대로 내려온다 — 그래서 **서버가** 내주지 않는다. 옛 앱(1.0.8·1.0.9)도 같이 막힌다.
--
-- 가려짐 = is_blind AND status = 'in_progress'. 이 조건은 아래 league_hidden_from_me 와
-- 조과 읽기 규칙, 그리고 집계 함수의 '가려진 리그 빼기'에만 쓴다.
-- 대회 종료(개설자 '대회 종료' 또는 자동 종료) = 결과 공개. 따로 공개 버튼은 없다.
--
-- ## 함정 (보안 점검 기록)
--
-- 소유자 권한(SECURITY DEFINER) 함수·트리거 안에서는 current_user 가 늘 소유자다.
-- 그래서 '부른 사람이 앱 사용자인가'는 auth.role() 로 가리고, 지키기 트리거는 부르는 사람
-- 권한(SECURITY INVOKER)으로 두어 current_user 를 본다.
--
-- ## 되돌리려면 (이 파일의 1 부분)
--
--   DROP POLICY "blind league catches hidden while in progress" ON public.posts;
--   DROP TRIGGER trg_guard_league_blind ON public.leagues;
--   DROP FUNCTION public.guard_league_blind_change();
--   DROP FUNCTION public.league_hidden_from_me(uuid);
--   DROP FUNCTION public.caller_is_admin();
--   ALTER TABLE public.leagues DROP COLUMN is_blind;

-- ── 1-1 칸 ──────────────────────────────────────────────────────────────

ALTER TABLE public.leagues
  ADD COLUMN IF NOT EXISTS is_blind boolean NOT NULL DEFAULT false;

COMMENT ON COLUMN public.leagues.is_blind IS
  '블라인드 리그. 진행중(in_progress)인 동안 남의 조과·순위를 개설자·관리자만 본다. '
  '대회가 시작되면 바꿀 수 없다(trg_guard_league_blind).';

-- ── 1-2 판단 함수 ────────────────────────────────────────────────────────

-- 부른 사람이 관리자인가. users.role 을 읽기 규칙과 상관없이 보려고 소유자 권한이다.
CREATE OR REPLACE FUNCTION public.caller_is_admin()
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path TO 'public'
AS $function$
  SELECT EXISTS (
    SELECT 1 FROM public.users u
    WHERE u.id = auth.uid() AND u.role = 'admin'
  );
$function$;

GRANT EXECUTE ON FUNCTION public.caller_is_admin() TO anon, authenticated;

-- 이 리그의 조과·순위가 부른 사람에게 가려졌는가.
-- 앱 사용자(authenticated·anon)이고, 리그가 블라인드·진행중이고, 개설자도 관리자도
-- 아니면 true. service_role 과 서버 내부 호출(역할 없음, 예: 종료 순간 보너스 계산)은 false.
CREATE OR REPLACE FUNCTION public.league_hidden_from_me(p_league_id uuid)
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path TO 'public'
AS $function$
  SELECT COALESCE(auth.role(), '') IN ('authenticated', 'anon')
     AND EXISTS (
       SELECT 1 FROM public.leagues l
       WHERE l.id = p_league_id
         AND l.is_blind
         AND l.status = 'in_progress'
         AND l.host_id IS DISTINCT FROM auth.uid()
     )
     AND NOT public.caller_is_admin();
$function$;

GRANT EXECUTE ON FUNCTION public.league_hidden_from_me(uuid) TO anon, authenticated;

-- ── 1-3 지키기: 대회가 시작되면 블라인드를 바꿀 수 없다 ──────────────────

-- 개설자는 자기 리그의 아무 칸이나 바꿀 수 있어서(리그 수정 규칙) 트리거로 지킨다.
-- 같은 값을 다시 보내는 건 통과한다(앱의 수정 화면이 모든 칸을 보낸다).
-- SECURITY DEFINER 로 바꾸지 말 것 — current_user 가 postgres 가 되어 늘 통과한다.
CREATE OR REPLACE FUNCTION public.guard_league_blind_change()
RETURNS trigger
LANGUAGE plpgsql
SECURITY INVOKER
SET search_path TO 'public'
AS $function$
BEGIN
  IF NEW.is_blind IS DISTINCT FROM OLD.is_blind
     AND COALESCE(OLD.status, 'recruiting') <> 'recruiting'
     AND current_user NOT IN ('postgres', 'supabase_admin')
     AND COALESCE(auth.role(), '') <> 'service_role' THEN
    RAISE EXCEPTION '대회가 시작되면 블라인드를 바꿀 수 없어요.';
  END IF;
  RETURN NEW;
END;
$function$;

REVOKE EXECUTE ON FUNCTION public.guard_league_blind_change() FROM anon, authenticated, PUBLIC;

DROP TRIGGER IF EXISTS trg_guard_league_blind ON public.leagues;
CREATE TRIGGER trg_guard_league_blind
  BEFORE UPDATE ON public.leagues
  FOR EACH ROW
  EXECUTE FUNCTION public.guard_league_blind_change();

-- ── 1-4 조과 읽기 규칙: 가려진 리그의 남의 조과는 내주지 않는다 ───────────

-- 기존 허용 규칙(true)은 두고 좁히는 규칙(RESTRICTIVE) 하나를 더한다.
-- 시즌 순위처럼 조과를 많이 훑는 함수가 느려지지 않게, 가려진 리그 목록은 줄마다
-- 다시 찾지 않고 한 번만 계산되는 꼴(NOT IN + 상관없는 하위 질의)로 쓴다.
-- 소유자 권한 함수(submit_catch·측정 수정·리그 삭제·피드)와 service_role 은 읽기 규칙을
-- 건너뛰므로 그대로다. 수정·삭제도 이 규칙을 거치지만 본인 글·개설자 심사는 볼 수 있는
-- 사람이라 영향 없다.
DROP POLICY IF EXISTS "blind league catches hidden while in progress" ON public.posts;
CREATE POLICY "blind league catches hidden while in progress"
  ON public.posts
  AS RESTRICTIVE
  FOR SELECT
  TO public
  USING (
    league_id IS NULL
    OR user_id = (SELECT auth.uid())
    OR league_id NOT IN (
      SELECT l.id FROM public.leagues l
      WHERE l.is_blind
        AND l.status = 'in_progress'
        AND l.host_id IS DISTINCT FROM (SELECT auth.uid())
    )
    OR (SELECT public.caller_is_admin())
  );

-- ── 1-5 리그 순위: 가려진 동안 개설자·관리자 말고는 빈 결과 ─────────────────
--
-- 읽기 규칙만 믿으면 참가자마다 자기 조과만 보여 모두가 자기를 1위로 본다(틀린 순위).
-- 그래서 통째로 비운다. 옛 앱에는 빈 순위로 보인다. 종료 순간의 보너스 계산
-- (save_league_rank_bonuses → 이 함수)은 이미 completed 뒤라 가려지지 않는다.
-- 아래 본문은 운영 정의(2026-12-22)에 맨 앞 세 줄만 더한 것이다.

CREATE OR REPLACE FUNCTION public.get_league_ranking(p_league_id uuid)
 RETURNS TABLE(user_id uuid, username text, user_key text, avatar_url text, best_length numeric, total_length numeric, total_count integer, total_score integer, best_score integer, fish_type text, is_lunker boolean)
 LANGUAGE plpgsql
 STABLE
 SET search_path TO 'public'
AS $function$
  DECLARE
    v_rule text;
    v_limit int;
  BEGIN
    -- 블라인드 리그가 진행중이면 개설자·관리자 말고는 빈 결과.
    IF public.league_hidden_from_me(p_league_id) THEN
      RETURN;
    END IF;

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

-- ── 1-6 시즌·프로필 숫자: 가려진 리그의 조과는 아무에게도 세지 않는다 ─────────
--
-- 본인·개설자 포함. 대회가 끝나는 순간 한꺼번에 들어간다. 읽기 규칙만 믿으면 보는 사람마다
-- 숫자가 달라지고, 남의 조과가 0 으로 계산돼 '1위'가 생긴다.
-- 리그 조과·리그 참가를 읽는 곳마다 `NOT (l.is_blind AND l.status = 'in_progress')` 를
-- 더했다(leagues 를 붙이지 않은 런커 수는 NOT EXISTS). 나머지 본문은 운영 정의 그대로.
-- get_user_league_stats·league_user_score 는 그대로(끝난 리그만 센다 / 위 함수들이 거른 뒤 부른다).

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
      AND NOT (l.is_blind AND l.status = 'in_progress')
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
      AND NOT (l.is_blind AND l.status = 'in_progress')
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
      AND NOT (l.is_blind AND l.status = 'in_progress')
  ),
  my_leagues AS (
    SELECT lp.league_id, l.rule, COALESCE(l.catch_limit, 1) AS catch_limit
    FROM league_participants lp
    JOIN leagues l ON l.id = lp.league_id, season
    WHERE lp.user_id = p_user_id
      AND l.start_time >= season.s
      AND l.start_time < season.e
      AND l.status != 'canceled'
      AND NOT (l.is_blind AND l.status = 'in_progress')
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
        AND l.status IN ('in_progress', 'completed')
        AND NOT (l.is_blind AND l.status = 'in_progress');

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
        AND (p.league_id IS NULL
             OR (l.status IN ('in_progress', 'completed')
                 AND NOT (l.is_blind AND l.status = 'in_progress')))
      ORDER BY p.length DESC LIMIT 1;

      SELECT COUNT(*)::int INTO v_lunker_count
      FROM posts
      WHERE user_id = p_user_id
        AND is_lunker = true
        AND review_status = 'approved'
        AND COALESCE(is_deleted, false) = false
        AND (league_id IS NOT NULL OR is_personal_record = true)
        AND NOT EXISTS (
          SELECT 1 FROM leagues l
          WHERE l.id = posts.league_id AND l.is_blind AND l.status = 'in_progress'
        );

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
          AND NOT (l.is_blind AND l.status = 'in_progress')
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

-- ── 1-7 피드 공유 막기 ───────────────────────────────────────────────────
--
-- '피드에 공유'(sharePostToFeed)는 리그 조과를 복사해 league_id 가 빈 새 글을 만든다
-- (image_url 이 같다). 가려진 동안 그 길로 남에게 조과가 보이지 않게, 같은 사람의 가려진 리그
-- 조과와 image_url 이 같은 새 피드 글을 거부한다. 옛 앱도 이 문장을 그대로 띄운다.
-- 참가자가 사진을 **새로** 올리는 것은 막지 않는다(설계의 '안 하는 것').

CREATE OR REPLACE FUNCTION public.block_hidden_blind_share()
RETURNS trigger
LANGUAGE plpgsql
SECURITY INVOKER
SET search_path TO 'public'
AS $function$
BEGIN
  IF NEW.league_id IS NULL
     AND NEW.image_url IS NOT NULL
     AND EXISTS (
       SELECT 1
       FROM public.leagues l
       JOIN public.posts p ON p.league_id = l.id
       WHERE l.is_blind
         AND l.status = 'in_progress'
         AND p.user_id = NEW.user_id
         AND p.image_url = NEW.image_url
     ) THEN
    RAISE EXCEPTION '블라인드 리그 조과는 대회가 끝난 뒤에 공유할 수 있어요.';
  END IF;
  RETURN NEW;
END;
$function$;

REVOKE EXECUTE ON FUNCTION public.block_hidden_blind_share() FROM anon, authenticated, PUBLIC;

DROP TRIGGER IF EXISTS posts_block_hidden_blind_share ON public.posts;
CREATE TRIGGER posts_block_hidden_blind_share
  BEFORE INSERT ON public.posts
  FOR EACH ROW
  EXECUTE FUNCTION public.block_hidden_blind_share();

-- ── 1-8 결과 공개 알림 ───────────────────────────────────────────────────
--
-- 블라인드 리그가 completed 로 **바뀌는** 순간(개설자 '대회 종료'·자동 종료 모두) 승인된
-- 참가자마다 'league_result' 알림. 개설자 본인은 create_notification 이 거른다.
-- 같은 순간의 보너스 트리거(trg_award_bonus_on_complete)가 이름순으로 먼저 돈다.
-- 알림 종류 검사(notifications_type_check)에 'league_result' 를 더한다 — 빠지면 알림 넣기가
-- 실패해 리그 종료 자체가 실패한다.

ALTER TABLE public.notifications DROP CONSTRAINT IF EXISTS notifications_type_check;
ALTER TABLE public.notifications ADD CONSTRAINT notifications_type_check
  CHECK (type = ANY (ARRAY['dm'::text, 'comment'::text, 'follow'::text,
                           'league_catch_edit'::text, 'league_invite'::text,
                           'league_start'::text, 'league_approved'::text,
                           'inquiry'::text, 'league_result'::text]));

CREATE OR REPLACE FUNCTION public.on_blind_league_completed()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO 'public'
AS $function$
DECLARE r record;
BEGIN
  IF NEW.status = 'completed'
     AND OLD.status IS DISTINCT FROM 'completed'
     AND NEW.is_blind THEN
    FOR r IN
      SELECT user_id FROM public.league_participants
      WHERE league_id = NEW.id AND status = 'approved'
    LOOP
      PERFORM public.create_notification(
        r.user_id, 'league_result', NEW.host_id, NEW.id,
        '''' || COALESCE(NEW.title, '리그') || '''');
    END LOOP;
  END IF;
  RETURN NEW;
END;
$function$;

REVOKE EXECUTE ON FUNCTION public.on_blind_league_completed() FROM anon, authenticated, PUBLIC;

DROP TRIGGER IF EXISTS trg_blind_league_result_notify ON public.leagues;
CREATE TRIGGER trg_blind_league_result_notify
  AFTER UPDATE OF status ON public.leagues
  FOR EACH ROW
  EXECUTE FUNCTION public.on_blind_league_completed();

-- 푸시 제목에 'league_result' → '결과 공개' 한 줄. 나머지는 운영 정의(2026-12-22) 그대로.
CREATE OR REPLACE FUNCTION public.create_notification(p_recipient uuid, p_type text, p_actor uuid, p_target uuid, p_body text)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
    v_url text;
    v_key text;
    v_actor_name text;
    v_title text;
BEGIN
    -- 본인 행위는 알림 없음
    IF p_recipient = p_actor THEN RETURN; END IF;

    -- 차단 관계(양방향)면 알림 없음
    IF EXISTS (
        SELECT 1 FROM public.blocks
        WHERE (blocker_id = p_recipient AND blocked_id = p_actor)
           OR (blocker_id = p_actor AND blocked_id = p_recipient)
    ) THEN RETURN; END IF;

    INSERT INTO public.notifications(user_id, type, actor_id, target_id, body)
    VALUES (p_recipient, p_type, p_actor, p_target, p_body);

    -- 푸시 발송 (Vault 시크릿 사용)
    SELECT decrypted_secret INTO v_url FROM vault.decrypted_secrets WHERE name = 'project_url';
    SELECT decrypted_secret INTO v_key FROM vault.decrypted_secrets WHERE name = 'service_role_key';
    IF v_url IS NULL OR v_key IS NULL THEN RETURN; END IF;

    SELECT username INTO v_actor_name FROM public.users WHERE id = p_actor;
    v_title := CASE p_type
        WHEN 'dm' THEN COALESCE(v_actor_name, '낚시친구')
        WHEN 'comment' THEN '새 댓글'
        WHEN 'follow' THEN '새 팔로워'
        WHEN 'league_catch_edit' THEN '조과 기록 수정'
        WHEN 'league_invite' THEN '리그 초대'
        WHEN 'league_start' THEN '리그 시작'
        WHEN 'league_approved' THEN '참가 승인'
        WHEN 'inquiry' THEN '새 문의'
        WHEN 'league_result' THEN '결과 공개'
        ELSE '알림' END;

    PERFORM net.http_post(
        url := v_url || '/functions/v1/send-push',
        headers := jsonb_build_object(
            'Content-Type', 'application/json',
            'Authorization', 'Bearer ' || v_key
        ),
        body := jsonb_build_object(
            'user_id', p_recipient,
            'title', v_title,
            'body', p_body,
            'data', jsonb_build_object('type', p_type, 'target_id', p_target, 'actor_id', p_actor)
        )
    );
END;
$function$;

-- ── 1-9 자동 종료 시각 ───────────────────────────────────────────────────
--
-- 규칙은 이 함수 하나만 갖는다. 서버 1 에서는 지금과 같은 '끝나고 1시간 뒤'.
-- 서버 2(20261222…_auto_end_day_end.sql, 1.0.10 출시 뒤에 켬)가 본문만 '끝나는 날 23:59,
-- 최소 1시간 뒤'로 바꾼다. 앱은 아래 계산된 칸(auto_end_at)으로 같은 값을 받아 보여 주기만
-- 하므로, 서버를 바꾸는 날과 앱이 나오는 날이 어긋나도 앱 문구가 틀리지 않는다.

CREATE OR REPLACE FUNCTION public.league_auto_end_at(p_end timestamptz)
RETURNS timestamptz
LANGUAGE sql
STABLE
SET search_path TO 'public'
AS $function$
  SELECT p_end + interval '1 hour';
$function$;

-- PostgREST 계산된 칸: select=…,auto_end_at 으로 읽는다(기본으로는 안 내려온다).
CREATE OR REPLACE FUNCTION public.auto_end_at(public.leagues)
RETURNS timestamptz
LANGUAGE sql
STABLE
SET search_path TO 'public'
AS $function$
  SELECT public.league_auto_end_at($1.end_time);
$function$;

-- 10분마다 도는 예약 작업(auto-complete-leagues)이 부른다. 고르는 조건만 바꿨다.
CREATE OR REPLACE FUNCTION public.auto_complete_expired_leagues()
 RETURNS integer
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_id uuid;
  v_n  integer := 0;
BEGIN
  FOR v_id IN
    SELECT id
    FROM leagues
    WHERE status = 'in_progress'
      AND NOW() >= public.league_auto_end_at(end_time)
    ORDER BY end_time
  LOOP
    -- 상태만 바꾼다. 보너스는 trg_award_bonus_on_complete 가 **같은
    -- 트랜잭션에서** 지급한다. 여기서 또 부르면 경로가 둘이 된다.
    UPDATE leagues SET status = 'completed' WHERE id = v_id;
    v_n := v_n + 1;
  END LOOP;

  RETURN v_n;
END;
$function$;

-- ── 1-10 팀 잠금: 끝나는 시각부터 팀을 옮길 수 없다 ─────────────────────────
--
-- 자동 종료가 늦어지는 만큼(서버 2), 끝나는 시각과 자동 종료 사이에 팀을 옮겨 팀 점수를
-- 바꾸는 길을 막는다. 문구는 그대로. 리그가 지워지는 중(행이 이미 없음)이면 지금처럼 통과.

CREATE OR REPLACE FUNCTION public.lock_team_after_end()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_status text;
  v_end    timestamptz;
BEGIN
  -- 팀이 안 바뀌면 볼 것 없다. 점수·상태 등 다른 컬럼 수정은 그대로 둔다
  -- (종료 시 랭킹 보너스를 적립하는 save_league_rank_bonuses 포함).
  IF NEW.team_id IS NOT DISTINCT FROM OLD.team_id THEN
    RETURN NEW;
  END IF;

  SELECT status, end_time INTO v_status, v_end FROM public.leagues WHERE id = NEW.league_id;

  IF v_status IN ('completed', 'canceled') OR NOW() >= v_end THEN
    RAISE EXCEPTION '끝난 대회의 팀은 바꿀 수 없습니다.'
      USING ERRCODE = 'check_violation';
  END IF;

  RETURN NEW;
END;
$function$;

-- ── 1-11 옛 앱 막기: 리그 조과 직접 넣기는 진행중 + 끝나고 1시간 안만 ─────────
--
-- 옛 앱(1.0.8)은 posts 에 바로 넣고, 넣기 규칙에는 리그 상태·시각 검사가 없다. 자동 종료가
-- 늦어져도(서버 2) 옛 앱은 지금처럼 끝나고 1시간까지만 올리게 한다. 새 앱은 submit_catch
-- (소유자 권한 → current_user 가 postgres)라 통과한다. 피드 글(league_id 없음)은 그대로.
-- 오류 코드는 기본값 P0001 — 옛 앱이 42501 을 정지 계정으로 보고 로그아웃시키지 않게.
-- 이름이 posts_block_legacy_catch_insert(파일만 있고 아직 안 켬) 보다 뒤라, 그걸 켜면 그
-- 문장이 먼저 뜬다. SECURITY DEFINER 로 바꾸지 말 것(current_user 가 늘 postgres 가 된다).

CREATE OR REPLACE FUNCTION public.cap_legacy_league_catch()
RETURNS trigger
LANGUAGE plpgsql
SECURITY INVOKER
SET search_path TO 'public'
AS $function$
BEGIN
  IF NEW.league_id IS NULL
     OR current_user IN ('postgres', 'supabase_admin')
     OR COALESCE(auth.role(), '') = 'service_role' THEN
    RETURN NEW;
  END IF;

  IF NOT EXISTS (
    SELECT 1 FROM public.leagues l
    WHERE l.id = NEW.league_id
      AND l.status = 'in_progress'
      AND NOW() <= l.end_time + interval '1 hour'
  ) THEN
    RAISE EXCEPTION '대회 조과를 올릴 수 있는 시간이 지났어요.';
  END IF;

  RETURN NEW;
END;
$function$;

REVOKE EXECUTE ON FUNCTION public.cap_legacy_league_catch() FROM anon, authenticated, PUBLIC;

DROP TRIGGER IF EXISTS posts_cap_legacy_league_catch ON public.posts;
CREATE TRIGGER posts_cap_legacy_league_catch
  BEFORE INSERT ON public.posts
  FOR EACH ROW
  EXECUTE FUNCTION public.cap_legacy_league_catch();
