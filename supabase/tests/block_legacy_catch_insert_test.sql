-- 구버전 조과 등록 차단 검증. 반드시 begin … rollback 안에서 돌린다.
--   PGPASSWORD='<사용자 입력>' psql "<prod>" -v ON_ERROR_STOP=1 \
--     -c 'begin' \
--     -f supabase/migrations/20261213202528_block_legacy_catch_insert.sql \
--     -f supabase/tests/block_legacy_catch_insert_test.sql -c 'rollback'
-- submit_catch(20261213184541_offline_catch_capture.sql)가 아직 prod 에 없으면
-- 그 파일을 첫 -f 로 먼저 넣는다.
-- 실패하면 'FAIL …' 예외로 멈추고, 모두 통과하면 'PASS block_legacy_catch_insert' 를 찍는다.

create function pg_temp.id(code text) returns uuid language sql immutable
  as $$ select ('00000000-0000-4000-8000-' || lpad(code, 12, '0'))::uuid $$;

create function pg_temp.expect(label text, ok boolean, got jsonb default null) returns void
  language plpgsql as $$
begin
  if ok is not true then raise exception 'FAIL %: %', label, got; end if;
end $$;

-- u 계정으로 submit_catch 호출 (offline_catch_capture_test.sql 과 같다).
create function pg_temp.submit(u text, cap text, lg text, len numeric, wt numeric,
                               mono bigint, wall bigint, hash text default null)
  returns jsonb language plpgsql as $$
begin
  perform set_config('request.jwt.claims',
    json_build_object('sub', pg_temp.id(u), 'role', 'authenticated')::text, true);
  return public.submit_catch(
    p_capture_id => pg_temp.id(cap),
    p_league_id => case when lg is null then null else pg_temp.id(lg) end,
    p_image_url => 'https://example.invalid/' || cap || '.jpg',
    p_image_hash => coalesce(hash, md5(cap) || md5(cap)),
    p_aspect_ratio => 1.0, p_length => len, p_weight => wt,
    p_caption => null, p_location => null, p_lat => null, p_lng => null,
    p_mono_elapsed_ms => mono, p_wall_elapsed_ms => wall,
    p_device_captured_at => now() - interval '7 minutes');
end $$;

-- 사람: a1 호스트(b1 의 host_id), a2 참가자 / 리그: b1 진행 중
insert into auth.users (instance_id, id, aud, role, email, raw_app_meta_data, raw_user_meta_data, created_at, updated_at)
select '00000000-0000-0000-0000-000000000000', pg_temp.id(c), 'authenticated', 'authenticated',
       'catchtest-' || c || '@nakstar.invalid', '{"provider":"email"}',
       jsonb_build_object('username', 'catchtest_' || c), now(), now()
from unnest(array['a1', 'a2']) as c;
insert into public.leagues (id, host_id, title, location, start_time, end_time, status, rule) values
  (pg_temp.id('b1'), pg_temp.id('a1'), 'T진행', 'x', now() - interval '3 hours', now() + interval '1 hour', 'in_progress', '최대어');
insert into public.league_participants (league_id, user_id, status)
values (pg_temp.id('b1'), pg_temp.id('a2'), 'approved');

-- 1·2·3 구버전처럼 authenticated 로 직접 INSERT: 리그 조과·개인 기록은 그 문장으로 막히고,
--       일반 피드 글은 그대로 들어간다.
select set_config('request.jwt.claims', '{"sub":"00000000-0000-4000-8000-0000000000a2","role":"authenticated"}', true);
set local role authenticated;
do $$
declare v_msg text; v_sql text;
begin
  foreach v_sql in array array[
    'insert into public.posts (user_id, league_id, image_url, length) values (''00000000-0000-4000-8000-0000000000a2'', ''00000000-0000-4000-8000-0000000000b1'', ''https://example.invalid/legacy-league.jpg'', 40)',
    'insert into public.posts (user_id, image_url, is_personal_record, length) values (''00000000-0000-4000-8000-0000000000a2'', ''https://example.invalid/legacy-personal.jpg'', true, 40)'
  ] loop
    begin
      execute v_sql;
      v_msg := 'inserted';
    exception when others then
      v_msg := sqlerrm;
    end;
    if v_msg is distinct from '새 버전으로 업데이트해야 조과를 올릴 수 있어요.' then
      raise exception 'FAIL 구버전 직접 INSERT 가 그 문장으로 막히지 않음(%): %', v_msg, v_sql;
    end if;
  end loop;

  insert into public.posts (user_id, image_url, caption)
  values ('00000000-0000-4000-8000-0000000000a2', 'https://example.invalid/legacy-feed.jpg', '피드');
end $$;
reset role;
select pg_temp.expect('일반 피드 글은 들어간다', count(*) = 1, to_jsonb(count(*)))
from public.posts where image_url = 'https://example.invalid/legacy-feed.jpg';
select pg_temp.expect('막힌 글은 남지 않는다', count(*) = 0, to_jsonb(count(*)))
from public.posts where image_url in ('https://example.invalid/legacy-league.jpg',
                                      'https://example.invalid/legacy-personal.jpg');

-- 4 막힌 오류는 정지 계정 코드(42501)가 아니다 — 구버전이 로그아웃시키지 않게.
set local role authenticated;
do $$
begin
  insert into public.posts (user_id, league_id, image_url, length)
  values ('00000000-0000-4000-8000-0000000000a2', '00000000-0000-4000-8000-0000000000b1',
          'https://example.invalid/legacy-league2.jpg', 41);
  raise exception 'FAIL 리그 조과 직접 INSERT 가 막히지 않음';
exception when others then
  if sqlstate = '42501' then
    raise exception 'FAIL 차단 오류가 42501 이다(정지 계정으로 오인)';
  end if;
  if sqlerrm like 'FAIL%' then raise; end if;
end $$;
reset role;

-- 5·6 새 버전 경로(submit_catch)는 그대로 created
select pg_temp.expect('submit_catch 리그 조과 → created', r->>'result' = 'created', r)
from (select pg_temp.submit('a2', 'c1', 'b1', 45.5, null, 0, 400) as r) s;  -- 시작한 뒤(지금) 찍음
select pg_temp.expect('submit_catch 개인 기록 → created', r->>'result' = 'created', r)
from (select pg_temp.submit('a2', 'c2', null, 30, null, 600000, 600400) as r) s;

\echo PASS block_legacy_catch_insert
