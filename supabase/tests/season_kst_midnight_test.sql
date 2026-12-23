-- 시즌 경계(한국 시각 1월 1일 0시)와 리그 보너스 시즌 검증. 반드시 begin … rollback 안에서 돌린다.
--   PGPASSWORD='<사용자 입력>' psql "<prod>" -v ON_ERROR_STOP=1 \
--     -c 'begin' \
--     -f supabase/migrations/<타임스탬프>_season_kst_midnight.sql \
--     -f supabase/tests/season_kst_midnight_test.sql -c 'rollback'
-- 이미 운영에 적용됐으면 마이그레이션 -f 는 뺀다.
-- 실패하면 'FAIL …' 예외로 멈추고, 모두 통과하면 'PASS season_kst_midnight' 를 찍는다.
--
-- 시각은 '다음 1월 1일 0시(한국)' = ny 를 기준으로 잡아 언제 돌려도 같은 뜻이 된다.
-- 지금 시즌 = 올해(Y), 다음 시즌 = Y+1. 옛 계산(세계 표준시)은 ny + 9시간에 시즌이 바뀐다.

create function pg_temp.id(code text) returns uuid language sql immutable
  as $$ select ('00000000-0000-4000-8000-' || lpad(code, 12, '0'))::uuid $$;

create function pg_temp.expect(label text, ok boolean, got jsonb default null) returns void
  language plpgsql as $$
begin
  if ok is not true then raise exception 'FAIL %: %', label, got; end if;
end $$;

create function pg_temp.y() returns int language sql stable
  as $$ select extract(year from now() at time zone 'Asia/Seoul')::int $$;

create function pg_temp.ny() returns timestamptz language sql stable
  as $$ select make_timestamptz(pg_temp.y() + 1, 1, 1, 0, 0, 0, 'Asia/Seoul') $$;

-- 넣은 조과의 점수(trg_calc_post_score 가 매긴 값)
create function pg_temp.s(code text) returns int language sql stable
  as $$ select score::int from public.posts where id = pg_temp.id(code) $$;

-- e2 의 순위 점수 (없으면 0)
create function pg_temp.lr(yr int) returns int language sql stable as $$
  select coalesce((select score from public.get_league_score_ranking(100000, yr)
                   where user_id = pg_temp.id('e2')), 0) $$;
create function pg_temp.pr(yr int) returns int language sql stable as $$
  select coalesce((select score from public.get_personal_score_ranking(100000, yr)
                   where user_id = pg_temp.id('e2')), 0) $$;

-- 사람: e1 개설자, e2 측정 대상, e3 e2 의 팔로워
insert into auth.users (instance_id, id, aud, role, email, raw_app_meta_data, raw_user_meta_data, created_at, updated_at)
select '00000000-0000-0000-0000-000000000000', pg_temp.id(c), 'authenticated', 'authenticated',
       'seasontest-' || c || '@nakstar.invalid', '{"provider":"email"}',
       jsonb_build_object('username', 'seasontest_' || c), now(), now()
from unnest(array['e1', 'e2', 'e3']) as c;

-- 리그 f1: 12/31 19:00~23:30 종료, 마감 처리는 1/1 09:30 (옛 계산이면 다음 시즌으로 넘어감)
-- 리그 f2: 1/1 01:00~07:00 종료, 마감 처리는 1/1 08:00 (옛 계산이면 올해 시즌에 남음)
insert into public.leagues (id, host_id, title, location, start_time, end_time, status, rule) values
  (pg_temp.id('f1'), pg_temp.id('e1'), 'T해넘이', 'x',
   pg_temp.ny() - interval '5 hours', pg_temp.ny() - interval '30 minutes', 'completed', '최대어'),
  (pg_temp.id('f2'), pg_temp.id('e1'), 'T새해', 'x',
   pg_temp.ny() + interval '1 hour', pg_temp.ny() + interval '7 hours', 'completed', '최대어');

