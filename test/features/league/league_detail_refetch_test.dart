import 'package:flutter_test/flutter_test.dart';
import 'package:fishing_competition/features/league/data/league_model.dart';
import 'package:fishing_competition/features/league/presentation/screens/league_detail_screen.dart';

/// 리그 상세를 열 때 언제 다시 받아야 하는지.
///
/// '시작했는데 들어가면 시작 전', '종료했는데 아직 리그중' 이 여기서 났다.
/// 실시간 신호를 놓치면 5분 캐시가 끝날 때까지 옛 화면이 남는다.
League _l({
  required String status,
  required DateTime start,
  required DateTime end,
}) =>
    League(
      id: 'L1',
      hostId: 'h',
      title: '테스트',
      location: '백곡지',
      startTime: start,
      endTime: end,
      status: status,
      createdAt: DateTime(2026, 12, 1),
    );

void main() {
  final now = DateTime(2026, 12, 1, 12, 0);

  group('모집중', () {
    test('시작이 한참 남았으면 캐시를 쓴다', () {
      final l = _l(
          status: 'recruiting',
          start: now.add(const Duration(hours: 5)),
          end: now.add(const Duration(hours: 9)));
      expect(shouldRefetchLeague(l, now), isFalse);
    });

    test('시작 1시간 전을 지났으면 다시 받는다 — 호스트가 시작했을 수 있다', () {
      final l = _l(
          status: 'recruiting',
          start: now.add(const Duration(minutes: 30)),
          end: now.add(const Duration(hours: 4)));
      expect(shouldRefetchLeague(l, now), isTrue);
    });
  });

  group('진행중', () {
    test('아직 진행 시간 안이면 캐시를 쓴다', () {
      final l = _l(
          status: 'in_progress',
          start: now.subtract(const Duration(hours: 2)),
          end: now.add(const Duration(hours: 2)));
      expect(shouldRefetchLeague(l, now), isFalse);
    });

    test('종료 시각을 지났으면 다시 받는다 — cron 이 끝냈을 수 있다', () {
      final l = _l(
          status: 'in_progress',
          start: now.subtract(const Duration(hours: 6)),
          end: now.subtract(const Duration(minutes: 10)));
      expect(shouldRefetchLeague(l, now), isTrue);
    });
  });

  group('더 바뀌지 않는 리그', () {
    test('종료·취소는 캐시를 그대로 쓴다', () {
      for (final s in ['completed', 'canceled']) {
        final l = _l(
            status: s,
            start: now.subtract(const Duration(days: 2)),
            end: now.subtract(const Duration(days: 1)));
        expect(shouldRefetchLeague(l, now), isFalse, reason: s);
      }
    });
  });
}
