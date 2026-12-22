-- 블라인드 리그 검증. blind_league_before.sql → 마이그레이션 → 이 파일 순서로
-- begin … rollback 안에서 돌린다(실행 줄은 blind_league_before.sql 맨 위).
-- 실패하면 'FAIL …' 예외로 멈추고, 모두 통과하면 'PASS blind_league' 를 찍는다.
--
-- 사람: a1 개설자 · a2 참가자 A · a3 참가자 B · a4 외부인 · a5 관리자
-- 리그: b1 블라인드·진행중 · b2 보통·진행중(before 파일) · b3 블라인드·완료 · b4 블라인드·취소
--       b5 블라인드·모집중

insert into public.leagues (id, host_id, title, location, start_time, end_time, status, rule, is_blind) values
  (pg_temp.id('b1'), pg_temp.id('a1'), 'T블라인드진행', 'x', now() - interval '3 hours', now() + interval '1 hour', 'in_progress', '최대어', true);
insert into public.league_participants (league_id, user_id, status)
select pg_temp.id('b1'), pg_temp.id(u), 'approved' from unnest(array['a2', 'a3']) as u;
-- b1 조과: c3 A 50cm(런커) · c4 B 30cm
insert into public.posts (id, user_id, league_id, image_url, length, is_lunker, review_status) values
  (pg_temp.id('c3'), pg_temp.id('a2'), pg_temp.id('b1'), 'https://example.invalid/blind-c3.jpg', 50, true, 'approved'),
  (pg_temp.id('c4'), pg_temp.id('a3'), pg_temp.id('b1'), 'https://example.invalid/blind-c4.jpg', 30, false, 'approved');

-- ── 2-3 블라인드가 아닌 숫자는 그대로, 가려진 조과는 아무에게도 세지 않는다 ──────
--     (before 파일이 떠 둔 값과 같아야 한다. b3·b4 조과를 넣기 전에 본다.)
select pg_temp.as_user('a2');
select pg_temp.expect('2-3 보통 리그 순위 그대로',
  (select v from blind_snap where k = 'rank_b2')
    = (select jsonb_agg(to_jsonb(r) order by r.user_id) from public.get_league_ranking(pg_temp.id('b2')) r),
  (select jsonb_agg(to_jsonb(r) order by r.user_id) from public.get_league_ranking(pg_temp.id('b2')) r));
select pg_temp.expect('2-3 시즌 리그 점수 순위 그대로(A 의 가려진 조과 빠짐)',
  (select v from blind_snap where k = 'score_rank')
    = (select jsonb_agg(to_jsonb(r) order by r.user_id) from public.get_league_score_ranking(100) r),
  (select jsonb_agg(to_jsonb(r)) from public.get_league_score_ranking(100) r where r.user_id = pg_temp.id('a2')));
select pg_temp.expect('2-3 A 시즌 숫자 그대로',
  (select v from blind_snap where k = 'season_a')
    = (select jsonb_agg(to_jsonb(r)) from public.get_user_season_stats(pg_temp.id('a2')) r),
  (select jsonb_agg(to_jsonb(r)) from public.get_user_season_stats(pg_temp.id('a2')) r));
select pg_temp.expect('2-3 A 프로필 숫자 그대로',
  (select v from blind_snap where k = 'profile_a') = public.get_user_profile_summary(pg_temp.id('a2')),
  public.get_user_profile_summary(pg_temp.id('a2')));
select pg_temp.expect('2-3 팔로잉 점수 그대로',
  (select v from blind_snap where k = 'following_b')
    = (select jsonb_agg(to_jsonb(r) order by r.user_id) from public.get_following_with_max_score(pg_temp.id('a3')) r),
  (select jsonb_agg(to_jsonb(r) order by r.user_id) from public.get_following_with_max_score(pg_temp.id('a3')) r));
reset role;
select pg_temp.as_user('a3');
select pg_temp.expect('2-3 B 최고 순위 그대로(가려진 리그에서 1등으로 계산되지 않음)',
  (select v from blind_snap where k = 'season_b')
    = (select jsonb_agg(to_jsonb(r)) from public.get_user_season_stats(pg_temp.id('a3')) r),
  (select jsonb_agg(to_jsonb(r)) from public.get_user_season_stats(pg_temp.id('a3')) r));
reset role;

