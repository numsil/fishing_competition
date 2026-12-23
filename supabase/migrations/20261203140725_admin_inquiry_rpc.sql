-- 앱 안 문의함. 운영자가 폰에서 문의를 읽고 답할 수 있게 한다.
--
-- 문의는 시드 관리자 계정(00000000-…0001)으로 모인다. 운영자 본인 계정
-- (role = 'admin')은 그 대화의 **참가자가 아니다** — conversations/messages
-- 의 RLS 는 user1_id/user2_id 만 통과시키므로, 앱에서 평소 쪽지 경로로는
-- 그 대화가 아예 보이지 않는다. 그래서 SECURITY DEFINER 로 뚫는다.
--
-- 창구를 시드 관리자로 유지하는 이유: 사용자에게는 'NAKSTAR 관리자' 한
-- 곳만 보이고, 운영자 개인 이름이 노출되지 않는다. 답장도 그 이름으로 간다.
--
-- 권한: 호출자가 role='admin' 인 활성 계정이어야 한다. service_role(어드민
-- 웹)은 auth.uid() 가 없으므로 auth.role() 로 따로 통과시킨다 —
-- SECURITY DEFINER 안에서 current_user 는 소유자라 쓸 수 없다.

-- 호출자가 운영자인가. 세 RPC 가 공유한다.
CREATE OR REPLACE FUNCTION public.is_inquiry_operator()
RETURNS boolean LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = public
AS $$
BEGIN
  IF auth.role() = 'service_role' THEN RETURN true; END IF;
  RETURN EXISTS (
    SELECT 1 FROM users u
    WHERE u.id = auth.uid() AND u.role = 'admin' AND u.status = 'active'
  );
END;
$$;

COMMENT ON FUNCTION public.is_inquiry_operator() IS
  '문의함을 쓸 수 있는 호출자인가(role=admin 또는 service_role).';

-- 1) 목록. 메시지가 한 번이라도 오간 대화만.
CREATE OR REPLACE FUNCTION public.admin_inquiry_list()
RETURNS TABLE (
  conversation_id  uuid,
  user_id          uuid,
  username         text,
  avatar_url       text,
  last_message     text,
  last_message_at  timestamptz,
  unread_count     integer
) LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = public
AS $$
DECLARE v_admin uuid := '00000000-0000-0000-0000-000000000001'::uuid;
BEGIN
  IF NOT public.is_inquiry_operator() THEN
    RAISE EXCEPTION 'unauthorized';
  END IF;

  RETURN QUERY
  SELECT c.id,
         u.id, u.username, u.avatar_url,
         c.last_message, c.last_message_at,
         CASE WHEN c.user1_id = v_admin THEN c.unread_count_user1
              ELSE c.unread_count_user2 END
  FROM conversations c
  JOIN users u
    ON u.id = CASE WHEN c.user1_id = v_admin THEN c.user2_id ELSE c.user1_id END
  WHERE v_admin IN (c.user1_id, c.user2_id)
    AND c.last_message IS NOT NULL
  ORDER BY c.last_message_at DESC NULLS LAST
  LIMIT 100;
END;
$$;

COMMENT ON FUNCTION public.admin_inquiry_list() IS
  '문의함 목록. 시드 관리자에게 온 대화 + 상대 유저 + 안읽음 수.';

-- 2) 메시지 조회 + 읽음 처리.
--
-- 읽음 처리를 조회에 **붙여 둔다.** 따로 떼면 호출부가 잊어버리고, 실제로
-- 어드민 웹이 그 RPC 의 실패를 무시하고 있었다. 한 번에 끝낸다.
CREATE OR REPLACE FUNCTION public.admin_inquiry_messages(p_conv_id uuid)
RETURNS TABLE (
  id          uuid,
  sender_id   uuid,
  content     text,
  is_read     boolean,
  created_at  timestamptz
) LANGUAGE plpgsql SECURITY DEFINER SET search_path = public
AS $$
DECLARE v_admin uuid := '00000000-0000-0000-0000-000000000001'::uuid;
BEGIN
  IF NOT public.is_inquiry_operator() THEN
    RAISE EXCEPTION 'unauthorized';
  END IF;

  -- 시드 관리자의 대화가 아니면 열어 주지 않는다. 운영자라도 남의 쪽지를
  -- 이 경로로 읽을 수는 없어야 한다.
  IF NOT EXISTS (
    SELECT 1 FROM conversations c
    WHERE c.id = p_conv_id AND v_admin IN (c.user1_id, c.user2_id)
  ) THEN
    RAISE EXCEPTION 'unauthorized';
  END IF;

  UPDATE conversations c SET
    unread_count_user1 = CASE WHEN c.user1_id = v_admin THEN 0 ELSE c.unread_count_user1 END,
    unread_count_user2 = CASE WHEN c.user2_id = v_admin THEN 0 ELSE c.unread_count_user2 END
  WHERE c.id = p_conv_id;

  UPDATE messages m SET is_read = true
  WHERE m.conversation_id = p_conv_id AND m.sender_id <> v_admin AND m.is_read = false;

  RETURN QUERY
  SELECT m.id, m.sender_id, m.content, m.is_read, m.created_at
  FROM messages m
  WHERE m.conversation_id = p_conv_id
  ORDER BY m.created_at ASC
  LIMIT 500;
