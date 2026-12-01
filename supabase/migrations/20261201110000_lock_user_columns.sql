-- 로그인 없이 전체 회원의 이메일·생년월일·성별을 받아 갈 수 있던 것을 막는다.
--
-- users 의 SELECT 정책은 `USING (true)` 이고(공개 프로필이므로 의도된
-- 것이다) 테이블 권한이 **모든 컬럼**에 열려 있었다. anon 키는 앱에 박혀
-- 있으므로 누구나 이렇게 할 수 있었다:
--
--   GET /rest/v1/users?select=email,birth_date,gender
--   → 200, 전 회원의 이메일과 생년월일
--
-- 앱은 이미 민감 컬럼을 get_my_account_status RPC 로 우회해 읽고 있고
-- (그 주석에 'anon SELECT 금지 컬럼' 이라 적혀 있다), 막으려는 의도는
-- 있었으나 실제로 막혀 있지 않았다.
--
-- 컬럼 단위 REVOKE 로는 막을 수 없다. 테이블 단위 GRANT 가 있으면 컬럼
-- REVOKE 는 아무 일도 하지 않는다(20261201080000 에서 같은 함정을 겪었다).
-- 그래서 테이블 SELECT 를 걷고, 공개해도 되는 컬럼만 다시 준다.
--
-- 공개 컬럼을 고른 기준: 앱이 REST 로 실제 읽는 것 + RLS 정책이 참조하는
-- 것(role, is_verifier — 정책은 호출한 롤의 권한으로 평가되므로 권한이
-- 없으면 정책 자체가 깨진다).
--
-- 되돌리기: GRANT SELECT ON public.users TO anon, authenticated;

REVOKE SELECT ON public.users FROM anon, authenticated;

GRANT SELECT (
  id,                  -- 조인 키
  username,            -- 닉네임
  avatar_url,          -- 프로필 사진
  user_key,            -- @고유 유저명
  manner_temperature,  -- 매너온도 (프로필에 노출)
  is_lunker_club,      -- 뱃지
  is_verifier,         -- 인증단 여부. 정책도 참조한다
  role,                -- 관리자 여부. 정책도 참조한다
  status,              -- 활성/정지. 차단된 글을 가리는 데 쓴다
  is_deleted,          -- 탈퇴 여부
  created_at           -- 가입일
) ON public.users TO anon, authenticated;

-- 막히는 컬럼(본인 것은 get_my_account_status 로 읽는다):
--   email, birth_date, gender, deleted_at, updated_at, last_seen_at,
--   slope_access_until,
--   terms_agreed_at, privacy_agreed_at, marketing_agreed_at,
--   location_agreed_at, terms_version, privacy_version, marketing_version

NOTIFY pgrst, 'reload schema';
