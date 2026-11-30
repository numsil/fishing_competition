import 'package:flutter_test/flutter_test.dart';
import 'package:fishing_competition/features/league/presentation/screens/league_create_screen.dart';

/// 팀당 정원을 +/- 버튼으로만 바꿀 수 있던 것을 직접 칠 수 있게 바꿨다.
/// 20명을 맞추려고 스무 번 누르던 자리다.
///
/// 칸이 두 자리라 99 까지 쳐지는데 저장되는 값은 상한까지다. 화면과
/// 저장값이 어긋나면 무엇이 들어갔는지 알 수 없으므로 여기서 접는다.
void main() {
  group('친 글자를 숫자로', () {
    test('보통 값', () {
      expect(normalizeTeamCapacity('5'), 5);
      expect(normalizeTeamCapacity('12'), 12);
    });

    test('앞뒤 공백은 무시한다', () {
      expect(normalizeTeamCapacity(' 7 '), 7);
    });
  });

  group('무제한', () {
    test('빈 칸은 0 — 무제한이다', () {
      expect(normalizeTeamCapacity(''), 0);
      expect(normalizeTeamCapacity('   '), 0);
    });

    test('0 을 직접 쳐도 무제한', () {
      expect(normalizeTeamCapacity('0'), 0);
    });
  });

  group('상한', () {
    test('상한을 넘기면 상한으로 접는다', () {
      expect(normalizeTeamCapacity('99'), kMaxTeamCapacity);
      expect(normalizeTeamCapacity('51'), kMaxTeamCapacity);
    });

    test('상한 자체는 그대로', () {
      expect(normalizeTeamCapacity('$kMaxTeamCapacity'), kMaxTeamCapacity);
    });
  });

  group('이상한 입력', () {
    test('숫자가 아니면 무제한으로 둔다 — 멋대로 1 을 넣지 않는다', () {
      expect(normalizeTeamCapacity('abc'), 0);
      expect(normalizeTeamCapacity('-3'), 0);
    });
  });
}
