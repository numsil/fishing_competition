import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// 조과는 낚스타 카메라 사진만 받는다. 리그를 만들거나 고칠 때 항상
/// `allow_gallery=false` 로 저장해서 구버전 참가자 화면에서도 앨범 버튼이
/// 사라지게 한다(계획 결정 13). 칼럼은 구버전이 읽으므로 남긴다.
void main() {
  final src = File(
          'lib/features/league/presentation/screens/league_create_screen.dart')
      .readAsStringSync();

  test('만들기와 고치기 모두 allowGallery: false 로 보낸다', () {
    expect(RegExp(r'allowGallery:\s*false').allMatches(src).length, 2);
  });

  test('갤러리 허용 스위치가 없다', () {
    expect(src.contains('_allowGallery'), isFalse);
    expect(src.contains('갤러리 사용'), isFalse);
  });
}
