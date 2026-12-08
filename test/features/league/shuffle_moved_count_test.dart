import 'package:flutter_test/flutter_test.dart';
import 'package:fishing_competition/features/league/presentation/widgets/team_shuffle_slot_dialog.dart';

void main() {
  group('shuffleMovedCount', () {
    test('아무도 안 바뀌면 0', () {
      expect(
        shuffleMovedCount(
          before: const {'a': 't1', 'b': 't2'},
          after: const {'a': 't1', 'b': 't2'},
        ),
        0,
      );
    });

    test('두 명이 맞바뀌면 2 — 균등 분할에서 홀수는 나올 수 없다', () {
      expect(
        shuffleMovedCount(
          before: const {'a': 't1', 'b': 't2'},
          after: const {'a': 't2', 'b': 't1'},
        ),
        2,
      );
    });

    test('미배정(null)에서 팀으로 들어온 사람도 이동이다', () {
      expect(
        shuffleMovedCount(
          before: const {'a': null},
          after: const {'a': 't1'},
        ),
        1,
      );
    });

    test('after 에 없는 사람은 세지 않는다 — 결과를 모르는 사람이다', () {
      expect(
        shuffleMovedCount(
          before: const {'a': 't1', 'b': 't2'},
          after: const {'a': 't2'},
        ),
        1,
      );
    });
  });

  group('shuffleSlotRowCount', () {
    test('균등 분할이면 인원 / 팀수', () {
      expect(shuffleSlotRowCount(peopleCount: 12, teamCount: 2), 6);
      expect(shuffleSlotRowCount(peopleCount: 10, teamCount: 5), 2);
    });

    test('나누어떨어지지 않으면 올림 — 많이 받은 팀이 들어갈 자리가 있어야 한다', () {
      expect(shuffleSlotRowCount(peopleCount: 11, teamCount: 2), 6);
      expect(shuffleSlotRowCount(peopleCount: 13, teamCount: 4), 4);
    });

    test('결과가 올림보다 많으면 그 팀에 맞춰 늘린다', () {
      expect(
        shuffleSlotRowCount(
          peopleCount: 12,
          teamCount: 2,
          sizeByTeamId: const {'a': 9, 'b': 3},
        ),
        9,
      );
    });

    test('결과가 올림보다 적어도 줄이지 않는다 — 돌던 칸이 사라지면 화면이 튄다', () {
      expect(
        shuffleSlotRowCount(
          peopleCount: 12,
          teamCount: 2,
          sizeByTeamId: const {'a': 4, 'b': 4},
        ),
        6,
      );
    });

    test('참가자가 없어도 한 줄은 그린다', () {
      expect(shuffleSlotRowCount(peopleCount: 0, teamCount: 2), 1);
    });

    test('팀이 없으면 0 — 셔플 버튼 자체가 막혀 있지만 0으로 나누지 않는다', () {
      expect(shuffleSlotRowCount(peopleCount: 12, teamCount: 0), 0);
    });
  });
}
