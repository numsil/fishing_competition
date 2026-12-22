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

-- ── 4 자동 종료 시각 · 팀 잠금 · 옛 앱 막기 ─────────────────────────────────
-- 리그: d1 진행중(끝 +1h) · d2 진행중(끝 -30분) · d3 진행중(끝 -2h) · d4 모집중 · d5 완료
--       f1 팀(본인 고르기)·진행중(끝 +1h) · f2 팀·진행중(끝 -10분)
--       e1 진행중(끝 -2일) · e2 진행중(끝 -30분) · e3 블라인드·진행중(끝 -2일)
insert into public.leagues (id, host_id, title, location, start_time, end_time, status, rule, is_blind,
                            is_team_mode, team_assign_mode) values
  (pg_temp.id('d1'), pg_temp.id('a1'), 'T막기1', 'x', now() - interval '3 hours', now() + interval '1 hour', 'in_progress', '최대어', false, false, 'host'),
  (pg_temp.id('d2'), pg_temp.id('a1'), 'T막기2', 'x', now() - interval '3 hours', now() - interval '30 minutes', 'in_progress', '최대어', false, false, 'host'),
  (pg_temp.id('d3'), pg_temp.id('a1'), 'T막기3', 'x', now() - interval '5 hours', now() - interval '2 hours', 'in_progress', '최대어', false, false, 'host'),
  (pg_temp.id('d4'), pg_temp.id('a1'), 'T막기4', 'x', now() + interval '1 hour', now() + interval '5 hours', 'recruiting', '최대어', false, false, 'host'),
  (pg_temp.id('d5'), pg_temp.id('a1'), 'T막기5', 'x', now() - interval '5 hours', now() - interval '3 hours', 'completed', '최대어', false, false, 'host'),
  (pg_temp.id('f1'), pg_temp.id('a1'), 'T팀1', 'x', now() - interval '3 hours', now() + interval '1 hour', 'in_progress', '최대어', false, true, 'self'),
  (pg_temp.id('f2'), pg_temp.id('a1'), 'T팀2', 'x', now() - interval '3 hours', now() - interval '10 minutes', 'in_progress', '최대어', false, true, 'self'),
  (pg_temp.id('e1'), pg_temp.id('a1'), 'T자동1', 'x', now() - interval '3 days', now() - interval '2 days', 'in_progress', '최대어', false, false, 'host'),
  (pg_temp.id('e2'), pg_temp.id('a1'), 'T자동2', 'x', now() - interval '3 hours', now() - interval '30 minutes', 'in_progress', '최대어', false, false, 'host'),
  (pg_temp.id('e3'), pg_temp.id('a1'), 'T자동3', 'x', now() - interval '3 days', now() - interval '2 days', 'in_progress', '최대어', true, false, 'host');
insert into public.league_participants (league_id, user_id, status)
select pg_temp.id(l), pg_temp.id('a2'), 'approved'
from unnest(array['d1', 'd2', 'd3', 'd4', 'd5', 'f1', 'f2', 'e1', 'e2', 'e3']) as l;
insert into public.league_teams (id, league_id, name) values
  (pg_temp.id('f11'), pg_temp.id('f1'), '팀가'), (pg_temp.id('f12'), pg_temp.id('f1'), '팀나'),
  (pg_temp.id('f21'), pg_temp.id('f2'), '팀가'), (pg_temp.id('f22'), pg_temp.id('f2'), '팀나');

-- 4-1 자동 종료 시각: 한 함수가 규칙을 갖고, 계산된 칸이 그 값을 내준다. 최소 1시간 뒤.
--     23:30 끝 → 다음 날 00:30 은 서버 1·서버 2 규칙이 같은 값이라 서버 2 를 켠 뒤에도 맞다.
select pg_temp.expect('4-1 23:30 끝 → 다음 날 00:30',
  public.league_auto_end_at('2026-12-22 23:30+09') = '2026-12-23 00:30+09'::timestamptz,
  to_jsonb(public.league_auto_end_at('2026-12-22 23:30+09')));
select pg_temp.expect('4-1 언제나 끝나고 1시간 이상 뒤',
  bool_and(public.league_auto_end_at(t) >= t + interval '1 hour'),
  jsonb_agg(public.league_auto_end_at(t)))
from unnest(array['2026-12-22 00:00+09', '2026-12-22 14:00+09', '2026-12-22 22:58+09',
                  '2026-12-22 23:59+09']::timestamptz[]) as t;
select pg_temp.as_user('a3');
select pg_temp.expect('4-1 계산된 칸 auto_end_at = league_auto_end_at(끝 시각)',
  public.auto_end_at(l) = public.league_auto_end_at(l.end_time), to_jsonb(public.auto_end_at(l)))
from public.leagues l where l.id = pg_temp.id('d1');
reset role;

-- 4-3 팀 잠금: 끝나는 시각 전에는 바뀌고, 지나면 진행중이어도 거부
update public.league_participants set team_id = pg_temp.id('f11')
where league_id = pg_temp.id('f1') and user_id = pg_temp.id('a2');
do $$
declare v_msg text;
begin
  begin
    update public.league_participants set team_id = '00000000-0000-4000-8000-000000000f21'
    where league_id = '00000000-0000-4000-8000-0000000000f2' and user_id = '00000000-0000-4000-8000-0000000000a2';
    v_msg := 'updated';
  exception when others then
    v_msg := sqlerrm;
  end;
  if v_msg is distinct from '끝난 대회의 팀은 바꿀 수 없습니다.' then
    raise exception 'FAIL 4-3 끝나는 시각 뒤 팀 바꾸기가 그 문장으로 막히지 않음: %', v_msg;
  end if;
