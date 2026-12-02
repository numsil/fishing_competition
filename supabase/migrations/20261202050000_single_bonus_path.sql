-- 보너스 지급 경로를 **하나로** 줄인다.
--
-- 어제까지 지급 경로가 둘이었다(앱의 updateLeagueStatus, cron). 앱이 상태
-- 변경과 보너스를 두 번에 나눠 호출하는 바람에 ②가 실패하면 보너스가
-- 영영 안 들어왔고, 실제로 리그 2건이 그 상태로 한 달 넘게 있었다.
--
-- 그래서 트리거(trg_award_bonus_on_complete)를 넣었는데, 기존 호출을
-- 지우지 않아 경로가 **셋으로 늘었다.** 다음에 보너스 규칙을 바꿀 사람이
-- 세 군데를 봐야 한다 — 고치려던 문제를 키운 셈이다.
--
-- cron 의 명시적 호출을 뺀다. cron 은 상태만 바꾸고, 지급은 트리거가 한다.
-- 앱(구버전 포함)의 RPC 호출은 남겨 둔다 — 이미 배포된 앱에서 지울 수 없고,
-- save_league_rank_bonuses 는 더하지 않고 덮어쓰므로 두 번 불려도 결과가
-- 같다. 신규 앱에서는 호출 자체를 뺀다(다음 버전).

CREATE OR REPLACE FUNCTION public.auto_complete_expired_leagues()
RETURNS integer
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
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
    -- 상태만 바꾼다. 보너스는 trg_award_bonus_on_complete 가 **같은
    -- 트랜잭션에서** 지급한다. 여기서 또 부르면 경로가 둘이 된다.
    UPDATE leagues SET status = 'completed' WHERE id = v_id;
    v_n := v_n + 1;
  END LOOP;

  RETURN v_n;
END;
$$;

COMMENT ON FUNCTION public.auto_complete_expired_leagues() IS
  '종료 시각 +1시간이 지난 진행중 리그를 종료시킨다. 보너스 지급은 '
  'trg_award_bonus_on_complete 가 맡는다 — 여기서 부르지 말 것.';
