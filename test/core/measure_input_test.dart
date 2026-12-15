import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fishing_competition/core/utils/measure_input.dart';

/// 한 글자씩 실제로 쳐 넣어 본다. 입력 규칙은 "완성된 문장"이 아니라
/// 타이핑 중간중간에 걸리는 것이라, 통째로 넣어 보면 실제와 다르다.
String typeIn(String typed, {List<TextInputFormatter>? formatters}) {
  final fs = formatters ?? measureInputFormatters();
  var v = const TextEditingValue();
  for (final ch in typed.split('')) {
    var next = TextEditingValue(
      text: v.text + ch,
      selection: TextSelection.collapsed(offset: v.text.length + 1),
    );
    for (final f in fs) {
      next = f.formatEditUpdate(v, next);
    }
    v = next;
  }
  return v.text;
}

void main() {
  group('measureInputFormatters — 계측값 입력 규칙', () {
    test('쉼표는 점으로 받는다 (지우면 42.5가 425가 된다)', () {
      expect(typeIn('42,5'), '42.5');
    });

    test('점을 두 번 눌러도 숫자가 엉뚱한 자리에 붙지 않는다', () {
      expect(typeIn('12.3.4'), '12.3');
    });

    test('소수점은 한 자리까지', () {
      expect(typeIn('42.55555'), '42.5');
    });

    test('맨 앞 점은 0.으로 채운다', () {
      expect(typeIn('.5'), '0.5');
    });

    test('숫자와 점 말고는 들어오지 않는다', () {
      expect(typeIn('4a2-'), '42');
    });

    test('정수부는 6자리까지 (무게 100000g 까지 들어간다)', () {
      expect(typeIn('1234567'), '123456');
    });

    test('지우는 중에도 막히지 않는다', () {
      expect(typeIn('42.5'), '42.5');
      expect(typeIn(''), '');
    });
  });

  group('parseMeasure — 값 읽기', () {
    test('정상값', () {
      expect(parseMeasure('42.5'), 42.5);
      expect(parseMeasure(' 42.5 '), 42.5);
    });

    test('비었거나 숫자가 아니면 null', () {
      expect(parseMeasure(''), isNull);
      expect(parseMeasure('.'), isNull);
      expect(parseMeasure('abc'), isNull);
    });

    test('점으로 끝나도 읽는다 (42. → 42)', () {
      expect(parseMeasure('42.'), 42.0);
    });
  });

  group('measureRangeError — 범위 안내', () {
    test('정상 길이·무게는 통과', () {
      expect(measureRangeError(42.5, isWeight: false), isNull);
      expect(measureRangeError(980, isWeight: true), isNull);
    });

    test('쉼표 사고로 10배가 된 값은 걸린다', () {
      expect(measureRangeError(425, isWeight: false), isNotNull);
    });

    test('오타로 친 큰 수는 걸린다', () {
      expect(measureRangeError(999999, isWeight: false), isNotNull);
      expect(measureRangeError(999999, isWeight: true), isNotNull);
    });

    test('0 이하는 걸린다', () {
      expect(measureRangeError(0, isWeight: false), isNotNull);
      expect(measureRangeError(-1, isWeight: false), isNotNull);
    });

    test('필수 칸이 비면 걸리고, 선택 칸이 비면 통과', () {
      expect(measureRangeError(null, isWeight: false), isNotNull);
      expect(measureRangeError(null, isWeight: false, required: false), isNull);
    });

    test('안내 문구는 길이와 무게를 구분해서 말한다', () {
      expect(measureRangeError(425, isWeight: false), contains('길이'));
      expect(measureRangeError(999999, isWeight: true), contains('무게'));
    });
  });
}