end $$;
select pg_temp.as_user('a2');
select public.set_my_league_team(pg_temp.id('f1'), pg_temp.id('f12'));
do $$
declare v_msg text;
begin
  begin
    perform public.set_my_league_team('00000000-0000-4000-8000-0000000000f2', '00000000-0000-4000-8000-000000000f22');
    v_msg := 'updated';
  exception when others then
    v_msg := sqlerrm;
  end;
  if v_msg is distinct from '끝난 대회의 팀은 바꿀 수 없습니다.' then
    raise exception 'FAIL 4-3 끝나는 시각 뒤 내 팀 고르기가 그 문장으로 막히지 않음: %', v_msg;
  end if;
end $$;
reset role;
select pg_temp.expect('4-3 시간 안 팀 바꾸기는 됨(f1 → 팀나)', team_id = pg_temp.id('f12'), to_jsonb(team_id))
from public.league_participants where league_id = pg_temp.id('f1') and user_id = pg_temp.id('a2');

-- 4-4 옛 앱 막기: 직접 넣기는 진행중 + 끝나고 1시간 안만, 오류 코드는 42501 이 아님
select pg_temp.as_user('a2');
insert into public.posts (user_id, league_id, image_url, length)
values (pg_temp.id('a2'), pg_temp.id('d1'), 'https://example.invalid/cap-d1.jpg', 40);
insert into public.posts (user_id, league_id, image_url, length)
values (pg_temp.id('a2'), pg_temp.id('d2'), 'https://example.invalid/cap-d2.jpg', 40);
insert into public.posts (user_id, image_url, caption)
values (pg_temp.id('a2'), 'https://example.invalid/cap-feed.jpg', '피드');
do $$
declare v_msg text; v_state text; v_lg text;
begin
  foreach v_lg in array array['d3', 'd4', 'd5'] loop
    begin
      insert into public.posts (user_id, league_id, image_url, length)
      values ('00000000-0000-4000-8000-0000000000a2', ('00000000-0000-4000-8000-0000000000' || v_lg)::uuid,
              'https://example.invalid/cap-' || v_lg || '.jpg', 40);
      v_msg := 'inserted'; v_state := null;
    exception when others then
      v_msg := sqlerrm; v_state := sqlstate;
    end;
    if v_msg is distinct from '대회 조과를 올릴 수 있는 시간이 지났어요.' then
      raise exception 'FAIL 4-4 % 직접 넣기가 그 문장으로 막히지 않음: %', v_lg, v_msg;
    end if;
    if v_state = '42501' then
      raise exception 'FAIL 4-4 % 막힌 오류가 42501(정지 계정으로 오인)', v_lg;
    end if;
  end loop;
end $$;
reset role;
select pg_temp.expect('4-4 시간 안 리그 조과 2건·피드 1건은 들어감', count(*) = 3, to_jsonb(count(*)))
from public.posts where image_url in ('https://example.invalid/cap-d1.jpg',
  'https://example.invalid/cap-d2.jpg', 'https://example.invalid/cap-feed.jpg');

-- 4-5 새 앱(submit_catch)은 영향 없음: 끝난 지 2시간, 끝나기 전(2.5시간 전)에 찍은 사진은 받는다.
--     시작 시각은 트리거가 '지금'으로 적으므로 잠깐 꺼서 과거로 둔다(offline_catch_capture_test 와 같은 방법).
create function pg_temp.submit(u text, cap text, lg text, len numeric, mono bigint, wall bigint)
  returns jsonb language plpgsql as $$
begin
  perform set_config('request.jwt.claims',
    json_build_object('sub', pg_temp.id(u), 'role', 'authenticated')::text, true);
  return public.submit_catch(
    p_capture_id => pg_temp.id(cap),
    p_league_id => pg_temp.id(lg),
    p_image_url => 'https://example.invalid/' || cap || '.jpg',
    p_image_hash => md5(cap) || md5(cap),
    p_aspect_ratio => 1.0, p_length => len, p_weight => null,
    p_caption => null, p_location => null, p_lat => null, p_lng => null,
    p_mono_elapsed_ms => mono, p_wall_elapsed_ms => wall,
    p_device_captured_at => now() - (wall || ' milliseconds')::interval);
end $$;
alter table public.leagues disable trigger trg_stamp_league_started_at;
update public.leagues set started_at = now() - interval '5 hours' where id = pg_temp.id('d3');
alter table public.leagues enable trigger trg_stamp_league_started_at;
select pg_temp.expect('4-5 submit_catch 는 끝나고 1시간 뒤에도 끝나기 전 사진을 받는다',
  r->>'result' = 'created', r)
from (select pg_temp.submit('a2', 'cc1', 'd3', 41, 9000000, 9000000) as r) s;
select set_config('request.jwt.claims', '', true);

-- 4-2 자동 종료(10분마다 도는 예약 작업과 같은 호출): 시각이 지난 리그만 끝낸다.
--     블라인드 리그도 자동 종료 = 결과 공개 알림.
select public.auto_complete_expired_leagues();
select pg_temp.expect('4-2 끝난 지 2일 → 자동 종료', status = 'completed', to_jsonb(status))
from public.leagues where id = pg_temp.id('e1');
select pg_temp.expect('4-2 끝난 지 30분 → 아직 진행중', status = 'in_progress', to_jsonb(status))
from public.leagues where id = pg_temp.id('e2');
select pg_temp.expect('4-2 블라인드 자동 종료 → 결과 공개 알림',
  count(*) = 1 and bool_and(actor_id = pg_temp.id('a1')), jsonb_agg(to_jsonb(n)))
from public.notifications n
where type = 'league_result' and target_id = pg_temp.id('e3') and user_id = pg_temp.id('a2');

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
