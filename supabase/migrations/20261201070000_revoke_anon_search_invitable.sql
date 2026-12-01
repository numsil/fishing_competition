-- 로그아웃 상태에서 가입자 목록을 훑을 수 있던 구멍을 막는다.
--
-- search_invitable_users 는 SECURITY DEFINER 로 users 를 읽는다. 그런데
-- 생성 당시 EXECUTE 를 회수하지 않아 Supabase 기본값대로 anon(= 로그인
-- 안 한 클라이언트)에게도 열려 있었다. anon 키는 앱에 박혀 있으므로
-- 누구나 두 글자씩 넣어 가며 닉네임·고유 유저명을 수집할 수 있었다.
--
-- 같은 일을 하는 search_users(20261201060000)는 처음부터 authenticated
-- 전용으로 만들었다. 이쪽도 같게 맞춘다. 앱은 로그인 후에만 초대 화면에
-- 들어가므로 동작에 영향이 없다.
--
-- 되돌리기: GRANT EXECUTE ON FUNCTION public.search_invitable_users(text, integer) TO anon;

REVOKE ALL ON FUNCTION public.search_invitable_users(text, integer) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.search_invitable_users(text, integer) TO authenticated;
