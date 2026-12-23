-- search_path 가 안 고정된 함수 13개를 public 으로 고정한다.
--
-- search_path 를 고정하지 않으면, 호출자가 자기 search_path 앞에 다른
-- 스키마를 끼워 넣어 함수 안의 이름 해석을 바꿀 수 있다.
--
-- **심각도는 낮다.** 이 13개는 전부 SECURITY INVOKER 라서 호출자 권한으로
-- 돈다 — 자기 search_path 를 바꿔도 원래 가진 권한 이상을 얻지 못한다.
-- 위험한 쪽은 SECURITY DEFINER 인데(소유자 권한으로 가짜 객체를 쓰게 된다)
-- 여기엔 하나도 없다. 그래도 비용이 없으니 굳힌다.
--
-- CREATE OR REPLACE 로 본문을 다시 쓰지 않는다. ALTER FUNCTION 은 설정만
-- 바꾸므로 본문을 옮겨 적다가 틀릴 여지가 없다.
--
-- public 만 넣어도 되는 이유: get_followers / get_following 이 다른 스키마를
-- 쓰지만 `auth.uid()` 처럼 **스키마를 명시**한다. 명시된 참조는 search_path
-- 와 무관하다. 확장 함수나 연산자(pg_trgm 의 % 등)를 쓰는 함수는 없다 —
-- 있으면 extensions 도 경로에 넣어야 했다.

-- 트리거 함수 (5)
ALTER FUNCTION public.calc_post_score()                SET search_path = public;
ALTER FUNCTION public.enforce_initial_review_status()  SET search_path = public;
ALTER FUNCTION public.tg_ad_feeds_updated_at()         SET search_path = public;
ALTER FUNCTION public.tg_slope_reports_updated_at()    SET search_path = public;
ALTER FUNCTION public.tg_slopes_updated_at()           SET search_path = public;

-- 조회 함수 (8)
ALTER FUNCTION public.get_followers(uuid, integer, integer)        SET search_path = public;
ALTER FUNCTION public.get_following(uuid, integer, integer)        SET search_path = public;
ALTER FUNCTION public.get_league_ranking(uuid)                     SET search_path = public;
ALTER FUNCTION public.get_league_score_ranking(integer, integer)   SET search_path = public;
ALTER FUNCTION public.get_personal_score_ranking(integer, integer) SET search_path = public;
ALTER FUNCTION public.get_user_league_stats(uuid)                  SET search_path = public;
ALTER FUNCTION public.get_user_season_stats(uuid)                  SET search_path = public;
ALTER FUNCTION public.league_user_score(uuid, uuid, text, integer) SET search_path = public;
