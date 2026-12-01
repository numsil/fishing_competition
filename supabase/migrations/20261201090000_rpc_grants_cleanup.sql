-- REST 로 열려 있을 이유가 없는 함수들을 닫고, SECURITY DEFINER 의
-- search_path 를 고정한다.
--
-- Supabase 는 public 스키마의 함수에 anon·authenticated EXECUTE 를 기본으로
-- 준다. 그래서 세 종류가 /rest/v1/rpc/<name> 으로 열려 있었다.
--
-- 1) 트리거 함수 13개. 직접 호출하면 PostgreSQL 이 거부하므로 실질 위험은
--    없지만, API 표면에 있을 이유가 없다.
-- 2) 로그인을 전제로 한 리그 RPC 7개. auth.uid() 가 NULL 이면 실패하므로
--    anon 이 할 수 있는 건 없지만, 막아 두는 쪽이 맞다.
-- 3) auto_complete_expired_leagues(). 이것만은 실제 구멍이었다. 인증을
--    전혀 보지 않고, anon 키는 앱에 박혀 있다. 누구나 호출해서 종료 시각이
--    지난 리그를 즉시 종료시키고 랭킹 보너스를 적립시킬 수 있었다.
--    cron(jobid 3)이 postgres 롤로 돌므로 클라이언트 권한은 필요 없다.
--
-- RLS 정책이 쓰는 헬퍼(is_active_user, is_league_host, has_slope_access,
-- user_is_assigned_voter)는 건드리지 않는다. 정책은 호출하는 롤의 권한으로
-- 평가되므로, anon 의 EXECUTE 를 걷으면 anon 읽기가 전부 깨진다.
--
-- 되돌리기: GRANT EXECUTE ON FUNCTION <name> TO anon;  (필요한 것만)

-- ── 1) 트리거 함수 ──────────────────────────────────────
REVOKE ALL ON FUNCTION public.enforce_messages_update_columns()    FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.enforce_min_participants_to_start()  FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.enforce_posts_update_columns()       FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.enforce_users_update_columns()       FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.handle_new_user()                    FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.on_comment_insert()                  FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.on_follow_insert()                   FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.on_league_started()                  FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.on_message_insert()                  FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.on_participant_approved()            FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.prevent_owner_review_status_change() FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.protect_admin_user()                 FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.validate_rank_bonus_update()         FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.enforce_initial_review_status()      FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.tg_ad_feeds_updated_at()             FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.tg_slope_reports_updated_at()        FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.tg_slopes_updated_at()               FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.calc_post_score()                    FROM PUBLIC, anon, authenticated;

-- ── 2) 로그인 전제 RPC — anon 만 회수 ───────────────────
REVOKE ALL ON FUNCTION public.cancel_league(uuid)                  FROM PUBLIC, anon;
REVOKE ALL ON FUNCTION public.cancel_league_invite(uuid)           FROM PUBLIC, anon;
REVOKE ALL ON FUNCTION public.create_league_invite(uuid, uuid)     FROM PUBLIC, anon;
REVOKE ALL ON FUNCTION public.delete_league(uuid)                  FROM PUBLIC, anon;
REVOKE ALL ON FUNCTION public.respond_league_invite(uuid, boolean) FROM PUBLIC, anon;
REVOKE ALL ON FUNCTION public.record_ad_impression(uuid, text)     FROM PUBLIC, anon;
REVOKE ALL ON FUNCTION public.withdraw_user()                      FROM PUBLIC, anon;

GRANT EXECUTE ON FUNCTION public.cancel_league(uuid)                  TO authenticated;
GRANT EXECUTE ON FUNCTION public.cancel_league_invite(uuid)           TO authenticated;
GRANT EXECUTE ON FUNCTION public.create_league_invite(uuid, uuid)     TO authenticated;
GRANT EXECUTE ON FUNCTION public.delete_league(uuid)                  TO authenticated;
GRANT EXECUTE ON FUNCTION public.respond_league_invite(uuid, boolean) TO authenticated;
GRANT EXECUTE ON FUNCTION public.record_ad_impression(uuid, text)     TO authenticated;
GRANT EXECUTE ON FUNCTION public.withdraw_user()                      TO authenticated;

-- ── 3) cron 전용 ────────────────────────────────────────
REVOKE ALL ON FUNCTION public.auto_complete_expired_leagues() FROM PUBLIC, anon, authenticated;

-- ── 4) SECURITY DEFINER 의 search_path 고정 ─────────────
-- 넷 다 public 테이블과 auth.uid() 만 쓴다(후자는 이미 스키마가 붙어 있다).
ALTER FUNCTION public.enforce_posts_update_columns()       SET search_path = public;
ALTER FUNCTION public.prevent_owner_review_status_change() SET search_path = public;
ALTER FUNCTION public.validate_rank_bonus_update()         SET search_path = public;
ALTER FUNCTION public.user_is_assigned_voter(uuid, uuid)   SET search_path = public;

NOTIFY pgrst, 'reload schema';
