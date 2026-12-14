-- 오프라인 조과(submit_catch·촬영 칼럼 트리거) 검증. 반드시 begin … rollback 안에서 돌린다.
--   PGPASSWORD='<사용자 입력>' psql "<prod>" -v ON_ERROR_STOP=1 \
--     -c 'begin' -f supabase/tests/offline_catch_capture_test.sql -c 'rollback'
-- 실패하면 'FAIL …' 예외로 멈추고, 모두 통과하면 'PASS offline_catch_capture' 를 찍는다.

create function pg_temp.id(code text) returns uuid language sql immutable
  as $$ select ('00000000-0000-4000-8000-' || lpad(code, 12, '0'))::uuid $$;

create function pg_temp.expect(label text, ok boolean, got jsonb default null) returns void
  language plpgsql as $$
begin
  if ok is not true then raise exception 'FAIL %: %', label, got; end if;
end $$;

-- u 계정으로 submit_catch 호출. 사진 지문은 촬영 코드로 만든다(같은 코드 = 같은 사진).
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

-- 사람: a1 호스트, a2 참가자, a3 인증 담당, a4 비참가자
insert into auth.users (instance_id, id, aud, role, email, raw_app_meta_data, raw_user_meta_data, created_at, updated_at)
select '00000000-0000-0000-0000-000000000000', pg_temp.id(c), 'authenticated', 'authenticated',
       'catchtest-' || c || '@nakstar.invalid', '{"provider":"email"}',
       jsonb_build_object('username', 'catchtest_' || c), now(), now()
from unnest(array['a1', 'a2', 'a3', 'a4']) as c;
update public.users set is_verifier = true where id = pg_temp.id('a3');

-- 리그: b1 진행 중 / b2 종료 30분 지남·아직 진행 중 / b3 완료 / b4 모집 중(시간 안) / b5 무게 규칙
insert into public.leagues (id, host_id, title, location, start_time, end_time, status, rule) values
  (pg_temp.id('b1'), pg_temp.id('a1'), 'T진행', 'x', now() - interval '3 hours', now() + interval '1 hour', 'in_progress', '최대어'),
  (pg_temp.id('b2'), pg_temp.id('a1'), 'T유예', 'x', now() - interval '5 hours', now() - interval '30 minutes', 'in_progress', '최대어'),
  (pg_temp.id('b3'), pg_temp.id('a1'), 'T완료', 'x', now() - interval '5 hours', now() - interval '2 hours', 'completed', '최대어'),
  (pg_temp.id('b4'), pg_temp.id('a1'), 'T모집', 'x', now() - interval '1 hour', now() + interval '2 hours', 'recruiting', '최대어'),
  (pg_temp.id('b5'), pg_temp.id('a1'), 'T무게', 'x', now() - interval '3 hours', now() + interval '1 hour', 'in_progress', '무게');
insert into public.league_participants (league_id, user_id, status)
select pg_temp.id(l), pg_temp.id('a2'), 'approved' from unnest(array['b1', 'b2', 'b3', 'b4', 'b5']) as l;

-- 1 확인됨 + 리그 시간 안 → 등록·승인·인증. 촬영 시각 = 서버 시각 − 스톱워치 차이
select pg_temp.expect('확인됨+시간 안 → approved',
  r->>'result' = 'created' and r->>'review_status' = 'approved' and (r->>'capture_verified')::boolean, r)
from (select pg_temp.submit('a2', 'c1', 'b1', 45.5, null, 600000, 600400) as r) s;
select pg_temp.expect('촬영 시각 = now − 10분', captured_at = now() - interval '10 minutes', to_jsonb(captured_at))
from public.posts where capture_id = pg_temp.id('c1');

-- 2 같은 촬영 ID 재전송 → exists, 글은 한 건
select pg_temp.expect('재전송 → exists', r->>'result' = 'exists', r)
from (select pg_temp.submit('a2', 'c1', 'b1', 45.5, null, 900000, 900000) as r) s;
select pg_temp.expect('글은 한 건', count(*) = 1, to_jsonb(count(*)))
from public.posts where capture_id = pg_temp.id('c1');

