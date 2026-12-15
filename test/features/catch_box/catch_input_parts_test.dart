import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fishing_competition/core/services/capture_clock.dart';
import 'package:fishing_competition/core/theme/app_theme.dart';
import 'package:fishing_competition/core/widgets/app_icon_button.dart';
import 'package:fishing_competition/features/catch_box/data/capture_target.dart';
import 'package:fishing_competition/features/catch_box/data/catch_box_item.dart';
import 'package:fishing_competition/features/catch_box/data/catch_box_providers.dart';
import 'package:fishing_competition/features/catch_box/data/catch_box_store.dart';
import 'package:fishing_competition/features/catch_box/presentation/widgets/catch_input_parts.dart';
import 'package:fishing_competition/features/catch_box/presentation/widgets/catch_photo_zoom.dart';

final _png = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNkYPhfDwAChwGA60e6kgAAAABJRU5ErkJggg==',
);

void main() {
  late Directory base;
  late CatchBoxStore store;

  setUp(() async {
    base = await Directory.systemTemp.createTemp('catch_parts');
    store = CatchBoxStore(baseDir: () async => base);
  });

  tearDown(() async {
    if (await base.exists()) await base.delete(recursive: true);
  });

  Future<CatchBoxItem> shot(WidgetTester tester) async {
    final item = await tester.runAsync(() async {
      final dir = await Directory('${base.path}/cam').create(recursive: true);
      final f = File('${dir.path}/p.jpg')..writeAsBytesSync(_png);
      return store.add(
        userId: 'u1',
        target: const CaptureTarget.personal(),
        photo: f,
        stamp: const CaptureStamp(monoMs: 1000, wallMs: 1),
        aspectRatio: 4 / 3,
      );
    });
    return item!;
  }

  /// 입력 화면처럼 끌리는 목록 안에 사진을 둔다.
  Future<void> pumpPhoto(
    WidgetTester tester,
    CatchBoxItem item,
    TextEditingController ctrl,
  ) async {
    tester.view.physicalSize = const Size(430, 932) * 3;
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [catchBoxStoreProvider.overrideWithValue(store)],
        child: MaterialApp(
          theme: AppTheme.darkTheme,
          home: Scaffold(
            body: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                CatchInputPhoto(item: item, controller: ctrl),
                const SizedBox(height: 1200),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> step(WidgetTester tester) async {
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
  }

  final photo = find.byKey(const Key('catch-photo'));

  testWidgets('사진을 누르면 확대 화면이 1배로 열린다', (tester) async {
    final ctrl = TextEditingController();
    addTearDown(ctrl.dispose);
    await pumpPhoto(tester, await shot(tester), ctrl);

    await tester.tap(photo);
    await step(tester);

    final zoom = tester.widget<CatchPhotoZoomScreen>(
      find.byType(CatchPhotoZoomScreen),
    );
    expect(zoom.scale, 1);
    expect(zoom.focus, isNull);
    expect(zoom.controllers.single, same(ctrl));
  });

  testWidgets('두 손가락으로 벌리면 벌린 자리가 커진 채로 열린다', (tester) async {
    final ctrl = TextEditingController();
    addTearDown(ctrl.dispose);
    await pumpPhoto(tester, await shot(tester), ctrl);

    final center = tester.getCenter(photo);
    final a = await tester.startGesture(center - const Offset(20, 0));
    final b = await tester.startGesture(center + const Offset(20, 0));
    await tester.pump();
    for (var i = 0; i < 5; i++) {
      await a.moveBy(const Offset(-8, 0));
      await b.moveBy(const Offset(8, 0));
      await tester.pump();
    }
    await a.up();
    await b.up();
    await step(tester);

    expect(
      find.byType(CatchPhotoZoomScreen),
      findsOneWidget,
      reason: '여러 번 열리지 않고 하나만',
    );
    final zoom = tester.widget<CatchPhotoZoomScreen>(
      find.byType(CatchPhotoZoomScreen),
    );
    expect(zoom.scale, catchZoomStep);
    // 손가락 움직임은 한 손가락씩 들어온다. 열리는 순간 두 손가락 가운데가
    // 반 걸음(4px) 비켜 있을 수 있다.
    expect(zoom.focus!.dx, closeTo(0.5, 0.02));
    expect(zoom.focus!.dy, closeTo(0.5, 0.02));
  });

  testWidgets('목록 안에서 위아래로 벌려도 목록이 가져가지 않고 열린다', (tester) async {
    final ctrl = TextEditingController();
    addTearDown(ctrl.dispose);
    await pumpPhoto(tester, await shot(tester), ctrl);

    // 목록도 위아래 끌기를 받으므로 벌리기와 겹치는 가장 나쁜 방향이다.
    final center = tester.getCenter(photo);
    final a = await tester.startGesture(center - const Offset(0, 20));
    final b = await tester.startGesture(center + const Offset(0, 20));
    await tester.pump();
    for (var i = 0; i < 5; i++) {
      await a.moveBy(const Offset(0, -8));
      await b.moveBy(const Offset(0, 8));
      await tester.pump();
    }
    await a.up();
    await b.up();
    await step(tester);

    // 열렸다면 목록은 끌기 경쟁에서 진 것이다(둘 중 하나만 이긴다).
    expect(find.byType(CatchPhotoZoomScreen), findsOneWidget);
    final zoom = tester.widget<CatchPhotoZoomScreen>(
      find.byType(CatchPhotoZoomScreen),
    );
    expect(zoom.scale, catchZoomStep);
    expect(zoom.focus!.dy, closeTo(0.5, 0.02));
  });

  testWidgets('목록 안에서 한 손가락으로 끌면 열리지 않는다', (tester) async {
    final ctrl = TextEditingController();
    addTearDown(ctrl.dispose);
    await pumpPhoto(tester, await shot(tester), ctrl);

    final before = tester.getTopLeft(photo).dy;
    await tester.drag(photo, const Offset(0, -200));
    await step(tester);

    expect(find.byType(CatchPhotoZoomScreen), findsNothing);
    expect(tester.getTopLeft(photo).dy, lessThan(before), reason: '목록은 끌린다');
  });

  testWidgets('사진 아래 줄에 찍은 시각과 누르면 크게 보인다는 안내가 있다', (tester) async {
    final ctrl = TextEditingController();
    addTearDown(ctrl.dispose);
    final item = await shot(tester);
    await pumpPhoto(tester, item, ctrl);

    expect(find.text('${catchShotTime(item)} 촬영 · 누르면 크게 보여요'), findsOneWidget);
  });

  testWidgets('라벨 옆 선택 표시, 런커 안내 문구', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.darkTheme,
        home: const Scaffold(
          body: Column(
            children: [
              CatchInputLabel('장소', note: '선택'),
              CatchLunkerHint(),
            ],
          ),
        ),
      ),
    );

    expect(find.text('장소'), findsOneWidget);
    expect(find.text('선택'), findsOneWidget);
    expect(find.text('50cm 이상이면 런커 배지를 받아요'), findsOneWidget);
  });

  testWidgets('장소 칸 버튼: 가져오는 중이면 작은 원, 아니면 현재 위치 버튼', (tester) async {
    var taps = 0;
    Future<void> pump(bool fetching) => tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.darkTheme,
        home: Scaffold(
          body: CatchLocateButton(fetching: fetching, onTap: () => taps++),
        ),
      ),
    );
    final locate = find.byWidgetPredicate(
      (w) => w is AppIconButton && w.semanticLabel == '현재 위치',
    );

    await pump(false);
    expect(find.byType(CircularProgressIndicator), findsNothing);
    await tester.tap(locate);
    await tester.pump(const Duration(milliseconds: 300)); // 눌림 효과가 풀릴 때까지
    expect(taps, 1);

    await pump(true);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(locate, findsNothing);
  });
}
