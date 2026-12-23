-- 어드민 대시보드의 문의 답장이 **전송되지 않던 것**을 고친다.
--
-- 두 함수가 `auth.uid() <> p_sender_id` 면 거부했다. 어드민 대시보드는
-- service_role 키로 호출하고 service_role 에는 auth.uid() 가 없다(NULL) —
-- 그래서 무조건 'unauthorized' 로 터졌다.
--
-- 겉으로 보이던 증상:
--   · 답장 API 가 messages INSERT 는 성공시키고 RPC 에서 500 을 받아,
--     어드민 화면에는 "처리 실패" 로 보였다. 한 번 더 누르면 **같은 메시지가
--     또 들어갔다** (2026-12-03 13:04:10 / 13:04:16 중복 2건이 그것이다).
--   · conversations.last_message / unread 가 갱신되지 않아, 사용자 쪽
--     쪽지 목록은 답장이 오기 전 상태에 멈춰 있었다.
--   · on_dm_read 쪽은 에러를 무시해서 조용히 안 됐다. edge 로그에
--     `POST | 400 | /rpc/on_dm_read | node` 가 반복 찍혀 있다.
--
-- SECURITY DEFINER 안에서 current_user 는 소유자로 잡히므로 호출 주체는
-- auth.role()(JWT) 로 판별한다 — 이 레포의 기존 패턴과 같다
-- (20260701090000_secure_users_column_lock.sql 참고).
--
-- 권한이 새로 열리는 것은 없다: service_role 키는 이미 RLS 를 우회해
-- conversations 를 직접 UPDATE 할 수 있다. 여기서는 그 키가 **앱과 같은
-- 경로**를 쓰게 해 줄 뿐이다. 그래서 판단이 한 곳에 남는다.
--
-- 참가자 검사는 두 경로 모두에 그대로 남긴다. 원래 코드는 auth.uid() 가
-- 참가자인지 봤는데, 그 분기에서는 auth.uid() = p_sender_id 이므로
-- p_sender_id 로 보는 것과 같다 — 검사가 하나로 줄어든다.

CREATE OR REPLACE FUNCTION public.on_dm_sent(p_conv_id uuid, p_sender_id uuid, p_content text)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  -- 서버(service_role)가 아니면, 보내는 사람은 반드시 로그인한 본인이어야.
  IF auth.role() IS DISTINCT FROM 'service_role'
     AND (auth.uid() IS NULL OR auth.uid() <> p_sender_id) THEN
    RAISE EXCEPTION 'unauthorized';
  END IF;

  -- 두 경로 공통: 보내는 사람이 그 대화의 참가자여야.
  IF NOT EXISTS (
    SELECT 1 FROM conversations c
    WHERE c.id = p_conv_id AND p_sender_id IN (c.user1_id, c.user2_id)
  ) THEN
    RAISE EXCEPTION 'unauthorized';
  END IF;

  UPDATE conversations SET
    last_message       = p_content,
    last_message_at    = NOW(),
    unread_count_user1 = CASE WHEN user2_id = p_sender_id THEN unread_count_user1 + 1 ELSE unread_count_user1 END,
    unread_count_user2 = CASE WHEN user1_id = p_sender_id THEN unread_count_user2 + 1 ELSE unread_count_user2 END,
    user1_hidden_at    = CASE WHEN user2_id = p_sender_id THEN NULL ELSE user1_hidden_at END,
    user2_hidden_at    = CASE WHEN user1_id = p_sender_id THEN NULL ELSE user2_hidden_at END
  WHERE id = p_conv_id;
END;
$$;

CREATE OR REPLACE FUNCTION public.on_dm_read(p_conv_id uuid, p_reader_id uuid)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  IF auth.role() IS DISTINCT FROM 'service_role'
     AND (auth.uid() IS NULL OR auth.uid() <> p_reader_id) THEN
    RAISE EXCEPTION 'unauthorized';
  END IF;

  IF NOT EXISTS (
    SELECT 1 FROM conversations c
    WHERE c.id = p_conv_id AND p_reader_id IN (c.user1_id, c.user2_id)
  ) THEN
    RAISE EXCEPTION 'unauthorized';
  END IF;

  UPDATE conversations SET
    unread_count_user1 = CASE WHEN user1_id = p_reader_id THEN 0 ELSE unread_count_user1 END,
    unread_count_user2 = CASE WHEN user2_id = p_reader_id THEN 0 ELSE unread_count_user2 END
  WHERE id = p_conv_id;
END;
$$;

COMMENT ON FUNCTION public.on_dm_sent(uuid, uuid, text) IS
  '쪽지 전송 후 대화방 갱신(최근 메시지·안읽음). 앱은 본인 JWT 로, '
  '어드민 대시보드는 service_role 로 호출한다 — 양쪽 다 이 함수를 쓴다.';

COMMENT ON FUNCTION public.on_dm_read(uuid, uuid) IS
  '쪽지 읽음 처리(안읽음 0). 앱은 본인 JWT 로, 어드민 대시보드는 '
  'service_role 로 호출한다.';
