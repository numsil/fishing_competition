import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// PNG 머리(IHDR): 가로·세로·색 형식(2 = RGB, 6 = RGBA).
({int w, int h, int colorType}) png(String path) {
  final b = File(path).readAsBytesSync();
  int be(int o) => (b[o] << 24) | (b[o + 1] << 16) | (b[o + 2] << 8) | b[o + 3];
  return (w: be(16), h: be(20), colorType: b[25]);
}

void main() {
  // 아이콘 원본은 앱 안에서 쓰지 않으므로 앱에 담기는 assets/images 밖에 둔다
  // (담으면 앱이 0.8MB 커진다).
  test('겨울 앱 아이콘은 1024 정사각형이고 투명 칸이 없다 — 앱스토어가 투명 아이콘을 거절한다', () {
    final p = png('assets/icons/app_icon_winter.png');
    expect((p.w, p.h), (1024, 1024));
    expect(p.colorType, 2);
  });

  test('겨울 가운데 버튼 그림은 원래 그림과 같은 크기다', () {
    final winter = png('assets/images/nak_icon_winter.png');
    final usual = png('assets/images/nak_icon.png');
    expect((winter.w, winter.h), (usual.w, usual.h));
  });

  test('앱 아이콘 설정이 겨울 그림을 가리킨다 — 다음 업데이트 때 app_icon.png 로 되돌린다', () {
    final pubspec = File('pubspec.yaml').readAsStringSync();
    final block = pubspec.split('flutter_launcher_icons:').last.split('\n\n').first;
    expect(block, contains('image_path: "assets/icons/app_icon_winter.png"'));
    expect(block, contains('adaptive_icon_foreground: "assets/icons/app_icon_winter.png"'));
  });
}