-- 3·4 종료 시각은 지났지만 아직 종료 처리 전인 리그
select pg_temp.expect('종료 전 촬영(40분 전) → approved', r->>'review_status' = 'approved', r)
from (select pg_temp.submit('a2', 'c2', 'b2', 40, null, 2400000, 2400000) as r) s;
select pg_temp.expect('종료 후 촬영(10분 전) → outside_window', r->>'reason' = 'outside_window', r)
from (select pg_temp.submit('a2', 'c3', 'b2', 40, null, 600000, 600000) as r) s;

-- 5·6·7 확인 안 됨 → 보류, 인증 없음, 촬영 시각은 폰 기록
select pg_temp.expect('두 차이가 2분 넘게 다름 → held',
  r->>'review_status' = 'held' and not (r->>'capture_verified')::boolean, r)
from (select pg_temp.submit('a2', 'c4', 'b1', 41, null, 600000, 4200000) as r) s;
select pg_temp.expect('확인 안 됨 → 폰 기록 시각', captured_at = now() - interval '7 minutes', to_jsonb(captured_at))
from public.posts where capture_id = pg_temp.id('c4');
select pg_temp.expect('스톱워치 없음 → held', r->>'review_status' = 'held', r)
from (select pg_temp.submit('a2', 'c5', 'b1', 42, null, null, 600000) as r) s;
select pg_temp.expect('스톱워치 음수(재부팅) → held', r->>'review_status' = 'held', r)
from (select pg_temp.submit('a2', 'c6', 'b1', 43, null, -5000, -5000) as r) s;

-- 8~11 거절
select pg_temp.expect('완료된 리그 → league_closed', r->>'reason' = 'league_closed', r)
from (select pg_temp.submit('a2', 'c7', 'b3', 40, null, 600000, 600000) as r) s;
select pg_temp.expect('모집 중 → not_started', r->>'reason' = 'not_started', r)
from (select pg_temp.submit('a2', 'c8', 'b4', 40, null, 600000, 600000) as r) s;
select pg_temp.expect('비참가자 → not_participant', r->>'reason' = 'not_participant', r)
from (select pg_temp.submit('a4', 'c9', 'b1', 40, null, 600000, 600000) as r) s;
select pg_temp.expect('무게 리그에 무게 없음 → invalid_input', r->>'reason' = 'invalid_input', r)
from (select pg_temp.submit('a2', 'ca', 'b5', 45, null, 600000, 600000) as r) s;
select pg_temp.expect('무게 리그 1250g → created', r->>'result' = 'created', r)
from (select pg_temp.submit('a2', 'cb', 'b5', null, 1250, 600000, 600000) as r) s;
select pg_temp.expect('개인 기록 길이 250 → invalid_input (예외가 아니라 거절)', r->>'reason' = 'invalid_input', r)
from (select pg_temp.submit('a2', 'd0', null, 250, null, 600000, 600000) as r) s;

-- 12 개인 기록 → pending + 인증 요청 + 인증 담당 투표 행
select pg_temp.expect('개인 → pending·인증',
  r->>'review_status' = 'pending' and (r->>'capture_verified')::boolean, r)
from (select pg_temp.submit('a2', 'cc', null, 38, null, 600000, 600000) as r) s;
select pg_temp.expect('인증 요청·투표 행', exists (
  select 1 from public.catch_verifications v
  join public.verification_votes vv on vv.verification_id = v.id
  where v.post_id = (select id from public.posts where capture_id = pg_temp.id('cc'))
    and v.submitter_id = pg_temp.id('a2') and vv.voter_id = pg_temp.id('a3')));

-- 13 같은 사진을 다른 촬영 ID 로 같은 리그에 → duplicate_photo
select pg_temp.expect('같은 사진 → duplicate_photo', r->>'reason' = 'duplicate_photo', r)
from (select pg_temp.submit('a2', 'cd', 'b1', 44, null, 600000, 600000, md5('c1') || md5('c1')) as r) s;

-- 14 마감된 리그여도 이미 받은 촬영 ID 는 exists (응답만 잃은 재시도)
insert into public.posts (user_id, league_id, image_url, capture_id, captured_at, capture_verified)
values (pg_temp.id('a2'), pg_temp.id('b3'), 'https://example.invalid/ce.jpg', pg_temp.id('ce'),
        now() - interval '3 hours', true);
