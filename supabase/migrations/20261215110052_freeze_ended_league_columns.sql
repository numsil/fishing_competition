-- 끝난 리그(종료·취소)의 순위에 영향 주는 값을 서버에서 잠근다
--
-- ## 왜
--
-- 앱에서는 끝난 리그를 열면 입력칸이 전부 잠겨 있다
-- (league_create_screen.dart 의 leagueEditIsLocked). 그런데 그 잠금은
-- **화면에만** 있다. leagues 의 UPDATE 정책은
--   "League hosts can update their leagues." USING (auth.uid() = host_id)
-- 하나뿐이라 컬럼 제한이 없고, 익명 키는 APK 안에 들어 있다. 즉 호스트는
-- 앱을 거치지 않고 자기 리그의 **아무 컬럼이나** 바꿀 수 있다:
--
--   PATCH /rest/v1/leagues?id=eq.<내 리그>   {"rule":"합산 길이"}
--
-- 순위는 저장된 값이 아니라 볼 때마다 get_league_ranking 이 다시 계산한다.
-- 그 함수는 leagues.rule 과 leagues.catch_limit 를 읽어 정렬 기준을 정하므로,
-- 끝난 대회의 규칙을 '최대어' → '합산 길이' 로 바꾸면 **이미 확정됐던 1등이
-- 바뀐다.** 상금을 나눠준 뒤에 순위가 달라질 수 있다는 뜻이다. 시즌 통계
-- (get_user_season_stats) 도 같은 계산을 쓰므로 함께 흔들린다.
--
-- 같은 방식으로 status 를 completed → in_progress 로 되돌리면 끝난 대회에
-- 다시 조과를 올릴 수 있고, 시작·종료 시각을 고치면 대회 기록 자체가 바뀐다.
--
-- ## 어떻게
--
-- BEFORE UPDATE 트리거 하나로, OLD.status 가 completed/canceled 일 때만
-- 검사한다. 진행 전·진행 중 리그는 전혀 건드리지 않는다.
--
-- **허용 목록(allowlist)** 방식이다. 바꿔도 되는 컬럼만 적고 나머지는 전부
-- 막는다. 금지 목록이면 나중에 컬럼이 추가될 때마다 구멍이 생기지만,
-- 허용 목록이면 새 컬럼은 자동으로 잠긴 쪽에 들어간다.
--
-- 바꿀 수 있는 것(과거 순위와 무관한 설명·사진):
--   title, description, short_description, location, lat, lng,
--   prize_info, intro_image_urls, allow_gallery, has_join_password
-- 잠기는 것:
--   status, host_id, start_time, end_time, rule, catch_limit,
--   entry_fee, max_participants, is_public, fish_types,
--   is_team_mode, team_assign_mode, team_capacity, created_at, started_at
--
-- ## SECURITY INVOKER 여야 하는 이유
--
-- 20261213142141_fix_posts_update_columns_guard.sql 과 같은 함정이다.
-- SECURITY DEFINER 로 만들면 함수 안에서 current_user 가 **함수 소유자
-- (postgres)** 가 되어, 아래 통과 조건에 항상 걸려 트리거가 통째로 무력화된다.
-- INVOKER 로 두면 일반 UPDATE 때는 current_user 가 실제 호출자
-- (authenticated) 이고, cancel_league / auto_complete_expired_leagues 같은
-- SECURITY DEFINER RPC 안에서는 postgres 라서 그대로 통과한다 — 양쪽 다 맞다.
-- (트리거 함수는 실행 권한 검사를 받지 않으므로 GRANT 는 필요 없다.)
--
-- ## 되돌리려면
--
--   DROP TRIGGER trg_freeze_ended_league ON public.leagues;
--   DROP FUNCTION public.enforce_ended_league_frozen();

CREATE OR REPLACE FUNCTION public.enforce_ended_league_frozen()
RETURNS trigger
LANGUAGE plpgsql
SECURITY INVOKER
SET search_path TO 'public'
AS $function$
DECLARE
  v_expected public.leagues;
BEGIN
  -- 아직 안 끝난 리그는 자유롭게 수정한다.
  IF OLD.status NOT IN ('completed', 'canceled') THEN
    RETURN NEW;
  END IF;

  -- DB 슈퍼유저 / service_role / SECURITY DEFINER RPC 는 통과.
  IF current_user IN ('postgres', 'supabase_admin')
     OR auth.role() = 'service_role' THEN
    RETURN NEW;
  END IF;

  -- 바꿔도 되는 컬럼만 NEW 값을 받아들이고, 나머지는 OLD 그대로여야 한다.
  v_expected := OLD;
  v_expected.title             := NEW.title;
  v_expected.description       := NEW.description;
  v_expected.short_description := NEW.short_description;
  v_expected.location          := NEW.location;
  v_expected.lat               := NEW.lat;
  v_expected.lng               := NEW.lng;
  v_expected.prize_info        := NEW.prize_info;
  v_expected.intro_image_urls  := NEW.intro_image_urls;
  v_expected.allow_gallery     := NEW.allow_gallery;
  v_expected.has_join_password := NEW.has_join_password;

  IF to_jsonb(NEW) IS DISTINCT FROM to_jsonb(v_expected) THEN
    RAISE EXCEPTION
      '끝난 리그는 규칙·시간·정원을 바꿀 수 없습니다 (LEAGUE_ENDED_FROZEN)'
      USING ERRCODE = 'check_violation';
  END IF;

  RETURN NEW;
END;
$function$;

COMMENT ON FUNCTION public.enforce_ended_league_frozen() IS
  '끝난 리그(completed/canceled)의 순위 관련 컬럼 동결. '
  'SECURITY DEFINER 로 바꾸지 말 것 — current_user 가 postgres 가 되어 '
  '트리거 전체가 무력화된다.';

DROP TRIGGER IF EXISTS trg_freeze_ended_league ON public.leagues;
CREATE TRIGGER trg_freeze_ended_league
  BEFORE UPDATE ON public.leagues
  FOR EACH ROW
  EXECUTE FUNCTION public.enforce_ended_league_frozen();
