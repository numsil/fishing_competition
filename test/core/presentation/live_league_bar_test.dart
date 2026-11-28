import 'package:flutter_test/flutter_test.dart';
import 'package:fishing_competition/core/presentation/widgets/live_league_bar.dart';
import 'package:fishing_competition/features/league/data/league_model.dart';

void main() {
  final now = DateTime.utc(2026, 11, 28, 6, 0);
  League league(String id, String status, {Duration endsIn = const Duration(hours: 2)}) =>
      League(
        id: id,
        hostId: 'h',
        title: id,
        location: 'x',
        startTime: now.subtract(const Duration(hours: 1)),
        endTime: now.add(endsIn),
        status: status,
        createdAt: now.subtract(const Duration(days: 1)),
      );

  group('pickLiveLeague', () {
    test('빈 목록 → null', () {
      expect(pickLiveLeague(const [], now), isNull);
    });

    test('모집중만 있으면 null', () {
      expect(pickLiveLeague([league('L1', 'recruiting')], now), isNull);
    });

    test('진행중 + 종료 전 → 그 리그', () {
      expect(pickLiveLeague([league('R', 'recruiting'), league('L1', 'in_progress')], now)?.id, 'L1');
    });

    test('종료 시각이 지났으면 status 가 진행중이어도 null', () {
      final l = league('L1', 'in_progress', endsIn: const Duration(minutes: -1));
      expect(pickLiveLeague([l], now), isNull);
    });

    test('진행중이 여럿이면 종료 임박한 것', () {
      final later = league('LATE', 'in_progress', endsIn: const Duration(hours: 5));
      final sooner = league('SOON', 'in_progress', endsIn: const Duration(hours: 1));
      expect(pickLiveLeague([later, sooner], now)?.id, 'SOON');
    });
  });

  group('hideLiveBarOn', () {
    test('그 리그 상세 안이면 숨김', () {
      expect(hideLiveBarOn('/league/detail/L1', 'L1'), isTrue);
    });

    test('다른 리그 상세나 다른 탭이면 표시', () {
      expect(hideLiveBarOn('/league/detail/L2', 'L1'), isFalse);
      expect(hideLiveBarOn('/feed', 'L1'), isFalse);
      expect(hideLiveBarOn('/league', 'L1'), isFalse);
    });
  });
}
