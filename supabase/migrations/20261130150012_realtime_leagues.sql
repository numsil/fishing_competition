-- leagues 테이블을 Realtime publication 에 추가한다.
--
-- 왜: 리그 상태(모집중 → 진행중 → 종료/취소)가 바뀌어도 앱은 그걸 알
-- 방법이 없었다. 시작만 notifications 트리거로 간접 통보했고, 종료는
-- 아무 신호가 없다 — 특히 auto-complete-leagues cron 이 끝낸 리그는
-- 누구도 알려 주지 않는다. 그래서 목록은 5분 캐시가 끝날 때까지
-- '모집중' 으로 남고, 들어가 보면 진행중이라 둘이 어긋났다.
-- 앱을 껐다 켜야 맞는다는 제보가 이것이다.
--
-- 무엇이 나가나: leagues 행은 공개 정보다(제목·장소·시각·상태). 비공개
-- 리그도 목록에 제목이 보이므로 Realtime 으로 나간다고 새로 드러나는
-- 것은 없다. 행 수는 수십 개이고 변경은 드물어 egress 부담도 작다.
--
-- 되돌리기: ALTER PUBLICATION supabase_realtime DROP TABLE public.leagues;

DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM pg_publication_tables
    WHERE pubname = 'supabase_realtime'
      AND schemaname = 'public'
      AND tablename = 'leagues'
  ) THEN
    ALTER PUBLICATION supabase_realtime ADD TABLE public.leagues;
  END IF;
END $$;
