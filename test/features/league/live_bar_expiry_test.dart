import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:fishing_competition/core/presentation/widgets/live_league_bar.dart';
import 'package:fishing_competition/features/league/data/league_model.dart';

League _league({
  required String id,
  required String status,
  required DateTime endTime,
}) =>
    League(
      id: id,
      hostId: 'h',
      title: '대회',
      location: '서울',
      status: status,
      startTime: endTime.subtract(const Duration(hours: 3)),
      endTime: endTime,
      createdAt: endTime.subtract(const Duration(days: 1)),
    );

void main() {
  final now = DateTime(2026, 12, 2, 12, 0);

  group('pickLiveLeague — 끝난 리그는 바를 띄우지 않는다', () {
    test('종료 시각이 지났으면 안 띄운다 (status 가 아직 in_progress 여도)', () {
      // cron 이 status 를 바꾸는 데 최대 10분 걸린다. 그 사이에도 바는
      // 내려가야 한다.
      final ended = _league(
        id: 'a',
        status: 'in_progress',
        endTime: now.subtract(const Duration(minutes: 1)),
      );
      expect(pickLiveLeague([ended], now), isNull);
    });

    test('진행중이고 종료 전이면 띄운다', () {
      final live = _league(
        id: 'b',
        status: 'in_progress',
        endTime: now.add(const Duration(hours: 1)),
      );
      expect(pickLiveLeague([live], now)?.id, 'b');
    });

    test('종료된 status 는 안 띄운다', () {
      final done = _league(
        id: 'c',
        status: 'completed',
        endTime: now.add(const Duration(hours: 1)),
      );
      expect(pickLiveLeague([done], now), isNull);
    });

    test('여럿이면 가장 먼저 끝나는 것', () {
      final soon = _league(
        id: 'soon',
        status: 'in_progress',
        endTime: now.add(const Duration(minutes: 30)),
      );
      final later = _league(
        id: 'later',
        status: 'in_progress',
        endTime: now.add(const Duration(hours: 5)),
      );
      expect(pickLiveLeague([later, soon], now)?.id, 'soon');
    });
  });

  group('바가 스스로 내려가는 장치가 있다', () {
    test('MainScreen 이 바가 떠 있는 동안 재확인 타이머를 돌린다', () {
      // pickLiveLeague 는 DateTime.now() 를 build 한 번의 값으로 판단한다.
      // 다시 그릴 장치가 없으면 리그가 끝나도 바가 남아, 앱을 껐다 켜야
      // 사라졌다. 이 줄들이 사라지면 그 버그가 돌아온다.
      final src = File('lib/core/presentation/screens/main_screen.dart')
          .readAsStringSync();
      expect(src, contains('_syncLiveBarTimer'));
      expect(src, contains('Timer.periodic'));
      expect(src, contains('invalidate(myJoinedLeaguesProvider)'));
    });

    test('당겨서 새로고침이 참가 목록까지 버린다', () {
      // LIVE 바가 보는 것은 myJoinedLeaguesProvider 다. 새로고침이 자기
      // 화면 목록만 버리면 바는 아무리 당겨도 안 내려간다 — 실제로 그랬다.
      for (final path in [
        'lib/features/my_league/presentation/screens/my_league_screen.dart',
        'lib/features/league/presentation/screens/league_screen.dart',
      ]) {
        final src = File(path).readAsStringSync();
        expect(src, contains('invalidateLeagueLists'), reason: path);
      }
    });
  });
}
