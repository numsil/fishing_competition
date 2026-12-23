-- 관리자 하루 기록(daily_active_snapshots)을 한국 하루(0시~24시)로 찍는지 검증. 반드시 begin … rollback 안에서 돌린다.
--   PGPASSWORD='<사용자 입력>' psql "<prod>" -v ON_ERROR_STOP=1 \
--     -c 'begin' \
--     -f supabase/migrations/<타임스탬프>_daily_snapshot_kst.sql \
--     -f supabase/tests/daily_snapshot_kst_test.sql -c 'rollback'
-- 이미 운영에 적용됐으면 마이그레이션 -f 는 뺀다.
-- 실패하면 'FAIL …' 예외로 멈추고, 모두 통과하면 'PASS daily_snapshot_kst' 를 찍는다.

create function pg_temp.id(code text) returns uuid language sql immutable
  as $$ select ('00000000-0000-4000-8000-' || lpad(code, 12, '0'))::uuid $$;

create function pg_temp.expect(label text, ok boolean, got jsonb default null) returns void
  language plpgsql as $$
begin
  if ok is not true then raise exception 'FAIL %: %', label, got; end if;
end $$;

-- 한국 오늘 날짜, 오늘 0시, 내일 0시
create function pg_temp.today() returns date language sql stable
  as $$ select (now() at time zone 'Asia/Seoul')::date $$;
create function pg_temp.d0() returns timestamptz language sql stable
  as $$ select pg_temp.today()::timestamp at time zone 'Asia/Seoul' $$;
create function pg_temp.d1() returns timestamptz language sql stable
  as $$ select (pg_temp.today() + 1)::timestamp at time zone 'Asia/Seoul' $$;

-- 직접 센 한국 하루 글 수·가입 수 (record_daily_snapshot 과 같은 조건)
create function pg_temp.posts_kst() returns int language sql stable as $$
  select count(*)::int from public.posts
  where coalesce(is_deleted, false) = false
    and created_at >= pg_temp.d0() and created_at < pg_temp.d1() $$;
create function pg_temp.signups_kst() returns int language sql stable as $$
  select count(*)::int from public.users
  where is_deleted = false and role = 'user'
    and created_at >= pg_temp.d0() and created_at < pg_temp.d1() $$;

-- 사람 e1: 한국 오늘 0시 30분에 가입, 같은 시각에 일반 글 c1
-- (세계 표준시로는 어제 15:30 이라 옛 계산이면 오늘 숫자에서 빠진다)
insert into auth.users (instance_id, id, aud, role, email, raw_app_meta_data, raw_user_meta_data, created_at, updated_at)
select '00000000-0000-0000-0000-000000000000', pg_temp.id(c), 'authenticated', 'authenticated',
       'snaptest-' || c || '@nakstar.invalid', '{"provider":"email"}',
       jsonb_build_object('username', 'snaptest_' || c), now(), now()
from unnest(array['e1']) as c;
update public.users set created_at = pg_temp.d0() + interval '30 minutes' where id = pg_temp.id('e1');
insert into public.posts (id, user_id, image_url, created_at) values
  (pg_temp.id('c1'), pg_temp.id('e1'), 'https://example.invalid/c1.jpg', pg_temp.d0() + interval '30 minutes');

select public.record_daily_snapshot();

-- 1. 한국 오늘 날짜로 한 줄이 찍힌다
select pg_temp.expect('하루 기록 날짜 = 한국 오늘',
  exists (select 1 from public.daily_active_snapshots where snapshot_date = pg_temp.today()),
  (select jsonb_agg(snapshot_date order by snapshot_date desc)
     from (select snapshot_date from public.daily_active_snapshots
           order by snapshot_date desc limit 2) x));

-- 2. 오늘 글 수 = 한국 오늘 0시~내일 0시 사이 글
select pg_temp.expect('posts_today = 한국 하루 글 수',
  (select posts_today = pg_temp.posts_kst() from public.daily_active_snapshots
    where snapshot_date = pg_temp.today()),
  jsonb_build_object('got', (select posts_today from public.daily_active_snapshots
                              where snapshot_date = pg_temp.today()),
                     'want', pg_temp.posts_kst()));

-- 3. 오늘 가입 수 = 한국 오늘 0시~내일 0시 사이 가입
select pg_temp.expect('new_signups = 한국 하루 가입 수',
  (select new_signups = pg_temp.signups_kst() from public.daily_active_snapshots
    where snapshot_date = pg_temp.today()),
  jsonb_build_object('got', (select new_signups from public.daily_active_snapshots
                              where snapshot_date = pg_temp.today()),
                     'want', pg_temp.signups_kst()));

-- 4. 크론: 한국 밤 11시 55분(세계 표준시 14:55), 실행 사용자·명령·켜짐은 그대로
select pg_temp.expect('크론 일정 = 55 14 * * * (실행 사용자·명령 그대로)',
  (select schedule = '55 14 * * *' and username = 'postgres' and active
          and command like '%public.record_daily_snapshot()%'
     from cron.job where jobname = 'record_daily_snapshot_job'),
  (select to_jsonb(j) from cron.job j where j.jobname = 'record_daily_snapshot_job'));

\echo PASS daily_snapshot_kst
