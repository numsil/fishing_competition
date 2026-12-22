-- 블라인드 리그 검증. blind_league_before.sql → 마이그레이션 → 이 파일 순서로
-- begin … rollback 안에서 돌린다(실행 줄은 blind_league_before.sql 맨 위).
-- 실패하면 'FAIL …' 예외로 멈추고, 모두 통과하면 'PASS blind_league' 를 찍는다.
--
-- 사람: a1 개설자 · a2 참가자 A · a3 참가자 B · a4 외부인 · a5 관리자
-- 리그: b1 블라인드·진행중 · b2 보통·진행중(before 파일) · b3 블라인드·완료 · b4 블라인드·취소
--       b5 블라인드·모집중

insert into public.leagues (id, host_id, title, location, start_time, end_time, status, rule, is_blind) values
  (pg_temp.id('b1'), pg_temp.id('a1'), 'T블라인드진행', 'x', now() - interval '3 hours', now() + interval '1 hour', 'in_progress', '최대어', true),
  (pg_temp.id('b3'), pg_temp.id('a1'), 'T블라인드완료', 'x', now() - interval '5 hours', now() - interval '2 hours', 'completed', '최대어', true),
  (pg_temp.id('b4'), pg_temp.id('a1'), 'T블라인드취소', 'x', now() - interval '5 hours', now() + interval '1 hour', 'canceled', '최대어', true),
  (pg_temp.id('b5'), pg_temp.id('a1'), 'T블라인드모집', 'x', now() + interval '1 hour', now() + interval '5 hours', 'recruiting', '최대어', true);
insert into public.league_participants (league_id, user_id, status)
select pg_temp.id(l), pg_temp.id(u), 'approved'
from unnest(array['b1', 'b3', 'b4', 'b5']) as l, unnest(array['a2', 'a3']) as u;

-- 조과: b1 에 c3 A 50cm · c4 B 30cm / b3 에 c5 A · c6 B / b4 에 c7 A · c8 B
insert into public.posts (id, user_id, league_id, image_url, length, review_status) values
  (pg_temp.id('c3'), pg_temp.id('a2'), pg_temp.id('b1'), 'https://example.invalid/blind-c3.jpg', 50, 'approved'),
  (pg_temp.id('c4'), pg_temp.id('a3'), pg_temp.id('b1'), 'https://example.invalid/blind-c4.jpg', 30, 'approved'),
  (pg_temp.id('c5'), pg_temp.id('a2'), pg_temp.id('b3'), 'https://example.invalid/blind-c5.jpg', 41, 'approved'),
  (pg_temp.id('c6'), pg_temp.id('a3'), pg_temp.id('b3'), 'https://example.invalid/blind-c6.jpg', 42, 'approved'),
  (pg_temp.id('c7'), pg_temp.id('a2'), pg_temp.id('b4'), 'https://example.invalid/blind-c7.jpg', 43, 'approved'),
  (pg_temp.id('c8'), pg_temp.id('a3'), pg_temp.id('b4'), 'https://example.invalid/blind-c8.jpg', 44, 'approved');

-- ── 1 조과 읽기 ─────────────────────────────────────────────

-- 1-1 참가자 B: 진행중 블라인드 리그에서 A 의 조과는 안 보이고 자기 것은 보인다.
--     끝난·취소된 블라인드 리그와 보통 리그는 지금처럼 보인다.
select pg_temp.as_user('a3');
select pg_temp.expect('1-1 B 는 b1 의 A 조과를 못 본다', count(*) = 0, to_jsonb(count(*)))
from public.posts where league_id = pg_temp.id('b1') and user_id = pg_temp.id('a2');
select pg_temp.expect('1-1 B 는 b1 의 자기 조과를 본다', count(*) = 1, to_jsonb(count(*)))
from public.posts where league_id = pg_temp.id('b1') and user_id = pg_temp.id('a3');
select pg_temp.expect('1-1 B 는 b2·b3·b4 의 A 조과를 본다', count(*) = 3, to_jsonb(count(*)))
from public.posts where league_id in (pg_temp.id('b2'), pg_temp.id('b3'), pg_temp.id('b4'))
  and user_id = pg_temp.id('a2');
select pg_temp.expect('1-1 id 로 집어도 못 본다', count(*) = 0, to_jsonb(count(*)))
from public.posts where id = pg_temp.id('c3');
reset role;