select pg_temp.expect('마감 뒤 재전송 → exists', r->>'result' = 'exists', r)
from (select pg_temp.submit('a2', 'ce', 'b3', 45, null, 600000, 600000) as r) s;

-- 15 직접 INSERT(구버전 경로)로는 촬영 칼럼을 채울 수 없다. 리그 조과는 지금처럼 approved.
select set_config('request.jwt.claims', '{"sub":"00000000-0000-4000-8000-0000000000a2","role":"authenticated"}', true);
set local role authenticated;
insert into public.posts (user_id, league_id, image_url, capture_id, captured_at, capture_verified, review_status)
values ('00000000-0000-4000-8000-0000000000a2', '00000000-0000-4000-8000-0000000000b5',
        'https://example.invalid/direct.jpg', '00000000-0000-4000-8000-0000000000cf', now(), true, 'held');
reset role;
select pg_temp.expect('직접 INSERT → 촬영 칼럼 비움·approved',
  capture_id is null and captured_at is null and capture_verified is null and review_status = 'approved', to_jsonb(p))
from public.posts p where image_url = 'https://example.invalid/direct.jpg';

-- 16 작성자는 촬영 칼럼과 촬영 글의 사진·리그·측정값을 바꿀 수 없다. 메모는 바꿀 수 있다.
set local role authenticated;
do $$
declare v_ok boolean; v_sql text;
begin
  foreach v_sql in array array[
    'update public.posts set capture_verified = true where capture_id = ''00000000-0000-4000-8000-0000000000c4''',
    'update public.posts set length = 60 where capture_id = ''00000000-0000-4000-8000-0000000000c1''',
    'update public.posts set image_url = ''https://example.invalid/swap.jpg'' where capture_id = ''00000000-0000-4000-8000-0000000000c1''',
    'update public.posts set league_id = null, is_personal_record = true where capture_id = ''00000000-0000-4000-8000-0000000000c1''',
    'update public.posts set capture_verified = true where image_url = ''https://example.invalid/direct.jpg'''
  ] loop
    v_ok := false;
    begin
      execute v_sql;
    exception when others then
      v_ok := sqlerrm like '%USE_SUBMIT_CATCH%';
    end;
    if not v_ok then raise exception 'FAIL 작성자 변경이 막히지 않음: %', v_sql; end if;
  end loop;
  update public.posts set caption = '메모' where capture_id = '00000000-0000-4000-8000-0000000000c1';
end $$;
reset role;

-- 17 실행 권한
select pg_temp.expect('authenticated 실행 가능', has_function_privilege('authenticated',
  'public.submit_catch(uuid,uuid,text,text,double precision,numeric,numeric,text,text,numeric,numeric,bigint,bigint,timestamptz)', 'execute'));
select pg_temp.expect('anon 실행 불가', not has_function_privilege('anon',
  'public.submit_catch(uuid,uuid,text,text,double precision,numeric,numeric,text,text,numeric,numeric,bigint,bigint,timestamptz)', 'execute'));

-- 18 호스트가 예정보다 일찍 시작한 리그: 시작한 뒤 찍은 조과는 받는다(예정 시작 전이어도).
--    시작 처리 전에 찍은 것은 여전히 시간 밖. 시작 시각은 트리거만 적는다.
select pg_temp.expect('처음부터 진행 중으로 만든 리그도 시작 시각을 적는다', started_at = now(), to_jsonb(started_at))
from public.leagues where id = pg_temp.id('b1');
insert into public.leagues (id, host_id, title, location, start_time, end_time, status, rule) values
  (pg_temp.id('b6'), pg_temp.id('a1'), 'T일찍', 'x', now() + interval '30 minutes', now() + interval '4 hours', 'recruiting', '최대어');
insert into public.league_participants (league_id, user_id, status) values
  (pg_temp.id('b6'), pg_temp.id('a2'), 'approved'), (pg_temp.id('b6'), pg_temp.id('a3'), 'approved');
