-- 자주 쓰이게 될 외래키에 인덱스를 깐다.
--
-- 지금은 어느 테이블도 300KB 를 넘지 않아 플래너가 어차피 순차 스캔을
-- 고른다. 효과는 데이터가 쌓인 뒤에 나온다. 미리 깔아 두는 이유는
-- 그때는 이미 느려진 뒤라 급하게 손대게 되기 때문이다.
--
-- 고른 기준: 외래키인데 인덱스가 없고(Supabase 린터 18건), 그중 **사람이
-- 늘어나면 같이 늘어나는** 것들. 광고·슬로프·배지처럼 건수가 고정이거나
-- 아직 안 쓰는 것은 뺐다.
--
-- 되돌리기: DROP INDEX 로 하나씩. 인덱스는 동작을 바꾸지 않으므로
-- 되돌릴 일은 거의 없다.

-- 내가 누른 좋아요 모아보기, 탈퇴 시 정리
CREATE INDEX IF NOT EXISTS idx_post_likes_user
  ON public.post_likes (user_id);

-- 내가 쓴 댓글, 탈퇴 시 정리
CREATE INDEX IF NOT EXISTS idx_post_comments_user
  ON public.post_comments (user_id);

-- '누가 나에게' 알림을 보냈는지. 알림함은 가장 자주 열리는 화면이다.
CREATE INDEX IF NOT EXISTS idx_notifications_actor
  ON public.notifications (actor_id);

-- 내가 연 리그 목록
CREATE INDEX IF NOT EXISTS idx_leagues_host
  ON public.leagues (host_id);

-- 대화방의 메시지를 보낸 사람으로 거를 때
CREATE INDEX IF NOT EXISTS idx_messages_sender
  ON public.messages (sender_id);

-- 내가 올린 인증 요청
CREATE INDEX IF NOT EXISTS idx_catch_verifications_submitter
  ON public.catch_verifications (submitter_id);