END;
$$;

COMMENT ON FUNCTION public.admin_inquiry_messages(uuid) IS
  '문의 대화의 메시지 + 읽음 처리를 한 번에.';

-- 3) 답장. 메시지 저장과 대화방 갱신이 **한 트랜잭션**이다.
--
-- 어드민 웹은 이것을 INSERT 와 RPC 두 번으로 나눠 하고 있었다. 뒤가
-- 실패하면 메시지만 남아 목록에 안 뜨고, 사용자가 다시 누르면 같은 답장이
-- 두 번 들어간다 — 2026-12-03 에 실제로 그렇게 중복이 생겼다. 함수 하나로
-- 묶으면 그 상태가 존재할 수 없다.
CREATE OR REPLACE FUNCTION public.admin_inquiry_reply(p_conv_id uuid, p_content text)
RETURNS uuid LANGUAGE plpgsql SECURITY DEFINER SET search_path = public
AS $$
DECLARE
  v_admin uuid := '00000000-0000-0000-0000-000000000001'::uuid;
  v_text  text := btrim(p_content);
  v_id    uuid;
BEGIN
  IF NOT public.is_inquiry_operator() THEN
    RAISE EXCEPTION 'unauthorized';
  END IF;
  IF v_text = '' OR v_text IS NULL THEN
    RAISE EXCEPTION 'empty content';
  END IF;
  IF NOT EXISTS (
    SELECT 1 FROM conversations c
    WHERE c.id = p_conv_id AND v_admin IN (c.user1_id, c.user2_id)
  ) THEN
    RAISE EXCEPTION 'unauthorized';
  END IF;

  -- trg_message_notify 가 여기서 사용자에게 'dm' 알림·푸시를 보낸다.
  -- 받는 쪽이 사용자이므로 문의 팬아웃은 일어나지 않는다.
  INSERT INTO messages (conversation_id, sender_id, content)
  VALUES (p_conv_id, v_admin, v_text)
  RETURNING id INTO v_id;

  UPDATE conversations c SET
    last_message       = v_text,
    last_message_at    = NOW(),
    unread_count_user1 = CASE WHEN c.user2_id = v_admin THEN c.unread_count_user1 + 1 ELSE c.unread_count_user1 END,
    unread_count_user2 = CASE WHEN c.user1_id = v_admin THEN c.unread_count_user2 + 1 ELSE c.unread_count_user2 END,
    user1_hidden_at    = CASE WHEN c.user2_id = v_admin THEN NULL ELSE c.user1_hidden_at END,
    user2_hidden_at    = CASE WHEN c.user1_id = v_admin THEN NULL ELSE c.user2_hidden_at END
  WHERE c.id = p_conv_id;

  RETURN v_id;
END;
$$;

COMMENT ON FUNCTION public.admin_inquiry_reply(uuid, text) IS
  '문의 답장. 메시지 저장 + 대화방 갱신을 한 트랜잭션으로 — 고아 메시지가 생길 수 없다.';

-- 로그인하지 않은 호출자에게는 아예 열지 않는다. 함수 안에서도 막지만,
-- 권한 자체를 주지 않는 편이 한 겹 더 두텁다.
REVOKE EXECUTE ON FUNCTION public.is_inquiry_operator()            FROM anon, PUBLIC;
REVOKE EXECUTE ON FUNCTION public.admin_inquiry_list()             FROM anon, PUBLIC;
REVOKE EXECUTE ON FUNCTION public.admin_inquiry_messages(uuid)     FROM anon, PUBLIC;
REVOKE EXECUTE ON FUNCTION public.admin_inquiry_reply(uuid, text)  FROM anon, PUBLIC;
GRANT  EXECUTE ON FUNCTION public.admin_inquiry_list()             TO authenticated, service_role;
GRANT  EXECUTE ON FUNCTION public.admin_inquiry_messages(uuid)     TO authenticated, service_role;
GRANT  EXECUTE ON FUNCTION public.admin_inquiry_reply(uuid, text)  TO authenticated, service_role;
