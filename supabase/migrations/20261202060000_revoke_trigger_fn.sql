-- 트리거 함수는 REST 로 부를 이유가 없다.
--
-- award_bonus_on_complete() 는 trg_award_bonus_on_complete 전용인데
-- /rest/v1/rpc/award_bonus_on_complete 로 누구나(anon 포함) 호출할 수 있게
-- 노출돼 있었다. plpgsql 트리거 함수라 트리거 밖에서 부르면 에러로 끝나
-- 악용은 안 되지만, 부를 수 있는 것 자체가 불필요하다.
REVOKE EXECUTE ON FUNCTION public.award_bonus_on_complete() FROM anon, authenticated, PUBLIC;

-- save_league_rank_bonuses 는 **아직 건드리지 않는다.** 이미 배포된 구버전
-- 앱이 리그 종료 직후 이 RPC 를 부른다. 지금 막으면 그 앱에서 종료는 됐는데
-- 에러가 뜬다 (보너스는 트리거가 이미 지급한 뒤라 기능은 멀쩡하지만
-- 사용자에게는 실패로 보인다). 1.0.8 이 충분히 퍼진 뒤에 막는다.