insert into public.league_participants (league_id, user_id, status, rank_bonus, rank_bonus_earned_at) values
  (pg_temp.id('f1'), pg_temp.id('e1'), 'approved', 0, null),
  (pg_temp.id('f1'), pg_temp.id('e2'), 'approved', 3, pg_temp.ny() + interval '9 hours 30 minutes'),
  (pg_temp.id('f1'), pg_temp.id('e3'), 'approved', 0, null),
  (pg_temp.id('f2'), pg_temp.id('e1'), 'approved', 0, null),
  (pg_temp.id('f2'), pg_temp.id('e2'), 'approved', 5, pg_temp.ny() + interval '8 hours'),
  (pg_temp.id('f2'), pg_temp.id('e3'), 'approved', 0, null);

-- 조과 (e2): d1 개인 기록 35cm 12/31 23:30, d2 개인 기록 45cm 1/1 00:30,
--            d3 f1 조과 50cm 12/31 23:00, d4 f2 조과 55cm 1/1 01:30
-- 조과 (e1): d5 개인 기록 50cm 12/31 23:50, d6 개인 기록 45cm 1/1 00:10
-- e2 는 리그 점수가 개인 기록보다 크고, e1 은 개인 기록만 있다 → 팔로잉 점수의 두 갈래를 다 본다
insert into public.posts (id, user_id, image_url, league_id, is_personal_record, length, created_at) values
  (pg_temp.id('d1'), pg_temp.id('e2'), 'https://example.invalid/d1.jpg', null, true, 35,
   pg_temp.ny() - interval '30 minutes'),
  (pg_temp.id('d2'), pg_temp.id('e2'), 'https://example.invalid/d2.jpg', null, true, 45,
   pg_temp.ny() + interval '30 minutes'),
  (pg_temp.id('d3'), pg_temp.id('e2'), 'https://example.invalid/d3.jpg', pg_temp.id('f1'), false, 50,
   pg_temp.ny() - interval '60 minutes'),
  (pg_temp.id('d4'), pg_temp.id('e2'), 'https://example.invalid/d4.jpg', pg_temp.id('f2'), false, 55,
   pg_temp.ny() + interval '90 minutes'),
  (pg_temp.id('d5'), pg_temp.id('e1'), 'https://example.invalid/d5.jpg', null, true, 50,
   pg_temp.ny() - interval '10 minutes'),
  (pg_temp.id('d6'), pg_temp.id('e1'), 'https://example.invalid/d6.jpg', null, true, 45,
   pg_temp.ny() + interval '10 minutes');
-- 개인 기록은 넣으면 심사 대기라 승인으로 바꾼다
update public.posts set review_status = 'approved'
where id in (pg_temp.id('d1'), pg_temp.id('d2'), pg_temp.id('d5'), pg_temp.id('d6'));

insert into public.follows (follower_id, followee_id) values
  (pg_temp.id('e3'), pg_temp.id('e2')),
  (pg_temp.id('e3'), pg_temp.id('e1'));

select pg_temp.expect('준비: 여섯 조과 모두 승인·점수 있음',
  (select count(*) = 6 and bool_and(review_status = 'approved') and bool_and(score > 0)
     from public.posts
    where id in (pg_temp.id('d1'), pg_temp.id('d2'), pg_temp.id('d3'),
                 pg_temp.id('d4'), pg_temp.id('d5'), pg_temp.id('d6'))));

-- 1. 순위 화면 (연도 지정)
select pg_temp.expect('개인 순위 올해 = 12/31 23:30 조과만 (1/1 00:30 조과는 다음 시즌)',
  pg_temp.pr(pg_temp.y()) = pg_temp.s('d1'),
  jsonb_build_object('got', pg_temp.pr(pg_temp.y()), 'want', pg_temp.s('d1')));
select pg_temp.expect('개인 순위 다음 해 = 1/1 00:30 조과',
  pg_temp.pr(pg_temp.y() + 1) = pg_temp.s('d2'),
  jsonb_build_object('got', pg_temp.pr(pg_temp.y() + 1), 'want', pg_temp.s('d2')));
