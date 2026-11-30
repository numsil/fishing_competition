import 'package:flutter_test/flutter_test.dart';
import 'package:fishing_competition/features/league/presentation/screens/league_create_screen.dart';

/// 리그 시각 입력은 사람이 치는 대로 읽어야 한다.
///
/// 예전 포맷터는 무조건 앞 두 자리를 '시'로 잘랐다. 7시 15분을 노리고
/// `715` 를 치면 `71:5` 가 되고, 71시는 없으므로 저장할 때 통째로 버려져
/// 자정이 됐다 — 경고도 없이. 앞에 0 을 붙이는 사람만 제대로 입력됐다.
void main() {
  String? t(String raw) => normalizeTime(raw);

  group('자릿수가 의도를 말해 준다', () {
    test('한 자리는 시 — 7 은 07:00', () {
      expect(t('7'), '07:00');
      expect(t('0'), '00:00');
    });

    test('두 자리는 시 — 19 는 19:00', () {
      expect(t('19'), '19:00');
      expect(t('07'), '07:00');
    });

    test('세 자리는 H:MM — 715 는 07:15 다 (71:5 가 아니다)', () {
      expect(t('715'), '07:15');
      expect(t('130'), '01:30');
      expect(t('959'), '09:59');
    });

    test('네 자리는 HH:MM — 1830 은 18:30', () {
      expect(t('1830'), '18:30');
      expect(t('0000'), '00:00');
      expect(t('2359'), '23:59');
    });
  });

  group('구분자나 공백을 섞어 쳐도 숫자만 본다', () {
    test('콜론·공백·점을 넣어도 같은 결과', () {
      expect(t('7:15'), '07:15');
      expect(t('7 15'), '07:15');
      expect(t('18:30'), '18:30');
      expect(t(' 1830 '), '18:30');
    });
  });

  group('읽을 수 없으면 null — 조용히 자정으로 떨어뜨리지 않는다', () {
    test('빈 값', () {
      expect(t(''), isNull);
      expect(t('   '), isNull);
      expect(t('::'), isNull);
    });

    test('없는 시각', () {
      expect(t('2570'), isNull, reason: '25시 70분');
      expect(t('24'), isNull, reason: '24시는 없다 — 자정은 0 이다');
      expect(t('999'), isNull, reason: '9시 99분');
    });

    test('다섯 자리 이상은 시각이 아니다', () {
      expect(t('12345'), isNull);
    });
  });

  group('정규화는 멱등이다 — 두 번 돌려도 같다', () {
    test('이미 HH:mm 인 값은 그대로', () {
      for (final s in ['07:15', '18:30', '00:00', '23:59']) {
        expect(t(s), s);
        expect(t(t(s)!), s);
      }
    });
  });
}
