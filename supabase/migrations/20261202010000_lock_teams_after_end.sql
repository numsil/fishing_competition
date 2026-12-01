-- 끝난 대회의 팀 배정을 못 바꾸게 막는다.
--
-- 팀 점수는 따로 저장하지 않는다. 개인 순위를 **현재** team_id 로 묶어
-- 더한 값이다(league_repository.dart 의 '팀전' 주석). 그래서 종료 뒤에
-- 팀을 옮기면 **끝난 대회의 팀 순위가 바뀐다.**
--
--   · 참가자 선택 모드: 진 팀 사람이 이긴 팀으로 옮기면 자기 조과가
--     그 팀 점수에 더해진다. 빠지면 그 팀 점수가 깎인다.
--   · 호스트 배정 모드: 호스트가 셔플 한 번으로 결과를 뒤집을 수 있다.
--
-- 팀 변경 RPC 네 개(set_my_league_team, create_my_league_team,
-- assign_league_teams, shuffle_league_teams)는 리그 상태를 전혀 보지
-- 않았다. 네 개를 각각 고치는 대신 트리거 하나로 막는다 — 모든 경로가
-- 결국 league_participants.team_id 를 바꾸므로 여기 한 곳이면 되고,
-- 앞으로 생길 경로도 자동으로 걸린다.
--
-- 진행중에는 허용한다. 호스트가 잘못 배정한 것을 대회 중에 고쳐야 한다.
--
-- 되돌리기:
--   DROP TRIGGER trg_lock_team_after_end ON public.league_participants;
--   DROP FUNCTION public.lock_team_after_end();

CREATE OR REPLACE FUNCTION public.lock_team_after_end()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_status text;
BEGIN
  -- 팀이 안 바뀌면 볼 것 없다. 점수·상태 등 다른 컬럼 수정은 그대로 둔다
  -- (종료 시 랭킹 보너스를 적립하는 save_league_rank_bonuses 포함).
  IF NEW.team_id IS NOT DISTINCT FROM OLD.team_id THEN
    RETURN NEW;
  END IF;

  SELECT status INTO v_status FROM public.leagues WHERE id = NEW.league_id;

  IF v_status IN ('completed', 'canceled') THEN
    RAISE EXCEPTION '끝난 대회의 팀은 바꿀 수 없습니다.'
      USING ERRCODE = 'check_violation';
  END IF;

  RETURN NEW;
END;
$$;

REVOKE ALL ON FUNCTION public.lock_team_after_end() FROM PUBLIC, anon, authenticated;

DROP TRIGGER IF EXISTS trg_lock_team_after_end ON public.league_participants;
CREATE TRIGGER trg_lock_team_after_end
  BEFORE UPDATE ON public.league_participants
  FOR EACH ROW EXECUTE FUNCTION public.lock_team_after_end();

COMMENT ON FUNCTION public.lock_team_after_end() IS
  '종료·취소된 리그에서 league_participants.team_id 변경을 거부한다. 팀 순위는 현재 team_id 로 실시간 집계되므로, 종료 후 변경은 끝난 결과를 바꾼다.';
