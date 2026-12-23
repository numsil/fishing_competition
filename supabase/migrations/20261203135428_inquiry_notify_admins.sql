-- 문의가 와도 아무도 모르던 것.
--
-- 「관리자에게 문의」는 시드 관리자 계정(00000000-…0001)으로 간다. 그
-- 계정으로는 아무도 폰에 로그인하지 않는다 — device_token 이 0개다. 그래서
-- `on_message_insert` 가 알림을 만들고 푸시까지 보내도, **받을 기기가 없어
-- 아무 데도 도착하지 않는다.** 어드민 웹을 직접 열어봐야만 알 수 있었고,
-- 실제로 11/23 문의 한 건이 열흘 넘게 답을 못 받았다.
--
-- 그래서 문의가 오면 **운영자 본인 계정**(role = 'admin')에도 알림을 보낸다.
-- 시드 관리자 앞으로 가는 기존 'dm' 알림은 그대로 둔다 — 어드민 웹의
-- 안읽음 표시가 그걸 쓴다.
--
-- 사용자 쪽은 아무것도 바뀌지 않는다. 창구는 여전히 'NAKSTAR 관리자'
-- 하나이고, 답장도 그 이름으로 간다.
--
-- 알림 타입을 'dm' 이 아니라 'inquiry' 로 따로 두는 이유: 'dm' 은 탭하면
-- 쪽지 목록(`/dm`)으로 가는데, 운영자는 그 대화의 참가자가 아니라서 목록에
-- 그 대화가 없다. 탭했더니 빈 목록이 나오는 길로 보내는 셈이다.
-- 'inquiry' 는 앱의 `routeFromNotification` 에서 `default → null` 로
-- 떨어지므로 **탭해도 아무 일이 일어나지 않는다**(깨지지 않는다). 앱에
-- 문의함이 생기면 그때 이 타입에 경로를 준다.

-- 1) 새 타입을 허용한다.
ALTER TABLE public.notifications DROP CONSTRAINT IF EXISTS notifications_type_check;
ALTER TABLE public.notifications ADD CONSTRAINT notifications_type_check
  CHECK (type = ANY (ARRAY[
    'dm', 'comment', 'follow',
    'league_catch_edit', 'league_invite', 'league_start', 'league_approved',
    'inquiry'
  ]));

-- 2) 푸시 제목에 'inquiry' 를 더한다. 나머지는 손대지 않는다.
CREATE OR REPLACE FUNCTION public.create_notification(
  p_recipient uuid, p_type text, p_actor uuid, p_target uuid, p_body text
) RETURNS void LANGUAGE plpgsql SECURITY DEFINER SET search_path = public
AS $$
DECLARE
    v_url text;
    v_key text;
    v_actor_name text;
    v_title text;
BEGIN
    -- 본인 행위는 알림 없음
    IF p_recipient = p_actor THEN RETURN; END IF;

    -- 차단 관계(양방향)면 알림 없음
    IF EXISTS (
        SELECT 1 FROM public.blocks
        WHERE (blocker_id = p_recipient AND blocked_id = p_actor)
           OR (blocker_id = p_actor AND blocked_id = p_recipient)
    ) THEN RETURN; END IF;

    INSERT INTO public.notifications(user_id, type, actor_id, target_id, body)
    VALUES (p_recipient, p_type, p_actor, p_target, p_body);

    -- 푸시 발송 (Vault 시크릿 사용)
    SELECT decrypted_secret INTO v_url FROM vault.decrypted_secrets WHERE name = 'project_url';
    SELECT decrypted_secret INTO v_key FROM vault.decrypted_secrets WHERE name = 'service_role_key';
    IF v_url IS NULL OR v_key IS NULL THEN RETURN; END IF;

    SELECT username INTO v_actor_name FROM public.users WHERE id = p_actor;
    v_title := CASE p_type
        WHEN 'dm' THEN COALESCE(v_actor_name, '낚시친구')
        WHEN 'comment' THEN '새 댓글'
        WHEN 'follow' THEN '새 팔로워'
        WHEN 'league_catch_edit' THEN '조과 기록 수정'
        WHEN 'league_invite' THEN '리그 초대'
        WHEN 'league_start' THEN '리그 시작'
        WHEN 'league_approved' THEN '참가 승인'
        WHEN 'inquiry' THEN '새 문의'
        ELSE '알림' END;

    PERFORM net.http_post(
        url := v_url || '/functions/v1/send-push',
        headers := jsonb_build_object(
            'Content-Type', 'application/json',
            'Authorization', 'Bearer ' || v_key
        ),
        body := jsonb_build_object(
            'user_id', p_recipient,
            'title', v_title,
            'body', p_body,
            'data', jsonb_build_object('type', p_type, 'target_id', p_target, 'actor_id', p_actor)
        )
    );
END;
$$;

-- 3) 문의가 시드 관리자에게 오면, 운영자들에게도 보낸다.
CREATE OR REPLACE FUNCTION public.on_message_insert() RETURNS trigger
LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
DECLARE
    v_recipient uuid;
    v_admin     uuid;
BEGIN
    SELECT CASE WHEN user1_id = NEW.sender_id THEN user2_id ELSE user1_id END
      INTO v_recipient FROM public.conversations WHERE id = NEW.conversation_id;

    IF v_recipient IS NULL THEN RETURN NEW; END IF;

    PERFORM public.create_notification(
        v_recipient, 'dm', NEW.sender_id, NEW.conversation_id, left(NEW.content, 100));

    -- 받는 쪽이 시드 관리자일 때만. 관리자가 **답장**할 때는 받는 쪽이
    -- 사용자이므로 여기 들어오지 않는다.
    IF v_recipient = '00000000-0000-0000-0000-000000000001'::uuid THEN
        FOR v_admin IN
            SELECT u.id FROM public.users u
            WHERE u.role = 'admin'
              AND u.status = 'active'
              AND u.id <> v_recipient          -- 시드 관리자는 위에서 받았다
              AND u.id <> NEW.sender_id        -- 관리자가 보낸 것이면 본인 제외
        LOOP
            -- create_notification 이 차단 검사와 푸시를 맡는다.
            PERFORM public.create_notification(
                v_admin, 'inquiry', NEW.sender_id, NEW.conversation_id,
                left(NEW.content, 100));
        END LOOP;
    END IF;

    RETURN NEW;
END;
$$;

COMMENT ON FUNCTION public.on_message_insert() IS
  '쪽지 알림. 문의(받는 쪽 = 시드 관리자)는 role=admin 계정들에도 '
  '''inquiry'' 로 보낸다 — 시드 관리자에는 폰이 붙어 있지 않다.';
