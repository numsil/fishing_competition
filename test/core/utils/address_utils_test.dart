import 'package:flutter_test/flutter_test.dart';
import 'package:fishing_competition/core/utils/address_utils.dart';

void main() {
  group('dedupeAddress', () {
    test('연이어 같은 말은 한 번만 남긴다', () {
      expect(dedupeAddress('서울특별시 서울특별시 강남구'), '서울특별시 강남구');
    });

    test('떨어져 있으면 지우지 않는다', () {
      expect(dedupeAddress('충북 진천군 진천읍 충북로'), '충북 진천군 진천읍 충북로');
    });
  });

  group('catchPlaceText', () {
    test('주소 글자가 있으면 그것을 (겹친 말은 정리해서)', () {
      expect(catchPlaceText('충북 충북 진천군', 36.9, 127.4), '충북 진천군');
    });

    test('주소가 없으면 좌표 숫자 (주소 서버가 안 될 때)', () {
      expect(catchPlaceText(null, 36.9, 127.4), '36.90000, 127.40000');
    });

    test('사용자가 주소를 지웠어도(빈 값) 좌표는 보여 준다', () {
      expect(catchPlaceText('  ', 36.9, 127.4), '36.90000, 127.40000');
    });

    test('둘 다 없으면 아무것도 없다', () {
      expect(catchPlaceText(null, null, null), isNull);
      expect(catchPlaceText(null, 36.9, null), isNull);
    });
  });
}
