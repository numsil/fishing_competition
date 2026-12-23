import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show User;
import 'package:fishing_competition/features/auth/data/auth_repository.dart';
import 'package:fishing_competition/features/league/data/league_repository.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:fishing_competition/features/catch_box/data/my_league_cache.dart';
import 'package:fishing_competition/features/league/data/league_model.dart';

final now = DateTime(2026, 12, 14, 10, 0);

League _l(String id, String status,
        {required DateTime start, required DateTime end, String rule = '최대어'}) =>
    League(
      id: id,
      hostId: 'h',
      title: '리그 $id',
      location: 'x',
      status: status,
      rule: rule,
      startTime: start,
      endTime: end,
      createdAt: DateTime(2026, 12, 1),
    );

Duration h(int n) => Duration(hours: n);

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('save/load 왕복: 규칙·시작·종료·상태 보존', () async {
    const cache = MyLeagueCache();
    final l = _l('a', 'in_progress',
        start: now.subtract(h(2)), end: now.add(h(3)), rule: '무게');
    await cache.save('u1', [l]);

    final back = (await cache.load('u1')).single;
    expect(back.id, 'a');
    expect(back.title, '리그 a');
    expect(back.rule, '무게');
    expect(back.status, 'in_progress');
    expect(back.startTime, l.startTime);
    expect(back.endTime, l.endTime);
  });

  test('계정별로 따로 저장한다', () async {
    const cache = MyLeagueCache();
    await cache.save('u1', [_l('a', 'in_progress', start: now, end: now.add(h(1)))]);
    await cache.save('u2', [_l('b', 'recruiting', start: now, end: now.add(h(1)))]);

    expect((await cache.load('u1')).map((l) => l.id), ['a']);
    expect((await cache.load('u2')).map((l) => l.id), ['b']);
    expect(await cache.load('u3'), isEmpty);
  });

  group('captureCandidates', () {
    test('후보: 진행 중이고 종료 전', () {
      final l = _l('a', 'in_progress', start: now.subtract(h(1)), end: now.add(h(1)));
      expect(captureCandidates([l], now), [l]);
    });

    test('후보: 모집 중이어도 리그 시간 안이면 포함 (오프라인 동안 시작됐을 수 있다)', () {
      final l = _l('a', 'recruiting', start: now.subtract(h(1)), end: now.add(h(1)));
      expect(captureCandidates([l], now), [l]);
      final startsNow = _l('b', 'recruiting', start: now, end: now.add(h(1)));
      expect(captureCandidates([startsNow], now), [startsNow]);
    });

    test('후보 아님: 모집 중인데 시작 전 / 종료 시각 지남 / 완료 / 취소', () {
      final notYet = _l('a', 'recruiting', start: now.add(h(1)), end: now.add(h(3)));
      final over = _l('b', 'in_progress', start: now.subtract(h(3)), end: now);
      final overRecruiting =
          _l('c', 'recruiting', start: now.subtract(h(3)), end: now.subtract(h(1)));
      final done = _l('d', 'completed', start: now.subtract(h(1)), end: now.add(h(1)));
      final canceled = _l('e', 'canceled', start: now.subtract(h(1)), end: now.add(h(1)));
      expect(captureCandidates([notYet, over, overRecruiting, done, canceled], now),
          isEmpty);
    });
  });

  group('provider', providerTests);

  group('pickCaptureLeague', () {
    test('진행 중 리그가 있으면 종료가 더 이른 모집 중 후보가 있어도 진행 중 리그를 고른다', () {
      // 하단 라이브 바(pickLiveLeague)와 같은 리그여야 한다 (스펙 §5-5).
      final live = _l('live', 'in_progress', start: now.subtract(h(2)), end: now.add(h(4)));
      final early = _l('early', 'recruiting', start: now.subtract(h(1)), end: now.add(h(1)));
      expect(pickCaptureLeague([early, live], now)?.id, 'live');
    });

    test('진행 중이 없으면 시간 안의 모집 중 리그 중 종료가 이른 것, 후보가 없으면 null', () {
      final late = _l('late', 'recruiting', start: now.subtract(h(1)), end: now.add(h(5)));
      final early = _l('early', 'recruiting', start: now.subtract(h(1)), end: now.add(h(2)));
      expect(pickCaptureLeague([late, early], now)?.id, 'early');

      final notYet = _l('x', 'recruiting', start: now.add(h(1)), end: now.add(h(3)));
      expect(pickCaptureLeague([notYet], now), isNull);
      expect(pickCaptureLeague([], now), isNull);
    });
  });
}

class _Repo extends Fake implements LeagueRepository {
  _Repo(this._result);
  final Future<List<League>> Function() _result;
  @override
  Future<List<League>> getMyJoinedLeagues() => _result();
}

final _user = User(
  id: 'u1',
  appMetadata: const {},
  userMetadata: const {},
  aud: 'authenticated',
  createdAt: '2026-12-01T00:00:00Z',
);

ProviderContainer _container(Future<List<League>> Function() result) {
  final c = ProviderContainer(overrides: [
    leagueRepositoryProvider.overrideWithValue(_Repo(result)),
    currentUserProvider.overrideWith((ref) => _user),
  ]);
  addTearDown(c.dispose);
  return c;
}

void providerTests() {
  final live =
      _l('a', 'in_progress', start: now.subtract(h(1)), end: now.add(h(2)));

  test('myJoinedLeagues: 서버에서 받으면 폰에 적어 둔다', () async {
    final c = _container(() async => [live]);
    expect((await c.read(myJoinedLeaguesProvider.future)).single.id, 'a');
    expect((await const MyLeagueCache().load('u1')).single.id, 'a');
  });

  test('myJoinedLeagues: 인터넷이 없으면 적어 둔 목록을 준다', () async {
    await const MyLeagueCache().save('u1', [live]);
    final c = _container(() async => throw const SocketException('offline'));
    expect((await c.read(myJoinedLeaguesProvider.future)).single.id, 'a');
  });

  test('myJoinedLeagues: 적어 둔 것도 없으면 원래 오류를 낸다', () async {
    final c = _container(() async => throw const SocketException('offline'));
    await expectLater(
        c.read(myJoinedLeaguesProvider.future), throwsA(isA<SocketException>()));
  });
}
