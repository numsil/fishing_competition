import 'package:flutter_test/flutter_test.dart';
import 'package:fishing_competition/features/league/data/team_assign_options.dart';

/// 팀을 만들 때마다 이름을 지어내는 것이 번거롭다. A, B, C … 를 미리
/// 채워 주고, 바꾸고 싶으면 덮어쓰게 한다.
void main() {
  group('비어 있는 다음 글자', () {
    test('아무 팀도 없으면 A', () {
      expect(nextDefaultTeamName([]), 'A');
    });

    test('A 가 있으면 B', () {
      expect(nextDefaultTeamName(['A']), 'B');
      expect(nextDefaultTeamName(['A', 'B', 'C']), 'D');
    });

    test('중간이 비면 그 자리를 다시 쓴다', () {
      expect(nextDefaultTeamName(['A', 'C']), 'B');
    });

    test('직접 지은 이름과는 겹치지 않는다', () {
      expect(nextDefaultTeamName(['백곡지 파이터', '진천 런커']), 'A');
    });
  });

  group('같은 이름으로 보는 범위', () {
    test('대소문자를 가리지 않는다', () {
      expect(nextDefaultTeamName(['a']), 'B');
    });

    test('앞뒤 공백은 무시한다', () {
      expect(nextDefaultTeamName([' A ', 'B']), 'C');
    });

    test('빈 이름은 자리를 차지하지 않는다', () {
      expect(nextDefaultTeamName(['', '   ']), 'A');
    });
  });

  group('Z 를 넘겨도', () {
    test('AA, AB 로 이어진다', () {
      final az = [for (var c = 65; c <= 90; c++) String.fromCharCode(c)];
      expect(nextDefaultTeamName(az), 'AA');
      expect(nextDefaultTeamName([...az, 'AA']), 'AB');
    });

    test('빈 이름을 주는 일은 없다', () {
      expect(nextDefaultTeamName(['A']).isNotEmpty, isTrue);
    });
  });
}
