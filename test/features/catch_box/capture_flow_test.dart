import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:fishing_competition/core/router/app_router.dart';
import 'package:fishing_competition/core/services/capture_clock.dart';
import 'package:fishing_competition/core/services/catch_camera_service.dart';
import 'package:fishing_competition/core/theme/app_theme.dart';
import 'package:fishing_competition/features/catch_box/data/capture_target.dart';
import 'package:fishing_competition/features/catch_box/data/catch_box_item.dart';
import 'package:fishing_competition/features/catch_box/data/catch_box_providers.dart';
import 'package:fishing_competition/features/catch_box/data/catch_box_store.dart';
import 'package:fishing_competition/features/catch_box/data/catch_box_uploader.dart';
import 'package:fishing_competition/features/catch_box/presentation/capture_flow.dart';
import 'package:fishing_competition/features/league/data/league_model.dart';
import 'package:fishing_competition/features/league/presentation/screens/league_catch_screen.dart';

/// 1×1 PNG.
final _png = base64Decode(
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNkYPhfDwAChwGA60e6kgAAAABJRU5ErkJggg==');

class _Uploader extends Fake implements CatchBoxUploader {
  @override
  Future<UploadRunResult> run(String userId, {bool force = false}) async =>
      UploadRunResult.empty;
}

final _league = League(
  id: 'l1',
  hostId: 'h',
  title: '백곡지 리그',
  location: 'x',
  rule: '최대어',
  startTime: DateTime(2026, 12, 14, 5),
  endTime: DateTime(2026, 12, 14, 18),
  status: 'in_progress',
  createdAt: DateTime(2026, 12, 1),
);

void main() {
  late Directory base;
  late CatchBoxStore store;

  setUp(() async {
    base = await Directory.systemTemp.createTemp('capture_flow');
    store = CatchBoxStore(baseDir: () async => base);
  });

  tearDown(() async {
    if (await base.exists()) await base.delete(recursive: true);
  });

  Future<CatchBoxItem> addOne(int wall,
      {CaptureTarget target = const CaptureTarget.personal()}) async {
    final dir = await Directory('${base.path}/cam').create(recursive: true);
    final f = File('${dir.path}/p$wall.jpg')..writeAsBytesSync(_png);
    return store.add(
      userId: 'u1',
      target: target,
      photo: f,
      stamp: CaptureStamp(monoMs: 1000, wallMs: wall),
      aspectRatio: 1,
    );
  }

  Future<Map<String, CatchBoxItem>> saved() async =>
      {for (final i in await store.list('u1')) i.id: i};

  group('retargetShots', () {
    test('입력 전 사진만 새 대상으로 옮기고, 이미 넣은 것은 그대로 둔다', () async {
      final a = await addOne(1);
      final b = await addOne(2);
      await store.put(b.copyWith(status: CatchBoxStatus.queued, length: 30));

      final out =
          await retargetShots(store, [a, b], CaptureTarget.league(_league));

      final s = await saved();
      expect(s[a.id]!.kind, CatchKind.league);
      expect(s[a.id]!.leagueId, 'l1');
      expect(s[a.id]!.leagueTitle, '백곡지 리그');
      expect(s[b.id]!.kind, CatchKind.personal);
      expect(s[b.id]!.status, CatchBoxStatus.queued);
      expect(s[b.id]!.length, 30);
      expect(out.map((i) => i.id), [a.id, b.id]);
      expect(out.first.leagueId, 'l1');
    });

    test('리그로 옮겨도 찍은 곳 좌표는 그대로 둔다 (2026-12-25)', () async {
      final a = await addOne(1);
      await store.put(a.copyWith(lat: 36.1, lng: 127.2));

      await retargetShots(store, [a], CaptureTarget.league(_league));

      final s = (await saved())[a.id]!;
      expect(s.kind, CatchKind.league);
      expect(s.lat, 36.1);
      expect(s.lng, 127.2);
    });

    test('그 사이 지워진 사진은 되살리지 않고 목록에서 뺀다', () async {
      final a = await addOne(1);
      final b = await addOne(2);
      await store.remove(a);

      final out =
          await retargetShots(store, [a, b], CaptureTarget.league(_league));

      expect(out.map((i) => i.id), [b.id]);
      expect((await saved()).keys, [b.id]);
    });
  });

  group('attachCaptureLocation', () {
    test('리그 조과 사진에도 좌표를 붙인다 (2026-12-25)', () async {
      final a = await addOne(1);
      await store.put(a.retarget(CaptureTarget.league(_league)));

      await attachCaptureLocation(
          store, a, () async => (lat: 36.1, lng: 127.2));

      final s = (await saved())[a.id]!;
      expect(s.kind, CatchKind.league);
      expect(s.lat, 36.1);
      expect(s.lng, 127.2);
    });

    test('개인 기록 사진에 좌표를 붙인다', () async {
      final a = await addOne(1);

      await attachCaptureLocation(
          store, a, () async => (lat: 36.1, lng: 127.2));

      final s = (await saved())[a.id]!;
      expect(s.lat, 36.1);
      expect(s.lng, 127.2);
    });

    test('좌표가 늦게 와도 그 사이 바뀐 내용을 덮지 않는다', () async {
      final b = await addOne(2);
      // b 는 입력을 마쳐 좌표가 이미 있다.
      await store.put(b.copyWith(
          lat: 1.0, lng: 2.0, length: 30, status: CatchBoxStatus.queued));

      await attachCaptureLocation(
          store, b, () async => (lat: 36.1, lng: 127.2));

      final s = await saved();
      expect(s[b.id]!.lat, 1.0);
      expect(s[b.id]!.length, 30);
      expect(s[b.id]!.status, CatchBoxStatus.queued);
    });

    test('올리는 중인 사진에는 붙이지 않는다', () async {
      final a = await addOne(1);
      await store.put(a.copyWith(status: CatchBoxStatus.uploading));

      await attachCaptureLocation(
          store, a, () async => (lat: 36.1, lng: 127.2));

      expect((await saved())[a.id]!.lat, isNull);
    });

    test('좌표를 잡는 사이 지워졌으면 되살리지 않는다', () async {
      final a = await addOne(1);

      await attachCaptureLocation(store, a, () async {
        await store.remove(a);
        return (lat: 36.1, lng: 127.2);
      });

      expect(await saved(), isEmpty);
    });

    test('위치를 못 잡으면 그대로 둔다', () async {
      final a = await addOne(1);

      await attachCaptureLocation(store, a, () async => null);

      expect((await saved())[a.id]!.lat, isNull);
    });
  });

  group('openCatchInput', () {
    late BuildContext home;

    Future<void> pumpApp(WidgetTester tester) async {
      await tester.binding.setSurfaceSize(const Size(420, 1400));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final router = GoRouter(routes: [
        GoRoute(
          path: '/',
          builder: (_, __) => Scaffold(body: Builder(builder: (c) {
            home = c;
            return const Text('HOME');
          })),
        ),
        GoRoute(
          path: AppRoutes.personalCatch,
          builder: (_, s) => Text('ONE:${(s.extra as CatchBoxItem).id}'),
        ),
        GoRoute(
          path: AppRoutes.personalCatchBatch,
          builder: (_, s) => Text(
              'MANY:${(s.extra as List<CatchBoxItem>).map((i) => i.id).join(',')}'),
        ),
      ]);
      await tester.pumpWidget(ProviderScope(
        overrides: [
          catchBoxStoreProvider.overrideWithValue(store),
          catchBoxUploaderProvider.overrideWithValue(_Uploader()),
        ],
        child: MaterialApp.router(
          theme: AppTheme.darkTheme,
          routerConfig: router,
        ),
      ));
      await tester.pump();
    }

    Future<void> step(WidgetTester tester) async {
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));
    }

    testWidgets('개인 기록 1장은 개인 입력 화면을 연다', (tester) async {
      final a = (await tester.runAsync(() => addOne(1)))!;
      await pumpApp(tester);

      unawaited(openCatchInput(home, [a]));
      await step(tester);

      expect(find.text('ONE:${a.id}'), findsOneWidget);
    });

    testWidgets('개인 기록 여러 장은 묶음 입력 화면을 연다', (tester) async {
      final a = (await tester.runAsync(() => addOne(1)))!;
      final b = (await tester.runAsync(() => addOne(2)))!;
      await pumpApp(tester);

      unawaited(openCatchInput(home, [a, b]));
      await step(tester);

      expect(find.text('MANY:${a.id},${b.id}'), findsOneWidget);
    });

    testWidgets('리그는 한 장씩 차례로 열고, 등록하면 다음 장을 연다', (tester) async {
      final t = CaptureTarget.league(_league);
      final a = (await tester.runAsync(() => addOne(1, target: t)))!;
      final b = (await tester.runAsync(() => addOne(2, target: t)))!;
      await pumpApp(tester);

      unawaited(openCatchInput(home, [a, b]));
      await step(tester);
      expect(tester.widget<LeagueCatchScreen>(find.byType(LeagueCatchScreen)).item.id,
          a.id);

      Navigator.of(tester.element(find.byType(LeagueCatchScreen))).pop(true);
      await step(tester);
      expect(tester.widget<LeagueCatchScreen>(find.byType(LeagueCatchScreen)).item.id,
          b.id);
    });

    testWidgets('리그 입력 화면을 그냥 닫으면 거기서 멈춘다', (tester) async {
      final t = CaptureTarget.league(_league);
      final a = (await tester.runAsync(() => addOne(1, target: t)))!;
      final b = (await tester.runAsync(() => addOne(2, target: t)))!;
      await pumpApp(tester);

      unawaited(openCatchInput(home, [a, b]));
      await step(tester);
      Navigator.of(tester.element(find.byType(LeagueCatchScreen))).pop();
      await step(tester);

      expect(find.byType(LeagueCatchScreen), findsNothing);
      expect(find.text('HOME'), findsOneWidget);
    });
  });

  // 2026-12-16: 저장 공간이 빠듯하면 이유를 말하고, 비율은 넣은 뒤에 잰다.
  group('보관함에 넣기', () {
    test('catchBoxAddErrorText: 저장 공간 부족이면 이유와 할 일을 말한다', () {
      expect(
        catchBoxAddErrorText(const FileSystemException(
            'x', 'p', OSError('No space left on device', 28))),
        '저장 공간이 부족해서 사진을 넣지 못했어요. 폰 저장 공간을 비워 주세요.',
      );
      expect(catchBoxAddErrorText(const FileSystemException('x')),
          '사진을 보관함에 넣지 못했어요.');
    });

    test('attachAspectRatio: 보관함에 넣은 사진의 비율을 재서 적는다', () async {
      final item = await addOne(1);
      await store.put(item.copyWith(aspectRatio: null));
      final measured = <String>[];

      final out = await attachAspectRatio(store, item, measure: (f) async {
        measured.add(f.path);
        return 0.8;
      });

      expect(measured, [(await store.photoOf(item)).path]);
      expect(out.aspectRatio, 0.8);
      expect((await saved())[item.id]!.aspectRatio, 0.8);
    });

    test('attachAspectRatio: 못 재면 그대로 둔다', () async {
      final item = await addOne(1);

      final out = await attachAspectRatio(store, item,
          measure: (_) async => throw const FormatException('깨진 사진'));

      expect(out, item);
      expect((await saved())[item.id], item);
    });
  });
}
