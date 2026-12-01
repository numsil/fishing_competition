-- 참가자가 2명 미만이면 대회를 시작할 수 없게 막는다.
--
-- 왜: 혼자 있는 리그를 시작하면 순위표에 한 명만 올라가고, 그 기록이
-- 시즌 점수와 랭킹 보너스에까지 들어간다. 겨룬 상대가 없는 기록이다.
-- 앱에서도 버튼을 막지만, 앱을 거치지 않는 요청까지 여기서 막는다.
--
-- 상태를 되돌리는 경우(진행중 → 진행중 외)는 건드리지 않는다. 종료·취소,
-- 그리고 auto-complete-leagues cron 의 완료 처리도 영향받지 않는다.
--
-- 되돌리기: DROP TRIGGER trg_min_participants_to_start ON public.leagues;

CREATE OR REPLACE FUNCTION public.enforce_min_participants_to_start()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  approved_count int;
  min_required CONSTANT int := 2;  -- 앱의 kMinLeagueParticipants 와 같은 값
BEGIN
  -- 모집중 → 진행중 으로 넘어가는 순간만 본다.
  IF NEW.status = 'in_progress' AND OLD.status IS DISTINCT FROM 'in_progress' THEN
    SELECT count(*) INTO approved_count
    FROM public.league_participants
    WHERE league_id = NEW.id
      AND status = 'approved';

    IF approved_count < min_required THEN
      RAISE EXCEPTION
        '참가자가 %명 이상이어야 대회를 시작할 수 있습니다. (현재 %명)',
        min_required, approved_count
        USING ERRCODE = 'check_violation';
    END IF;
  END IF;

  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_min_participants_to_start ON public.leagues;

CREATE TRIGGER trg_min_participants_to_start
  BEFORE UPDATE ON public.leagues
  FOR EACH ROW
  EXECUTE FUNCTION public.enforce_min_participants_to_start();
