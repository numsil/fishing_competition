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

Future<ui.Image> _black(int w, int h) async {
  final recorder = ui.PictureRecorder();
  Canvas(recorder).drawRect(Rect.fromLTWH(0, 0, w.toDouble(), h.toDouble()),
      Paint()..color = const Color(0xFF000000));
  return recorder.endRecording().toImage(w, h);
}

/// 사진 아래쪽 절반에서 초록(인증 표시 바탕) 픽셀의 가장 왼쪽·오른쪽 x.
Future<(int, int)?> _pillSpan(ui.Image image) async {
  final px = await _rgba(image);
  final w = image.width;
  int? left, right;
  for (var y = image.height ~/ 2; y < image.height; y++) {
    for (var x = 0; x < w; x++) {
      final i = (y * w + x) * 4;
      final r = px.getUint8(i), g = px.getUint8(i + 1), b = px.getUint8(i + 2);
      if (r < 60 && g > 200 && b > 90 && b < 180) {
        if (left == null || x < left) left = x;
        if (right == null || x > right) right = x;
      }
    }
  }
  return left == null ? null : (left, right!);
}

/// [rect] 안에서 흰 글자처럼 밝은 픽셀 수.
Future<int> _brightIn(ui.Image image, Rect rect) async {
  final px = await _rgba(image);
  final w = image.width;
  var n = 0;
  for (var y = rect.top.ceil(); y < rect.bottom.floor(); y++) {
    for (var x = rect.left.ceil(); x < rect.right.floor(); x++) {
      final i = (y * w + x) * 4;
      if (px.getUint8(i) > 200 &&
          px.getUint8(i + 1) > 200 &&
          px.getUint8(i + 2) > 200) {
        n++;
      }
    }
  }
  return n;
}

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

  // 2026-12-21 사용자 결정: 잡은 사람의 @고유 이름을 가운데 위 줄,
  // 인증 표시 앞에 둔다. 아래 줄(리그 · 일시)에 이어 붙이면 리그 이름이
  // 잘리기 쉬워서다.
  group('고유 이름', () {
    const w = 1000, h = 750;
    final l = WatermarkLayout.forWidth(w.toDouble());
    // 아래 줄 글자의 윗변. 이름은 이보다 위에 그려져야 한다.
    final metaTop = h - l.padBottom - l.metaSize;
    // 가운데 칸의 위쪽만 본다 — 오른쪽 로고·주소와 아래 줄은 뺀다.
    final upperMiddle = Rect.fromLTRB(0, h / 2, 600, metaTop - 3);

    WatermarkSpec spec({bool verified = false, String? account}) =>
        WatermarkSpec(
          number: null,
          unit: null,
          verified: verified,
          meta: '백곡지 리그 · 2026.12.14 06:32',
          account: account,
        );

    testWidgets('인증 표시가 없으면 그 자리(아래 줄 위)에 이름을 그린다',
        (tester) async {
      await tester.runAsync(() async {
        final without = await drawCatchWatermark(await _black(w, h), spec());
        final named = await drawCatchWatermark(
            await _black(w, h), spec(account: '@배스왕'));
        expect(await _brightIn(without, upperMiddle), 0);
        expect(await _brightIn(named, upperMiddle), greaterThan(0));
      });
    });

    testWidgets('이름이 있으면 인증 표시는 이름 뒤로 간다', (tester) async {
      await tester.runAsync(() async {
        final alone = await _pillSpan(
            await drawCatchWatermark(await _black(w, h), spec(verified: true)));
        final after = await _pillSpan(await drawCatchWatermark(
            await _black(w, h), spec(verified: true, account: '@배스왕')));
        expect(alone, isNotNull);
        expect(after, isNotNull);
        expect(after!.$1, greaterThan(alone!.$1));
        // 폭은 그대로. 자리가 소수점이면 가장자리가 흐려져 1픽셀 오갈 수 있다.
        expect(after.$2 - after.$1, closeTo(alone.$2 - alone.$1, 1));
      });
    });

    testWidgets('이름이 길어도 인증 표시는 잘리지 않는다 — 이름을 줄인다',
        (tester) async {
      await tester.runAsync(() async {
        final aloneImage =
            await drawCatchWatermark(await _black(w, h), spec(verified: true));
        final longImage = await drawCatchWatermark(
            await _black(w, h), spec(verified: true, account: '@${'가' * 20}'));
        final alone = await _pillSpan(aloneImage);
        final long = await _pillSpan(longImage);
        expect(long!.$2 - long.$1, closeTo(alone!.$2 - alone.$1, 1));

        // 로고 자리는 그대로 — 이름도 알약도 넘쳐 들어가지 않는다.
        final a = await _rgba(aloneImage), b = await _rgba(longImage);
        final logoLeft = (w - l.padSide - l.logoWidth).floor();
        for (var y = h ~/ 2; y < h; y++) {
          for (var x = logoLeft; x < w; x++) {
            final i = (y * w + x) * 4;
            if (a.getUint32(i) != b.getUint32(i)) {
              fail('로고 자리가 바뀜: x $x, y $y');
            }
          }
        }
      });
    });

    testWidgets('이름을 넣어도 띠 높이는 그대로', (tester) async {
      await tester.runAsync(() async {
        // 글자가 없는 왼쪽 끝 세로줄을 견준다. 띠가 높아지면 어두워지기
        // 시작하는 자리가 달라진다.
        for (final verified in [false, true]) {
          final a = await _rgba(await drawCatchWatermark(
              await _white(w, h), spec(verified: verified)));
          final b = await _rgba(await drawCatchWatermark(
              await _white(w, h), spec(verified: verified, account: '@배스왕')));
          for (var y = 0; y < h; y++) {
            expect(b.getUint8((y * w + 2) * 4), a.getUint8((y * w + 2) * 4),
                reason: '인증 $verified, y $y');
          }
        }
      });
    });
  });
}
