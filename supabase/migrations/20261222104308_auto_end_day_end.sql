-- 자동 종료를 '끝나는 날 23시 59분(한국), 최소 1시간 뒤'로 (서버 2)
--
-- ⚠ 운영 적용 시점: 블라인드가 들어간 앱 1.0.9 가 두 스토어(애플·구글)에 나온 뒤, 사용자가
--   "켜자"고 할 때만. (12/22 사용자 결정: 블라인드는 1.0.10 따로가 아니라 1.0.9 에 같이 낸다.)
--   1.0.8 은 끝나는 시각 뒤에도 자동 종료 전까지 '조과 사진 등록' 버튼이 보이지만, 끝나는 시각
--   1시간 뒤부터는 서버(cap_legacy_league_catch)가 거절한다. 1.0.9 는 버튼을 숨기고 안내 한 줄을
--   띄운다. 1.0.8 에는 업데이트 창이 없어 옮길 수 없으니, 업데이트한 사람이 충분할 때 켠다.
--
-- 설계: docs/superpowers/specs/2026-12-22-blind-league-design.md (2. 서버 2)
-- 시험: supabase/tests/auto_end_day_end_test.sql
--
-- 규칙 함수 league_auto_end_at 의 본문만 바꾼다. 자동 종료 예약 작업
-- (auto_complete_expired_leagues)과 앱에 내려주는 계산된 칸(auto_end_at)이 모두 이 함수를
-- 쓰므로 함께 바뀐다. 앱은 칸으로 시각을 받으므로 다시 낼 필요가 없다.
-- 예약 작업은 10분마다라 실제 종료는 0시 무렵. 0시 전까지 올린 조과는 들어간다.
--
-- 예: 14:00 끝 → 그날 23:59 / 23:30 끝 → 다음 날 00:30 / 01:00 끝(자정 넘어) → 그날 23:59
--
-- ## 되돌리려면 (서버 1 의 본문)
--
--   CREATE OR REPLACE FUNCTION public.league_auto_end_at(p_end timestamptz)
--   RETURNS timestamptz LANGUAGE sql STABLE SET search_path TO 'public'
--   AS $function$ SELECT p_end + interval '1 hour'; $function$;

CREATE OR REPLACE FUNCTION public.league_auto_end_at(p_end timestamptz)
RETURNS timestamptz
LANGUAGE sql
STABLE
SET search_path TO 'public'
AS $function$
  SELECT GREATEST(
    p_end + interval '1 hour',
    ((p_end AT TIME ZONE 'Asia/Seoul')::date + time '23:59') AT TIME ZONE 'Asia/Seoul'
  );
$function$;