-- 나머지 블라인드 리그: b3 완료 · b4 취소 · b5 모집중
insert into public.leagues (id, host_id, title, location, start_time, end_time, status, rule, is_blind) values
  (pg_temp.id('b3'), pg_temp.id('a1'), 'T블라인드완료', 'x', now() - interval '5 hours', now() - interval '2 hours', 'completed', '최대어', true),
  (pg_temp.id('b4'), pg_temp.id('a1'), 'T블라인드취소', 'x', now() - interval '5 hours', now() + interval '1 hour', 'canceled', '최대어', true),
  (pg_temp.id('b5'), pg_temp.id('a1'), 'T블라인드모집', 'x', now() + interval '1 hour', now() + interval '5 hours', 'recruiting', '최대어', true);
insert into public.league_participants (league_id, user_id, status)
select pg_temp.id(l), pg_temp.id(u), 'approved'
from unnest(array['b3', 'b4', 'b5']) as l, unnest(array['a2', 'a3']) as u;
-- 조과: b3 에 c5 A 41 · c6 B 42 / b4 에 c7 A 43 · c8 B 44
insert into public.posts (id, user_id, league_id, image_url, length, review_status) values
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

-- ── 2-1 리그 순위: 가려진 동안 개설자·관리자 말고는 빈 결과 ────────────────
select pg_temp.as_user('a3');
select pg_temp.expect('2-1 B 에게 b1 순위는 빈 결과', count(*) = 0, to_jsonb(count(*)))
from public.get_league_ranking(pg_temp.id('b1'));
select pg_temp.expect('2-1 B 에게 b3(끝난 블라인드) 순위는 2명', count(*) = 2, to_jsonb(count(*)))
from public.get_league_ranking(pg_temp.id('b3'));
reset role;
select pg_temp.as_user('a1');
select pg_temp.expect('2-1 개설자에게 b1 순위 2명', count(*) = 2, to_jsonb(count(*)))
from public.get_league_ranking(pg_temp.id('b1'));
reset role;
select pg_temp.as_user('a5');
select pg_temp.expect('2-1 관리자에게 b1 순위 2명', count(*) = 2, to_jsonb(count(*)))
from public.get_league_ranking(pg_temp.id('b1'));
reset role;
select set_config('request.jwt.claims', '', true);
select pg_temp.expect('2-1 서버 내부에는 b1 순위 2명', count(*) = 2, to_jsonb(count(*)))
from public.get_league_ranking(pg_temp.id('b1'));

-- ── 2-4 가려진 동안: A 본인·개설자에게도 가려진 조과는 숫자에 안 들어간다 ────────
select pg_temp.as_user('a2');
select pg_temp.expect('2-4 A 시즌 최대어 45(가려진 50 빠짐)', max_fish_length = 45, to_jsonb(max_fish_length))
from public.get_user_season_stats(pg_temp.id('a2'));
select pg_temp.expect('2-4 A 프로필 최대어 45', (r->'max_fish'->>'length')::numeric = 45, r)
from (select public.get_user_profile_summary(pg_temp.id('a2')) as r) s;
select pg_temp.expect('2-4 A 런커 수 0(가려진 런커 빠짐)', (r->>'lunker_count')::int = 0, r)
from (select public.get_user_profile_summary(pg_temp.id('a2')) as r) s;
select pg_temp.expect('2-4 A 시즌 리그 점수 = b2·b3 조과 점수 합',
  r.score = (select sum(p.score) from public.posts p
             where p.user_id = pg_temp.id('a2') and p.league_id in (pg_temp.id('b2'), pg_temp.id('b3'))),
  to_jsonb(r))
from public.get_league_score_ranking(1000) r where r.user_id = pg_temp.id('a2');
reset role;
select pg_temp.as_user('a1');
select pg_temp.expect('2-4 개설자가 봐도 A 최대어 45', max_fish_length = 45, to_jsonb(max_fish_length))
from public.get_user_season_stats(pg_temp.id('a2'));
reset role;

-- ── 3 피드 공유 막기: 가려진 리그의 내 조과 사진으로 새 피드 글을 못 만든다 ─────────
select pg_temp.as_user('a2');
do $$
declare v_msg text;
begin
  begin
    insert into public.posts (user_id, image_url, caption)
    values ('00000000-0000-4000-8000-0000000000a2', 'https://example.invalid/blind-c3.jpg', '공유');
    v_msg := 'inserted';
  exception when others then
    v_msg := sqlerrm;
  end;
  if v_msg is distinct from '블라인드 리그 조과는 대회가 끝난 뒤에 공유할 수 있어요.' then
    raise exception 'FAIL 3-1 가려진 조과 피드 공유가 그 문장으로 막히지 않음: %', v_msg;
  end if;
