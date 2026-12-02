-- 리그가 종료되면 **무조건** 보너스를 지급한다.
--
-- 지금까지는 보너스를 주는 곳이 둘뿐이었다: cron(auto_complete_expired_leagues)
-- 과 앱의 updateLeagueStatus. 그런데 앱은 두 번에 나눠 호출한다 —
--
--   ① leagues.status = 'completed' 로 수정
--   ② save_league_rank_bonuses RPC 호출
--
-- ①이 성공하고 ②가 실패하면(네트워크 끊김, 앱 종료, 관리자 대시보드처럼
-- 상태만 바꾸는 다른 경로) **종료됐는데 보너스가 없는 리그**가 남고, 재시도
-- 하는 곳이 없어 영영 안 들어온다. 실제로 그랬다: 11/28 백곡지(16명·30조과)
-- 와 10/11 백곡지(5명)가 참가자 전원 보너스 0인 채로 한 달 넘게 있었다.
--
-- 지급을 트리거로 옮기면 누가 어떤 경로로 종료하든 **같은 트랜잭션에서**
-- 지급된다. 빠질 수가 없다.
--
-- 앱과 cron 의 기존 호출은 그대로 둔다. save_league_rank_bonuses 는 값을
-- 더하지 않고 덮어쓰므로 두 번 불려도 결과가 같다. 구버전 앱을 쓰는
-- 사람에게도 트리거가 먼저 처리하므로 문제없다.

CREATE OR REPLACE FUNCTION public.award_bonus_on_complete()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  -- 종료로 **바뀌는** 순간에만. 이미 completed 인 행을 다른 이유로 수정할
  -- 때마다 다시 계산하면 rank_bonus_earned_at 이 계속 갱신돼 시즌 집계가
  -- 흔들린다.
  IF NEW.status = 'completed' AND OLD.status IS DISTINCT FROM 'completed' THEN
    PERFORM save_league_rank_bonuses(NEW.id);
  END IF;
  RETURN NEW;
END;
$$;

COMMENT ON FUNCTION public.award_bonus_on_complete() IS
  '리그가 completed 로 바뀌면 같은 트랜잭션에서 보너스를 지급한다. '
  '앱이 두 번에 나눠 호출하다 ②가 실패하면 보너스가 영영 안 들어오던 것을 막는다.';

DROP TRIGGER IF EXISTS trg_award_bonus_on_complete ON public.leagues;

CREATE TRIGGER trg_award_bonus_on_complete
  AFTER UPDATE OF status ON public.leagues
  FOR EACH ROW
  EXECUTE FUNCTION public.award_bonus_on_complete();
