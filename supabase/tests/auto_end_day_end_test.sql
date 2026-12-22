-- 자동 종료 '끝나는 날 23:59, 최소 1시간 뒤'(서버 2) 검증. 반드시 begin … rollback 안에서:
--   서버 1(20261222102812_blind_league.sql) → 서버 2(20261222104308_auto_end_day_end.sql) → 이 파일.
-- 서버 1 이 운영에 이미 있으면 첫 파일은 빼도 된다. 한 문자열로 묶어 보내는 방법은
-- blind_league_before.sql 맨 위 설명과 같다('PASS auto_end_day_end').

create function pg_temp.id(code text) returns uuid language sql immutable
  as $$ select ('00000000-0000-4000-8000-' || lpad(code, 12, '0'))::uuid $$;

create function pg_temp.expect(label text, ok boolean, got jsonb default null) returns void
  language plpgsql as $$
begin
  if ok is not true then raise exception 'FAIL %: %', label, got; end if;
end $$;

-- 끝 시각(한국) → 자동 종료 시각(한국)
select pg_temp.expect('14:00 → 같은 날 23:59',
  public.league_auto_end_at('2026-12-22 14:00+09') = '2026-12-22 23:59+09'::timestamptz,
  to_jsonb(public.league_auto_end_at('2026-12-22 14:00+09')));
select pg_temp.expect('22:58 → 같은 날 23:59',
  public.league_auto_end_at('2026-12-22 22:58+09') = '2026-12-22 23:59+09'::timestamptz,
  to_jsonb(public.league_auto_end_at('2026-12-22 22:58+09')));
select pg_temp.expect('23:00 → 다음 날 00:00(최소 1시간)',
  public.league_auto_end_at('2026-12-22 23:00+09') = '2026-12-23 00:00+09'::timestamptz,
  to_jsonb(public.league_auto_end_at('2026-12-22 23:00+09')));
select pg_temp.expect('23:30 → 다음 날 00:30',
  public.league_auto_end_at('2026-12-22 23:30+09') = '2026-12-23 00:30+09'::timestamptz,
  to_jsonb(public.league_auto_end_at('2026-12-22 23:30+09')));
select pg_temp.expect('00:00 → 같은 날 23:59',
  public.league_auto_end_at('2026-12-22 00:00+09') = '2026-12-22 23:59+09'::timestamptz,
  to_jsonb(public.league_auto_end_at('2026-12-22 00:00+09')));
select pg_temp.expect('01:00(자정 넘어 끝나는 리그) → 그날 23:59',
  public.league_auto_end_at('2026-12-22 01:00+09') = '2026-12-22 23:59+09'::timestamptz,
  to_jsonb(public.league_auto_end_at('2026-12-22 01:00+09')));

-- 자동 종료 예약 작업과 계산된 칸
insert into auth.users (instance_id, id, aud, role, email, raw_app_meta_data, raw_user_meta_data, created_at, updated_at)
values ('00000000-0000-0000-0000-000000000000', pg_temp.id('a1'), 'authenticated', 'authenticated',
        'autoendtest-a1@nakstar.invalid', '{"provider":"email"}', '{"username":"autoendtest_a1"}', now(), now());
-- e1: 이틀 전 14:00(한국) 끝 / e2: 30분 전 끝 / e3: 2시간 전 끝
insert into public.leagues (id, host_id, title, location, start_time, end_time, status, rule) values
  (pg_temp.id('e1'), pg_temp.id('a1'), 'T이틀전', 'x',
   ((now() at time zone 'Asia/Seoul')::date - 2 + time '10:00') at time zone 'Asia/Seoul',
   ((now() at time zone 'Asia/Seoul')::date - 2 + time '14:00') at time zone 'Asia/Seoul', 'in_progress', '최대어'),
  (pg_temp.id('e2'), pg_temp.id('a1'), 'T30분전', 'x', now() - interval '3 hours', now() - interval '30 minutes', 'in_progress', '최대어'),
  (pg_temp.id('e3'), pg_temp.id('a1'), 'T2시간전', 'x', now() - interval '5 hours', now() - interval '2 hours', 'in_progress', '최대어');

select pg_temp.expect('계산된 칸 = 이틀 전 23:59',
  public.auto_end_at(l) = (((now() at time zone 'Asia/Seoul')::date - 2 + time '23:59') at time zone 'Asia/Seoul'),
  to_jsonb(public.auto_end_at(l)))
from public.leagues l where l.id = pg_temp.id('e1');

select public.auto_complete_expired_leagues();
select pg_temp.expect('이틀 전 끝 → 자동 종료', status = 'completed', to_jsonb(status))
from public.leagues where id = pg_temp.id('e1');
select pg_temp.expect('30분 전 끝 → 아직 진행중', status = 'in_progress', to_jsonb(status))
from public.leagues where id = pg_temp.id('e2');
-- 2시간 전에 끝난 리그는 그 날 23:59 가 지났을 때만 끝난다(새벽 0~2시에 돌리면 어제 끝난 리그).
select pg_temp.expect('2시간 전 끝 → 끝난 날 23:59 전이면 진행중, 지났으면 종료',
  status = case
    when now() >= ((((now() - interval '2 hours') at time zone 'Asia/Seoul')::date + time '23:59')
                   at time zone 'Asia/Seoul')
    then 'completed' else 'in_progress' end,
  to_jsonb(status))
from public.leagues where id = pg_temp.id('e3');

\echo PASS auto_end_day_end
