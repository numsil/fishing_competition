-- 리그 보너스를 공정하게 고친다. 세 가지 문제가 있었다.
--
-- 1. **동점인데 점수가 달랐다.** ROW_NUMBER() 는 동점이어도 무조건 1,2,3,4
--    로 줄을 세운다. 정렬 기준(점수합·마리수·최대어)이 모두 같으면 DB 가
--    읽어온 순서대로 아무나 앞에 섰고, 같은 리그를 다시 계산하면 두 사람의
--    점수가 뒤바뀔 수도 있었다. 실제로 세 리그에서 벌어졌다 — 반칙ㄱㄱ 에서
--    둘 다 0마리인 두기몬이 16점, 김종수가 8점을 받았다.
--    → RANK() 로 바꾼다. 공동 3위 둘은 둘 다 3위 배율, 다음은 5위.
--
-- 2. **한 마리도 못 잡아도 등수 사다리를 탔다.** 두기몬은 아무것도 안 잡고
--    우승자(40점)의 40%인 16점을 받았다. 참가상이라기엔 너무 크고, 4명이
--    리그를 열고 닫기만 반복하면 한 바퀴에 88점이 쌓이는 농사가 된다.
--    → 등수 사다리는 **조과가 있는 사람만** 탄다.
--
-- 3. **나온 것 자체는 보상이 없어진다.** 낚시는 꽝이 흔하고, 꽝이라고
--    벌주면 리그에 안 나오게 된다.
--    → 승인 참가자 전원에게 **고정 참가 점수**를 준다. 참가는 등수가
--      아니므로 등수 배율을 쓰지 않는다. 모두 같은 값이어야 맞다.
--
-- 4. **인원 구간마다 점수가 절벽처럼 튀고, 큰 리그는 등수가 뭉개졌다.**
--    base 가 10 → 24 → 40 → 60 으로 구간 점프해서 6명 리그 우승 60점,
--    7명 리그 우승 168점이었다 (2.8배). 게다가 배율표의 칸이 6개로 고정
--    이라 리그가 커져도 칸이 늘지 않았다 — 백곡지(12명)에서 2마리 잡은
--    사람과 꽝이 똑같이 29점을 받았다(둘 다 6~10위 칸).
--    → 구간표를 버리고 인원수에 연속으로 비례하는 식으로 바꾼다.
--
--        보너스 = 2 × 인원 × (인원 - 등수 + 1)
--
--      계단이 없고(6명 72 → 7명 98), 등수마다 값이 다르며, 큰 리그가
--      여전히 더 가치 있다(20명 우승 800 > 4명 우승 32).
--
-- rank_bonus 한 칸에 '참가 + 등수' 를 합쳐 넣는다. 읽는 쪽
-- (get_league_score_ranking) 이 그대로 합산하므로 바꿀 것이 없다.

-- 참가 점수는 **한 곳에만** 적는다. 보너스를 주는 함수와 상한을 검사하는
-- 트리거가 각자 숫자를 들고 있으면 반드시 어긋난다 (실제로 이 값을 더하자
-- 마자 트리거 상한에 걸렸다).
CREATE OR REPLACE FUNCTION public.league_attendance_bonus()
RETURNS int
LANGUAGE sql
IMMUTABLE
SET search_path = public
AS $$ SELECT 5 $$;

COMMENT ON FUNCTION public.league_attendance_bonus() IS
  '리그에 나온 것 자체에 주는 고정 점수. 등수와 무관하므로 모두 같다.';

CREATE OR REPLACE FUNCTION public.save_league_rank_bonuses(p_league_id uuid)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
  DECLARE
    v_count  int;
    v_attend int := league_attendance_bonus();
    v_now    timestamptz := NOW();
  BEGIN
    SELECT COUNT(*)::int INTO v_count
    FROM league_participants
    WHERE league_id = p_league_id
      AND status = 'approved';

    IF v_count = 0 THEN RETURN; END IF;

    WITH scored AS (
      -- 조과가 있는 사람만 등수를 매긴다.
      SELECT r.user_id, r.total_score, r.total_count, r.best_score
      FROM get_league_ranking(p_league_id) r
      WHERE r.total_count > 0
    ),
    ranked AS (
      -- RANK(): 동점은 같은 등수. 공동 3위가 둘이면 다음은 5위.
      SELECT
        s.user_id,
        RANK() OVER (
          ORDER BY s.total_score DESC, s.total_count DESC, s.best_score DESC
        ) AS rk
      FROM scored s
    ),
    ladder AS (
      -- 2 * 인원 * (인원 - 등수 + 1). 꼴찌도 2*인원 은 받는다 —
      -- 잡았는데 0점이면 등수를 매긴 의미가 없다.
      SELECT
        r.user_id,
        (2 * v_count * GREATEST(v_count - r.rk + 1, 1))::int AS bonus
      FROM ranked r
    )
    UPDATE league_participants lp
    SET rank_bonus = v_attend
                     + COALESCE(
                         (SELECT l.bonus FROM ladder l WHERE l.user_id = lp.user_id),
                         0),
        rank_bonus_earned_at = v_now
    WHERE lp.league_id = p_league_id
      AND lp.status = 'approved';
  END;
$$;

COMMENT ON FUNCTION public.save_league_rank_bonuses(uuid) IS
  '리그 종료 시 보너스 지급. 승인 참가자 전원에게 고정 참가 점수(5), '
  '조과가 있는 사람에게 2*인원*(인원-등수+1). 동점은 같은 등수(RANK).';

-- 상한 검사도 참가 점수를 알아야 한다. 1위는 'n * base * 1.0 + 참가' 를
-- 받으므로, 참가분을 더하지 않으면 정상 지급이 조작으로 걸린다.
CREATE OR REPLACE FUNCTION public.validate_rank_bonus_update()
RETURNS trigger
LANGUAGE plpgsql
SET search_path = public
AS $$
DECLARE
  v_n   INT;
  v_max INT;
BEGIN
  -- 값이 바뀌지 않거나 0으로 리셋할 때는 통과
  IF NEW.rank_bonus = OLD.rank_bonus OR NEW.rank_bonus = 0 THEN
    RETURN NEW;
  END IF;

  SELECT COUNT(*) INTO v_n
  FROM league_participants
  WHERE league_id = NEW.league_id
    AND status = 'approved';

  -- 최대 허용값 = 1위 등수 점수(2 * n * n) + 참가 점수
  v_max := (2 * v_n * v_n) + league_attendance_bonus();

  IF NEW.rank_bonus > v_max THEN
    RAISE EXCEPTION
      'rank_bonus % exceeds allowed maximum % (participants=%)',
      NEW.rank_bonus, v_max, v_n;
  END IF;

  RETURN NEW;
END;
$$;