end $$;
insert into public.posts (user_id, image_url, caption)
values (pg_temp.id('a2'), 'https://example.invalid/blind-c1.jpg', '보통 리그 공유');
insert into public.posts (user_id, image_url, caption)
values (pg_temp.id('a2'), 'https://example.invalid/blind-feed.jpg', '일반 글');
reset role;
select pg_temp.expect('3-2·3-3 보통 리그 조과 공유·일반 글은 들어간다', count(*) = 2, to_jsonb(count(*)))
from public.posts
where league_id is null and user_id = pg_temp.id('a2')
  and image_url in ('https://example.invalid/blind-c1.jpg', 'https://example.invalid/blind-feed.jpg');

-- ── 9 대회 종료 = 결과 공개 (개설자가 '대회 종료') ───────────────────────────
select pg_temp.as_user('a1');
update public.leagues set status = 'completed' where id = pg_temp.id('b1');
reset role;

select pg_temp.as_user('a3');
select pg_temp.expect('9 끝나면 B 가 A 의 b1 조과를 본다', count(*) = 1, to_jsonb(count(*)))
from public.posts where id = pg_temp.id('c3');
select pg_temp.expect('9 끝나면 B 에게 b1 순위 2명', count(*) = 2, to_jsonb(count(*)))
from public.get_league_ranking(pg_temp.id('b1'));
reset role;
select pg_temp.as_user('a2');
select pg_temp.expect('9 끝나면 A 시즌 최대어 50', max_fish_length = 50, to_jsonb(max_fish_length))
from public.get_user_season_stats(pg_temp.id('a2'));
select pg_temp.expect('9 끝나면 A 런커 수 1', (r->>'lunker_count')::int = 1, r)
from (select public.get_user_profile_summary(pg_temp.id('a2')) as r) s;
reset role;

-- 3-4 끝나면 공유된다
select pg_temp.as_user('a2');
insert into public.posts (user_id, image_url, caption)
values (pg_temp.id('a2'), 'https://example.invalid/blind-c3.jpg', '끝난 뒤 공유');
reset role;
select pg_temp.expect('3-4 끝난 뒤 공유는 들어간다', count(*) = 1, to_jsonb(count(*)))
from public.posts where league_id is null and image_url = 'https://example.invalid/blind-c3.jpg';

-- 3-5 결과 공개 알림: 승인된 참가자에게 한 번씩, 개설자는 없음
select pg_temp.expect('3-5 A·B 에게 한 번씩', count(*) = 2 and count(distinct user_id) = 2
    and bool_and(user_id in (pg_temp.id('a2'), pg_temp.id('a3'))),
  jsonb_agg(to_jsonb(n)))
from public.notifications n where type = 'league_result' and target_id = pg_temp.id('b1');
select pg_temp.expect('3-5 보낸 사람은 개설자, 문구는 리그 이름',
  bool_and(actor_id = pg_temp.id('a1') and body = '''T블라인드진행2'''), jsonb_agg(to_jsonb(n)))
from public.notifications n where type = 'league_result' and target_id = pg_temp.id('b1');

-- 3-6 블라인드가 아닌 리그 종료, 블라인드 리그 취소 → 알림 없음
update public.leagues set status = 'completed' where id = pg_temp.id('b2');
update public.leagues set status = 'canceled' where id = pg_temp.id('b5');
select pg_temp.expect('3-6 보통 리그 종료·블라인드 취소는 알림 없음', count(*) = 0, to_jsonb(count(*)))
from public.notifications where type = 'league_result' and target_id in (pg_temp.id('b2'), pg_temp.id('b5'));

-- 3-7 이미 끝난 블라인드 리그를 다시 completed 로 보내거나 제목만 바꿔도 새 알림 없음
update public.leagues set status = 'completed', title = 'T블라인드완료2' where id = pg_temp.id('b3');
select pg_temp.expect('3-7 이미 끝난 리그는 알림 없음', count(*) = 0, to_jsonb(count(*)))
from public.notifications where type = 'league_result' and target_id = pg_temp.id('b3');

-- 3-8 보너스는 지금처럼 한 번, 진짜 등수대로(A 50cm 1등 > B 30cm 2등)
select pg_temp.expect('3-8 보너스 A > B, 둘 다 받은 시각 있음',
  max(rank_bonus) filter (where user_id = pg_temp.id('a2'))
    > max(rank_bonus) filter (where user_id = pg_temp.id('a3'))
  and bool_and(rank_bonus_earned_at is not null),
  jsonb_agg(jsonb_build_object('u', user_id, 'bonus', rank_bonus, 'at', rank_bonus_earned_at)))
from public.league_participants where league_id = pg_temp.id('b1');

\echo PASS blind_league
