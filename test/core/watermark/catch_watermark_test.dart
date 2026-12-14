import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fishing_competition/core/watermark/catch_watermark.dart';
import 'package:fishing_competition/core/watermark/watermark_spec.dart';

Future<ui.Image> _white(int w, int h) async {
  final recorder = ui.PictureRecorder();
  Canvas(recorder).drawRect(Rect.fromLTWH(0, 0, w.toDouble(), h.toDouble()),
      Paint()..color = const Color(0xFFFFFFFF));
  return recorder.endRecording().toImage(w, h);
}

Future<ByteData> _rgba(ui.Image image) async =>
    (await image.toByteData(format: ui.ImageByteFormat.rawRgba))!;

void main() {
  const verified = WatermarkSpec(
    number: '48.5',
    unit: 'cm',
    verified: true,
    meta: 'T백곡지 · 2026.12.14 06:32',
  );

  testWidgets('그리면 크기는 그대로, 위쪽은 그대로, 아래 가장자리는 어두워진다',
      (tester) async {
    await tester.runAsync(() async {
      final out = await drawCatchWatermark(await _white(400, 300), verified);
      expect(out.width, 400);
      expect(out.height, 300);

      final px = await _rgba(out);
      int at(int x, int y, int c) => px.getUint8((y * 400 + x) * 4 + c);
      expect([at(200, 10, 0), at(200, 10, 1), at(200, 10, 2)], [255, 255, 255]);
      expect(at(2, 298, 0), lessThan(100));
    });
  });

  testWidgets('숫자·인증이 없어도 그린다', (tester) async {
    await tester.runAsync(() async {
      final out = await drawCatchWatermark(
        await _white(400, 300),
        const WatermarkSpec(
            number: null,
            unit: null,
            verified: false,
            meta: '개인 기록 · 2026.12.14 06:32'),
      );
      expect(out.width, 400);
      final px = await _rgba(out);
      expect(px.getUint8((298 * 400 + 2) * 4), lessThan(100));
    });
  });
}
