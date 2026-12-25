import 'package:flutter_test/flutter_test.dart';
import 'package:fishing_competition/core/utils/winter_season.dart';

void main() {
  group('겨울 장식은 12·1·2월에만 켜진다', () {
    test('11월 30일 밤에는 꺼져 있고 12월 1일 0시에 켜진다', () {
      expect(WinterSeason.isOn(DateTime(2026, 11, 30, 23, 59)), isFalse);
      expect(WinterSeason.isOn(DateTime(2026, 12, 1)), isTrue);
    });

    test('1월 한가운데도 켜져 있다 — 해가 바뀌어도 이어진다', () {
      expect(WinterSeason.isOn(DateTime(2026, 12, 31, 23, 59)), isTrue);
      expect(WinterSeason.isOn(DateTime(2027, 1, 15)), isTrue);
    });

    test('윤년 2월 29일 밤까지 켜져 있고 3월 1일에 꺼진다', () {
      expect(WinterSeason.isOn(DateTime(2028, 2, 29, 23, 59)), isTrue);
      expect(WinterSeason.isOn(DateTime(2028, 3, 1)), isFalse);
    });

    test('여름에는 꺼져 있다', () {
      expect(WinterSeason.isOn(DateTime(2027, 7, 1)), isFalse);
    });
  });

  test('시험에서는 날짜가 평소 날로 고정돼 있다 — 겨울에도 시험이 멈추지 않게', () {
    // test/flutter_test_config.dart 가 고정한다. 빠지면 12~2월에는 가운데
    // 버튼의 눈 때문에 하단 바를 그리는 시험이 끝나지 않는다.
    expect(WinterSeason.debugNow(), DateTime(2026, 6, 15));
    expect(WinterSeason.isOn(), isFalse);
  });

  group('날짜를 안 주면 시계를 본다', () {
    late DateTime Function() saved;
    setUp(() => saved = WinterSeason.debugNow);
    tearDown(() => WinterSeason.debugNow = saved);

    test('시험에서 시계를 바꿀 수 있다', () {
      WinterSeason.debugNow = () => DateTime(2027, 1, 10);
      expect(WinterSeason.isOn(), isTrue);

      WinterSeason.debugNow = () => DateTime(2027, 6, 10);
      expect(WinterSeason.isOn(), isFalse);
    });
  });
}
