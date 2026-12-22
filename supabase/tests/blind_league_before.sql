-- 블라인드 리그 시험의 바탕. 마이그레이션보다 **먼저** 돈다(그래야 바꾸기 전 값을 떠 둔다).
-- 반드시 begin … rollback 안에서 셋을 이 순서로 돌린다:
--   PGPASSWORD='<사용자 입력>' psql "<prod>" -v ON_ERROR_STOP=1 -c 'begin' \
--     -f supabase/tests/blind_league_before.sql \
--     -f supabase/migrations/20261222102812_blind_league.sql \
--     -f supabase/tests/blind_league_test.sql -c 'rollback'
--
-- 사람: a1 개설자 · a2 참가자 A · a3 참가자 B · a4 외부인 · a5 관리자
-- 리그: b2 블라인드 아님·진행중. 블라인드 리그(b1·b3·b4·b5)는 is_blind 칸이 생긴 뒤
--       blind_league_test.sql 이 만든다.

create function pg_temp.id(code text) returns uuid language sql immutable
  as $$ select ('00000000-0000-4000-8000-' || lpad(code, 12, '0'))::uuid $$;

create function pg_temp.expect(label text, ok boolean, got jsonb default null) returns void
  language plpgsql as $$
begin
  if ok is not true then raise exception 'FAIL %: %', label, got; end if;
end $$;

-- 이 트랜잭션의 남은 문장을 code 계정(앱 사용자)으로 돌린다. 끝나면 `reset role;`.
create function pg_temp.as_user(code text) returns void language plpgsql as $$
begin
  perform set_config('request.jwt.claims',
    json_build_object('sub', pg_temp.id(code), 'role', 'authenticated')::text, true);
  perform set_config('role', 'authenticated', true);
end $$;

insert into auth.users (instance_id, id, aud, role, email, raw_app_meta_data, raw_user_meta_data, created_at, updated_at)
select '00000000-0000-0000-0000-000000000000', pg_temp.id(c), 'authenticated', 'authenticated',
       'blindtest-' || c || '@nakstar.invalid', '{"provider":"email"}',
       jsonb_build_object('username', 'blindtest_' || c), now(), now()
from unnest(array['a1', 'a2', 'a3', 'a4', 'a5']) as c;
update public.users set role = 'admin' where id = pg_temp.id('a5');

insert into public.leagues (id, host_id, title, location, start_time, end_time, status, rule) values
  (pg_temp.id('b2'), pg_temp.id('a1'), 'T보통진행', 'x', now() - interval '3 hours', now() + interval '1 hour', 'in_progress', '최대어');
insert into public.league_participants (league_id, user_id, status)
select pg_temp.id('b2'), pg_temp.id(u), 'approved' from unnest(array['a2', 'a3']) as u;

-- 조과: c1 A 45cm · c2 B 40cm (b2, 승인)
insert into public.posts (id, user_id, league_id, image_url, length, review_status) values
  (pg_temp.id('c1'), pg_temp.id('a2'), pg_temp.id('b2'), 'https://example.invalid/blind-c1.jpg', 45, 'approved'),
  (pg_temp.id('c2'), pg_temp.id('a3'), pg_temp.id('b2'), 'https://example.invalid/blind-c2.jpg', 40, 'approved');

\echo READY blind_league_before
