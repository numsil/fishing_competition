import 'package:flutter_test/flutter_test.dart';
import 'package:fishing_competition/features/league/data/league_model.dart';
import 'package:fishing_competition/features/league/data/my_league_pins.dart';

League _l(
  String id, {
  required String status,
  required String start,
}) =>
    League(
      id: id,
      hostId: 'h',
      title: id,
      location: '',
      status: status,
      startTime: DateTime.parse(start),
      endTime: DateTime.parse(start).add(const Duration(hours: 6)),
      createdAt: DateTime.parse(start),
    );

void main() {
  group('pinnedMyLeagues', () {
    test('아무것도 없으면 빈 목록', () {
      expect(pinnedMyLeagues(hosted: const [], participated: const []), isEmpty);
    });

    test('종료·취소된 리그는 고정하지 않는다 — 회차가 쌓이면 상단이 과거로 막힌다', () {
      final pinned = pinnedMyLeagues(
        hosted: [
          _l('done', status: 'completed', start: '2026-11-01T09:00:00Z'),
          _l('gone', status: 'canceled', start: '2026-11-02T09:00:00Z'),
          _l('live', status: 'in_progress', start: '2026-12-08T09:00:00Z'),
        ],
        participated: const [],
      );
      expect(pinned.map((l) => l.id), ['live']);
    });

    test('개설과 참여에 같은 리그가 있으면 한 번만 — 호스트는 자기 리그의 참가자다', () {
      final mine = _l('a', status: 'recruiting', start: '2026-12-10T09:00:00Z');
      final pinned = pinnedMyLeagues(hosted: [mine], participated: [mine]);
      expect(pinned.map((l) => l.id), ['a']);
    });

    test('진행중이 모집중보다 먼저 — 지금 뛰는 대회가 가장 급하다', () {
      final pinned = pinnedMyLeagues(
        hosted: [
          _l('open', status: 'recruiting', start: '2026-12-09T09:00:00Z'),
          _l('live', status: 'in_progress', start: '2026-12-20T09:00:00Z'),
        ],
        participated: const [],
      );
      expect(pinned.map((l) => l.id), ['live', 'open']);
    });

    test('같은 상태면 시작이 빠른 순', () {
      final pinned = pinnedMyLeagues(
        hosted: const [],
        participated: [
          _l('late', status: 'recruiting', start: '2026-12-25T09:00:00Z'),
          _l('soon', status: 'recruiting', start: '2026-12-09T09:00:00Z'),
        ],
      );
      expect(pinned.map((l) => l.id), ['soon', 'late']);
    });

    test('시작 시각까지 같으면 id 순 — 같은 목록을 두 번 그려도 자리가 안 바뀐다', () {
      final pinned = pinnedMyLeagues(
        hosted: [
          _l('b', status: 'recruiting', start: '2026-12-09T09:00:00Z'),
          _l('a', status: 'recruiting', start: '2026-12-09T09:00:00Z'),
        ],
        participated: const [],
      );
      expect(pinned.map((l) => l.id), ['a', 'b']);
    });
  });

  group('pendingPinnedIds', () {
    test('고정된 리그 중 승인 대기인 것만', () {
      final waiting = _l('waiting', status: 'recruiting', start: '2026-12-09T09:00:00Z');
      final joined = _l('joined', status: 'recruiting', start: '2026-12-10T09:00:00Z');
      expect(
        pendingPinnedIds(pinned: [waiting, joined], pending: [waiting]),
        {'waiting'},
      );
    });

    test('승인 대기인데 이미 끝난 리그는 고정에서 빠지므로 배지도 안 붙는다', () {
      final ended = _l('ended', status: 'completed', start: '2026-11-01T09:00:00Z');
      final live = _l('live', status: 'in_progress', start: '2026-12-08T09:00:00Z');
      final pinned = pinnedMyLeagues(hosted: const [], participated: [ended, live]);
      expect(pinned.map((l) => l.id), ['live']);
      expect(pendingPinnedIds(pinned: pinned, pending: [ended]), isEmpty);
    });

    test('승인 대기가 없으면 빈 집합', () {
      final l = _l('a', status: 'recruiting', start: '2026-12-09T09:00:00Z');
      expect(pendingPinnedIds(pinned: [l], pending: const []), isEmpty);
    });
  });
}