select pg_temp.expect('모집 중에는 시작 시각이 없다', started_at is null, to_jsonb(started_at))
from public.leagues where id = pg_temp.id('b6');
update public.leagues set status = 'in_progress' where id = pg_temp.id('b6');
select pg_temp.expect('시작 처리하면 시작 시각을 적는다', started_at = now(), to_jsonb(started_at))
from public.leagues where id = pg_temp.id('b6');
select set_config('request.jwt.claims', '{"sub":"00000000-0000-4000-8000-0000000000a1","role":"authenticated"}', true);
set local role authenticated;
update public.leagues set started_at = now() - interval '1 day', title = 'T일찍2' where id = '00000000-0000-4000-8000-0000000000b6';
reset role;
select pg_temp.expect('호스트도 시작 시각은 못 고친다', started_at = now() and title = 'T일찍2', to_jsonb(l))
from public.leagues l where id = pg_temp.id('b6');
select pg_temp.expect('일찍 시작한 뒤 찍음(예정 시작 30분 전) → approved', r->>'review_status' = 'approved', r)
from (select pg_temp.submit('a2', 'd1', 'b6', 40, null, 0, 0) as r) s;
select pg_temp.expect('시작 처리 전에 찍음 → outside_window', r->>'reason' = 'outside_window', r)
from (select pg_temp.submit('a2', 'd2', 'b6', 40, null, 600000, 600000) as r) s;

-- 19 작성자는 자기 글의 심사 상태를 못 바꾼다 — 호스트의 자기 보류 조과도 관리자·인증 담당이 푼다.
--    앱이 그대로 보여 줄 한국어 메시지이고, 정지 계정(42501)으로 오해되지 않는다.
insert into public.league_participants (league_id, user_id, status)
values (pg_temp.id('b1'), pg_temp.id('a1'), 'approved');
select pg_temp.expect('호스트 자기 조과(확인 안 됨) → held', r->>'review_status' = 'held', r)
from (select pg_temp.submit('a1', 'd3', 'b1', 44, null, null, 600000) as r) s;
select set_config('request.jwt.claims', '{"sub":"00000000-0000-4000-8000-0000000000a1","role":"authenticated"}', true);
set local role authenticated;
do $$
declare v_msg text; v_state text;
begin
  begin
    update public.posts set review_status = 'approved'
     where capture_id = '00000000-0000-4000-8000-0000000000d3';
  exception when others then
    get stacked diagnostics v_msg = message_text, v_state = returned_sqlstate;
  end;
  if v_msg is distinct from '내 조과의 심사 상태는 직접 바꿀 수 없어요. 관리자에게 요청해 주세요.'
     or v_state = '42501' then
    raise exception 'FAIL 자기 조과 심사 변경: % (%)', coalesce(v_msg, '막히지 않음'), v_state;
  end if;
end $$;
reset role;
select pg_temp.expect('자기 보류 조과는 그대로 held', review_status = 'held', to_jsonb(review_status))
from public.posts where capture_id = pg_temp.id('d3');

-- 20 촬영 ID 없이 부르면 예외(앱은 늘 보낸다). 같은 조과를 두 번 받을 수 있는 글을 만들지 않는다.
do $$
declare v_ok boolean := false;
begin
  perform set_config('request.jwt.claims',
    json_build_object('sub', pg_temp.id('a2'), 'role', 'authenticated')::text, true);
  begin
    perform public.submit_catch(
      p_capture_id => null, p_league_id => null,
      p_image_url => 'https://example.invalid/nullcap.jpg',
      p_image_hash => md5('nullcap') || md5('nullcap'),
      p_aspect_ratio => 1.0, p_length => 40, p_weight => null,
      p_caption => null, p_location => null, p_lat => null, p_lng => null,
      p_mono_elapsed_ms => 600000, p_wall_elapsed_ms => 600000,
      p_device_captured_at => now());
  exception when null_value_not_allowed then
    v_ok := true;
  end;
  if not v_ok then raise exception 'FAIL 촬영 ID 없는 submit_catch 가 막히지 않음'; end if;
end $$;
select pg_temp.expect('촬영 ID 없는 글은 없다', count(*) = 0, to_jsonb(count(*)))
from public.posts where image_url = 'https://example.invalid/nullcap.jpg';

\echo PASS offline_catch_capture