select pg_temp.expect('리그 순위 올해 = 12/31 조과 + 12/31 에 끝난 리그 보너스 3 (마감이 1/1 09:30 이어도)',
  pg_temp.lr(pg_temp.y()) = pg_temp.s('d3') + 3,
  jsonb_build_object('got', pg_temp.lr(pg_temp.y()), 'want', pg_temp.s('d3') + 3));
select pg_temp.expect('리그 순위 다음 해 = 1/1 조과 + 1/1 에 끝난 리그 보너스 5',
  pg_temp.lr(pg_temp.y() + 1) = pg_temp.s('d4') + 5,
  jsonb_build_object('got', pg_temp.lr(pg_temp.y() + 1), 'want', pg_temp.s('d4') + 5));

-- 2. 프로필 (지금 시즌 = 올해)
select pg_temp.expect('프로필 리그 점수 = 올해 것만',
  (p->>'league_score')::int = pg_temp.s('d3') + 3, p)
from (select public.get_user_profile_summary(pg_temp.id('e2')) as p) x;
select pg_temp.expect('프로필 개인 기록 점수 = 올해 것만',
  (p->>'angler_score')::int = pg_temp.s('d1'), p)
from (select public.get_user_profile_summary(pg_temp.id('e2')) as p) x;

-- 3. 내 시즌 현황 (지금 시즌 = 올해)
select pg_temp.expect('내 시즌 현황 = 12/31 리그 조과 한 마리(50cm), 최고 1위',
  st.total_fish_count = 1 and st.max_fish_length = 50 and st.best_rank = 1, to_jsonb(st))
from public.get_user_season_stats(pg_temp.id('e2')) st;

-- 4. 팔로잉 목록 점수 (지금 시즌 = 올해)
select pg_temp.expect('팔로잉 목록에 e2·e1 이 있다',
  (select count(*) = 2 from public.get_following_with_max_score(pg_temp.id('e3'), 100) f
    where f.user_id in (pg_temp.id('e2'), pg_temp.id('e1'))));
select pg_temp.expect('팔로잉 점수 e2 = 올해 리그 점수(조과 + 12/31 에 끝난 리그 보너스)',
  f.max_score = pg_temp.s('d3') + 3, to_jsonb(f))
from public.get_following_with_max_score(pg_temp.id('e3'), 100) f
where f.user_id = pg_temp.id('e2');
select pg_temp.expect('팔로잉 점수 e1 = 올해 개인 기록 점수 (1/1 00:10 기록은 빠짐)',
  f.max_score = pg_temp.s('d5'), to_jsonb(f))
from public.get_following_with_max_score(pg_temp.id('e3'), 100) f
where f.user_id = pg_temp.id('e1');

-- 5. 로그인 안 한 사람도 순위 화면을 볼 수 있다 (새 도우미 실행 권한)
set role anon;
do $$
begin
  perform count(*) from public.get_league_score_ranking(10, 2026);
  perform count(*) from public.get_personal_score_ranking(10, 2026);
exception when others then
  raise exception 'FAIL 로그인 안 한 사람의 순위 조회: %', sqlerrm;
end $$;
reset role;

-- 6. 시즌 경계 도우미 (고정 날짜)
select pg_temp.expect('12/31 23:59:59 (한국) → 2026 시즌',
  r.season_start = '2025-12-31 15:00+00' and r.season_end = '2026-12-31 15:00+00', to_jsonb(r))
from public.season_range(null, '2026-12-31 14:59:59+00') r;
select pg_temp.expect('1/1 00:00 (한국) → 2027 시즌',
  r.season_start = '2026-12-31 15:00+00' and r.season_end = '2027-12-31 15:00+00', to_jsonb(r))
from public.season_range(null, '2026-12-31 15:00:00+00') r;
select pg_temp.expect('연도 지정 2027 → 한국 1/1 0시부터 다음 1/1 0시 전까지',
  r.season_start = '2026-12-31 15:00+00' and r.season_end = '2027-12-31 15:00+00', to_jsonb(r))
from public.season_range(2027) r;

\echo PASS season_kst_midnight
