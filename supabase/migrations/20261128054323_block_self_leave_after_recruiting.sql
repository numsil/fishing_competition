-- 참가자 본인은 리그가 모집중(recruiting)일 때만 나갈 수 있다.
--
-- 2026-11-28 백곡지 리그에서 시작 직후 참가자 화면이 캐시된 '모집중'
-- 상태로 남아 '참가 취소'가 노출됐고, 서버가 상태와 무관하게 본인
-- DELETE 를 허용해 진행중 리그에서 참가 행이 삭제됐다.
-- 진행중/종료/취소 리그에서 본인 이탈을 막는다 (종료 리그 전적 보호 포함).
-- 호스트의 추방/거절은 기존대로 허용한다.

DROP POLICY IF EXISTS "Users can leave or hosts can remove participants."
  ON public.league_participants;

CREATE POLICY "Users can leave or hosts can remove participants."
  ON public.league_participants
  FOR DELETE USING (
    (
      auth.uid() = user_id
      AND EXISTS (
        SELECT 1 FROM public.leagues l
        WHERE l.id = league_participants.league_id
          AND l.status = 'recruiting'
      )
    )
    OR EXISTS (
      SELECT 1 FROM public.leagues l
      WHERE l.id = league_participants.league_id
        AND l.host_id = auth.uid()
    )
  );
