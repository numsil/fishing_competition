import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fishing_competition/core/utils/winter_season.dart';
import 'package:fishing_competition/core/widgets/app_svg.dart';
import 'package:fishing_competition/features/feed/presentation/widgets/feed_brand_logo.dart';

Widget wrap() => const MaterialApp(
      home: Scaffold(
        body: Row(
          mainAxisSize: MainAxisSize.min,
          children: [FeedBrandLogo(), SizedBox(width: 24, height: 24)],
        ),
      ),
    );

/// PNG 머리(IHDR)에서 가로·세로를 읽는다.
Size pngSize(String path) {
  final b = File(path).readAsBytesSync();
  int be(int o) => (b[o] << 24) | (b[o + 1] << 16) | (b[o + 2] << 8) | b[o + 3];
  return Size(be(16).toDouble(), be(20).toDouble());
}

String? imageAsset(WidgetTester tester) {
  final images = tester.widgetList<Image>(find.descendant(
      of: find.byType(FeedBrandLogo), matching: find.byType(Image)));
  if (images.isEmpty) return null;
  return (images.single.image as AssetImage).assetName;
}

void main() {
  late DateTime Function() saved;
  setUp(() => saved = WinterSeason.debugNow);
  tearDown(() => WinterSeason.debugNow = saved);

  testWidgets('12~2월에는 글자 위에 눈이 쌓인 그림을 쓴다', (tester) async {
    WinterSeason.debugNow = () => DateTime(2027, 1, 10);
    await tester.pumpWidget(wrap());

    expect(imageAsset(tester), FeedBrandLogo.winterAsset);
    expect(find.byType(AppSvg), findsNothing);
  });

  testWidgets('그 밖의 달에는 원래 NAKSTAR 글자다', (tester) async {
    WinterSeason.debugNow = () => DateTime(2027, 6, 10);
    await tester.pumpWidget(wrap());

    expect(find.byType(AppSvg), findsOneWidget);
    expect(imageAsset(tester), isNull);
  });

  testWidgets('겨울이어도 자리 크기가 같다 — 옆의 알림 종이 밀리지 않는다', (tester) async {
    WinterSeason.debugNow = () => DateTime(2027, 6, 10);
    await tester.pumpWidget(wrap());
    final usual = tester.getSize(find.byType(FeedBrandLogo));

    WinterSeason.debugNow = () => DateTime(2027, 1, 10);
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(wrap());
    final winter = tester.getSize(find.byType(FeedBrandLogo));

    expect(usual.height, FeedBrandLogo.height);
    expect(winter.width, closeTo(usual.width, 0.5));
    expect(winter.height, usual.height);
  });

  test('겨울 그림의 비율이 코드의 크기와 맞다 — 그림을 바꾸면 숫자도 같이 바꿔야 한다', () {
    final s = pngSize(FeedBrandLogo.winterAsset);
    final drawn = FeedBrandLogo.width / (FeedBrandLogo.height + FeedBrandLogo.winterSnowTop);
    expect(s.width / s.height, closeTo(drawn, drawn * 0.01));
    // 글자 부분(눈 아래)이 3배 크기로 정확히 26pt 가 되게 만들었다.
    expect(s.height - FeedBrandLogo.winterSnowTop * 3, FeedBrandLogo.height * 3);
  });
}