-- 1-2 개설자·관리자는 전부, 외부인과 로그인 안 한 사람은 없음
select pg_temp.as_user('a1');
select pg_temp.expect('1-2 개설자는 b1 조과 2건', count(*) = 2, to_jsonb(count(*)))
from public.posts where league_id = pg_temp.id('b1');
reset role;
select pg_temp.as_user('a5');
select pg_temp.expect('1-2 관리자는 b1 조과 2건', count(*) = 2, to_jsonb(count(*)))
from public.posts where league_id = pg_temp.id('b1');
reset role;
select pg_temp.as_user('a4');
select pg_temp.expect('1-2 외부인은 b1 조과 0건', count(*) = 0, to_jsonb(count(*)))
from public.posts where league_id = pg_temp.id('b1');
reset role;
select set_config('request.jwt.claims', '{"role":"anon"}', true);
set local role anon;
select pg_temp.expect('1-2 로그인 안 함: b1 0건', count(*) = 0, to_jsonb(count(*)))
from public.posts where league_id = pg_temp.id('b1');
select pg_temp.expect('1-2 로그인 안 함: b2 2건', count(*) = 2, to_jsonb(count(*)))
from public.posts where league_id = pg_temp.id('b2');
reset role;

-- 1-3 판단 함수
select pg_temp.as_user('a3');
select pg_temp.expect('1-3 B→b1 가려짐', public.league_hidden_from_me(pg_temp.id('b1')) is true);
select pg_temp.expect('1-3 B→b2 안 가려짐', public.league_hidden_from_me(pg_temp.id('b2')) is false);
select pg_temp.expect('1-3 B→b3 안 가려짐', public.league_hidden_from_me(pg_temp.id('b3')) is false);
select pg_temp.expect('1-3 B→b4 안 가려짐', public.league_hidden_from_me(pg_temp.id('b4')) is false);
select pg_temp.expect('1-3 B→b5 안 가려짐', public.league_hidden_from_me(pg_temp.id('b5')) is false);
reset role;
select pg_temp.as_user('a1');
select pg_temp.expect('1-3 개설자→b1 안 가려짐', public.league_hidden_from_me(pg_temp.id('b1')) is false);
reset role;
select pg_temp.as_user('a5');
select pg_temp.expect('1-3 관리자→b1 안 가려짐', public.league_hidden_from_me(pg_temp.id('b1')) is false);
reset role;
select set_config('request.jwt.claims', '', true);
select pg_temp.expect('1-3 서버 내부→b1 안 가려짐', public.league_hidden_from_me(pg_temp.id('b1')) is false);

-- 1-4 지키기: 시작한 리그의 블라인드는 못 바꾸고, 같은 값·모집중은 된다
select pg_temp.as_user('a1');
do $$
declare v_msg text;
begin
  begin
    update public.leagues set is_blind = false where id = '00000000-0000-4000-8000-0000000000b1';
    v_msg := 'updated';
  exception when others then
    v_msg := sqlerrm;
  end;
  if v_msg is distinct from '대회가 시작되면 블라인드를 바꿀 수 없어요.' then
    raise exception 'FAIL 1-4 시작한 리그의 블라인드 끄기가 그 문장으로 막히지 않음: %', v_msg;
  end if;
end $$;
update public.leagues set is_blind = true, title = 'T블라인드진행2' where id = pg_temp.id('b1');
update public.leagues set is_blind = false where id = pg_temp.id('b5');
reset role;
select pg_temp.expect('1-4 같은 값 + 제목 바꾸기는 된다', title = 'T블라인드진행2', to_jsonb(title))
from public.leagues where id = pg_temp.id('b1');
select pg_temp.expect('1-4 모집중에는 바뀐다', is_blind = false, to_jsonb(is_blind))
from public.leagues where id = pg_temp.id('b5');
update public.leagues set is_blind = true where id = pg_temp.id('b5');
-- 서버 내부(postgres)와 service_role 은 통과
update public.leagues set is_blind = false where id = pg_temp.id('b1');
update public.leagues set is_blind = true where id = pg_temp.id('b1');
select set_config('request.jwt.claims', '{"role":"service_role"}', true);
set local role service_role;
update public.leagues set is_blind = false where id = pg_temp.id('b1');
update public.leagues set is_blind = true where id = pg_temp.id('b1');
reset role;
select set_config('request.jwt.claims', '', true);
select pg_temp.expect('1-4 서버 내부·service_role 은 바꾼 뒤 되돌림', is_blind, to_jsonb(is_blind))
from public.leagues where id = pg_temp.id('b1');

\echo PASS blind_league
