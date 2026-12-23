import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fishing_competition/core/services/capture_clock.dart';
import 'package:fishing_competition/core/theme/app_theme.dart';
import 'package:fishing_competition/core/widgets/app_button.dart';
import 'package:fishing_competition/core/widgets/app_icon_button.dart';
import 'package:fishing_competition/features/catch_box/data/capture_target.dart';
import 'package:fishing_competition/features/catch_box/data/catch_box_item.dart';
import 'package:fishing_competition/features/catch_box/data/catch_box_providers.dart';
import 'package:fishing_competition/features/catch_box/data/catch_box_store.dart';
import 'package:fishing_competition/features/catch_box/presentation/widgets/catch_photo_zoom.dart';
import 'package:fishing_competition/features/league/data/league_model.dart';

final _png = base64Decode(
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNkYPhfDwAChwGA60e6kgAAAABJRU5ErkJggg==');

League _league({String rule = '최대어'}) => League(
      id: 'l1',
      hostId: 'h',
      title: '백곡지 리그',
      location: 'x',
      rule: rule,
      startTime: DateTime(2026, 12, 14, 5),
      endTime: DateTime(2026, 12, 14, 18),
      status: 'in_progress',
      createdAt: DateTime(2026, 12, 1),
    );

const _hint = '두 손가락으로 벌리거나 두 번 누르면 커져요';
const _screen = Size(430, 932);

void main() {
  group('사진 위 지점 계산', () {
    test('coverPointToPhoto: 2:1 사진을 400×300 칸에 잘라 보이면 가운데는 (0.5,0.5), 왼쪽 끝은 (1/6,0.5)',
        () {
      const box = Size(400, 300);
      expect(coverPointToPhoto(const Offset(200, 150), box, 2),
          const Offset(0.5, 0.5));
      final left = coverPointToPhoto(const Offset(0, 150), box, 2);
      expect(left.dx, closeTo(1 / 6, 1e-9));
      expect(left.dy, closeTo(0.5, 1e-9));
    });

    test('zoomOnPhotoPoint: 가운데를 2배로 키우면 그 점이 anchor 로 간다', () {
      const anchor = Offset(215, 391.44);
      final m = zoomOnPhotoPoint(
        point: const Offset(0.5, 0.5),
        viewport: _screen,
        aspect: 4 / 3,
        scale: 2,
        anchor: anchor,
      );
      // 4:3 사진은 폭 430, 높이 322.5 로 세로 가운데(위 304.75)에 놓인다.
      final moved = MatrixUtils.transformPoint(m, const Offset(215, 466));
      expect(moved.dx, closeTo(anchor.dx, 1e-6));
      expect(moved.dy, closeTo(anchor.dy, 1e-6));
      expect(m.getMaxScaleOnAxis(), closeTo(2, 1e-9));
    });

    test('zoomOnPhotoPoint: 모서리 점은 가장자리를 넘지 않게 잘린다', () {
      final m = zoomOnPhotoPoint(
        point: Offset.zero,
        viewport: _screen,
        aspect: 4 / 3,
        scale: 2,
        anchor: const Offset(215, 391.44),
      );
      final t = m.getTranslation();
      expect(t.x, 0, reason: '왼쪽에 빈 곳이 생기면 안 된다');
      expect(t.y, inInclusiveRange(-_screen.height, 0));
    });
  });

  late Directory base;
  late CatchBoxStore store;

  setUp(() async {
    base = await Directory.systemTemp.createTemp('catch_zoom');
    store = CatchBoxStore(baseDir: () async => base);
  });

  tearDown(() async {
    if (await base.exists()) await base.delete(recursive: true);
  });

  Future<CatchBoxItem> shot(WidgetTester tester, CaptureTarget target,
      {int wall = 1}) async {
    final item = await tester.runAsync(() async {
      final dir = await Directory('${base.path}/cam').create(recursive: true);
      final f = File('${dir.path}/p$wall.jpg')..writeAsBytesSync(_png);
      return store.add(
        userId: 'u1',
        target: target,
        photo: f,
        stamp: CaptureStamp(monoMs: 1000, wallMs: wall),
        aspectRatio: 4 / 3,
      );
    });
    return item!;
  }

  /// 바탕 화면을 띄우고 '열기'를 눌러 확대 화면을 연다. [keyboard] 만큼
  /// 키보드가 올라와 있는 것으로 한다.
  Future<void> open(
    WidgetTester tester,
    Future<void> Function(BuildContext context) show, {
    double keyboard = 0,
  }) async {
    tester.view.physicalSize = _screen * 3;
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(ProviderScope(
      overrides: [catchBoxStoreProvider.overrideWithValue(store)],
      child: MaterialApp(
        theme: AppTheme.darkTheme,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(viewInsets: EdgeInsets.only(bottom: keyboard)),
          child: child!,
        ),
        home: Builder(
          builder: (c) => Scaffold(
            body: Center(
              child: AppButton(label: '열기', onPressed: () => show(c)),
            ),
          ),
        ),
      ),
    ));
    await tester.tap(find.text('열기'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
  }

  Finder zoomField() => find.descendant(
      of: find.byType(CatchPhotoZoomScreen), matching: find.byType(TextField));

  Future<void> step(WidgetTester tester) async {
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
  }

  testWidgets('한 장: 적은 값이 넘겨준 칸에 그대로 들어가고 확인을 누르면 닫힌다',
      (tester) async {
    final item = await shot(tester, const CaptureTarget.personal());
    final ctrl = TextEditingController();
    addTearDown(ctrl.dispose);
    await open(tester,
        (c) => openCatchPhotoZoom(c, items: [item], controllers: [ctrl]));

    expect(find.byType(CatchPhotoZoomScreen), findsOneWidget);
    expect(find.text('1/1'), findsNothing);
    expect(find.text('다음'), findsNothing);

    await tester.enterText(zoomField(), '44.5');
    expect(ctrl.text, '44.5');

    await tester.tap(find.text('확인'));
    await step(tester);
    expect(find.byType(CatchPhotoZoomScreen), findsNothing);
    expect(ctrl.text, '44.5');
  });

  testWidgets('X 로 닫아도 적은 값이 남는다', (tester) async {
    final item = await shot(tester, const CaptureTarget.personal());
    final ctrl = TextEditingController();
    addTearDown(ctrl.dispose);
    await open(tester,
        (c) => openCatchPhotoZoom(c, items: [item], controllers: [ctrl]));

    await tester.enterText(zoomField(), '40');
    await tester.tap(find.byWidgetPredicate(
        (w) => w is AppIconButton && w.semanticLabel == '닫기'));
    await step(tester);

    expect(find.byType(CatchPhotoZoomScreen), findsNothing);
    expect(ctrl.text, '40');
  });

  testWidgets('여러 장: 1/3 에서 다음을 누르면 2/3, 칸이 다음 사진 값으로 바뀌고 마지막엔 확인',
      (tester) async {
    final items = [
      await shot(tester, const CaptureTarget.personal(), wall: 1),
      await shot(tester, const CaptureTarget.personal(), wall: 2),
      await shot(tester, const CaptureTarget.personal(), wall: 3),
    ];
    final ctrls = [for (final _ in items) TextEditingController()];
    addTearDown(() {
      for (final c in ctrls) {
        c.dispose();
      }
    });
    await open(tester,
        (c) => openCatchPhotoZoom(c, items: items, controllers: ctrls));

    expect(find.text('1/3'), findsOneWidget);
    await tester.enterText(zoomField(), '40');
    await tester.tap(find.text('다음'));
    await step(tester);

    expect(find.text('2/3'), findsOneWidget);
    expect(tester.widget<TextField>(zoomField()).controller!.text, '');
    await tester.enterText(zoomField(), '41');
    expect([ctrls[0].text, ctrls[1].text], ['40', '41']);

    await tester.tap(find.text('다음'));
    await step(tester);
    expect(find.text('3/3'), findsOneWidget);
    expect(find.text('다음'), findsNothing);
    expect(find.text('확인'), findsOneWidget);
  });

  testWidgets('무게 리그면 단위가 g, 안내 글씨가 무게', (tester) async {
    final item =
        await shot(tester, CaptureTarget.league(_league(rule: '무게')));
    final ctrl = TextEditingController();
    addTearDown(ctrl.dispose);
    await open(tester,
        (c) => openCatchPhotoZoom(c, items: [item], controllers: [ctrl]));

    expect(find.text('g'), findsOneWidget);
    expect(tester.widget<TextField>(zoomField()).decoration!.hintText, '무게');
  });

  testWidgets('scale 2.5 로 열면 처음부터 커져 있고 안내 글씨가 숨는다', (tester) async {
    final item = await shot(tester, const CaptureTarget.personal());
    final ctrl = TextEditingController();
    addTearDown(ctrl.dispose);
    await open(
        tester,
        (c) => openCatchPhotoZoom(c,
            items: [item],
            controllers: [ctrl],
            focus: const Offset(0.8, 0.5),
            scale: 2.5));

    final viewer = tester.widget<InteractiveViewer>(find.byType(InteractiveViewer));
    expect(viewer.transformationController!.value.getMaxScaleOnAxis(),
        closeTo(2.5, 1e-9));
    expect(find.text(_hint), findsNothing);
  });

  testWidgets('1배로 열면 안내 글씨가 보인다', (tester) async {
    final item = await shot(tester, const CaptureTarget.personal());
    final ctrl = TextEditingController();
    addTearDown(ctrl.dispose);
    await open(tester,
        (c) => openCatchPhotoZoom(c, items: [item], controllers: [ctrl]));

    expect(find.text(_hint), findsOneWidget);
  });

  testWidgets('키보드가 올라오면 아래 판만 키보드 위로 가고 사진 자리는 그대로',
      (tester) async {
    final item = await shot(tester, const CaptureTarget.personal());
    final ctrl = TextEditingController();
    addTearDown(ctrl.dispose);
    await open(tester,
        (c) => openCatchPhotoZoom(c, items: [item], controllers: [ctrl]),
        keyboard: 300);

    expect(tester.getRect(zoomField()).bottom,
        lessThanOrEqualTo(_screen.height - 300));
    expect(tester.getRect(find.byType(InteractiveViewer)),
        Offset.zero & _screen);
  });
}
