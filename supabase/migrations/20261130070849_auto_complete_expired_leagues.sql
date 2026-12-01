-- 종료 시각이 지난 리그를 자동으로 종료한다.
--
-- 호스트가 '대회 종료'를 누르지 않으면 리그가 in_progress 로 남는다. 상태만
-- 어색한 게 아니라, 종료 시 돌아가는 save_league_rank_bonuses 가 실행되지
-- 않아 참가자들이 받아야 할 순위 보너스를 못 받는다. 그 점수는 시즌 랭킹
-- (get_league_score_ranking) 에 들어가므로 손해가 계속 쌓인다.
--
-- 기준은 '날짜'가 아니라 leagues.end_time 이다. 이 앱의 리그는 대부분
-- 자정을 넘긴다 — 최근 10개 중 8개가 그랬고, 01:20 / 02:30 / 다음날 09:00
-- 처럼 끝난다. '다음날 0시' 같은 날짜 기준으로 자르면 야습이 진행 중에
-- 잘린다. 호스트가 이미 종료 시각을 정확히 넣고 있으므로 그것을 믿는다.
--
-- 1시간 유예를 둔다. 종료 직후 바로 잠그면 철수하면서 늦게 올리는 조과가
-- 들어갈 자리가 없다.
--
-- recruiting 은 건드리지 않는다. 시작조차 안 한 리그라 조과가 없고, 순위
-- 보너스를 줄 근거가 없다.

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
      AND end_time < NOW() - INTERVAL '1 hour'
    ORDER BY end_time
  LOOP
    -- 호스트가 버튼을 눌렀을 때와 같은 순서다 (updateLeagueStatus 참고):
    -- 상태를 바꾸고 순위 보너스를 지급한다.
    UPDATE leagues SET status = 'completed' WHERE id = v_id;
    PERFORM save_league_rank_bonuses(v_id);
    v_n := v_n + 1;
  END LOOP;

  RETURN v_n;
END;
$function$;

COMMENT ON FUNCTION public.auto_complete_expired_leagues() IS
  '종료 시각 + 1시간이 지난 in_progress 리그를 completed 로 바꾸고 순위 보너스를 지급한다. cron 이 10분마다 호출한다.';

-- 10분마다 점검한다. 유예가 1시간이므로 실제 종료는 종료 시각 +1:00 ~ +1:10
-- 사이에 일어난다. 대상이 없으면 즉시 끝나는 쿼리라 부담은 없다.
SELECT cron.unschedule('auto-complete-leagues')
WHERE EXISTS (SELECT 1 FROM cron.job WHERE jobname = 'auto-complete-leagues');

SELECT cron.schedule(
  'auto-complete-leagues',
  '*/10 * * * *',
  $cron$SELECT public.auto_complete_expired_leagues();$cron$
);
