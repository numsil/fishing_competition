import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:fishing_competition/core/services/capture_clock.dart';
import 'package:fishing_competition/core/services/catch_camera_service.dart';
import 'package:fishing_competition/core/theme/app_theme.dart';
import 'package:fishing_competition/core/widgets/app_icon_button.dart';
import 'package:fishing_competition/core/widgets/empty_state.dart';
import 'package:fishing_competition/features/catch_box/data/capture_target.dart';
import 'package:fishing_competition/features/catch_box/data/catch_box_item.dart';
import 'package:fishing_competition/features/catch_box/data/catch_box_providers.dart';
import 'package:fishing_competition/features/catch_box/data/catch_box_store.dart';
import 'package:fishing_competition/features/catch_box/data/catch_box_uploader.dart';
import 'package:fishing_competition/features/catch_box/data/catch_submit_repository.dart';
import 'package:fishing_competition/features/catch_box/data/gallery_copy.dart';
import 'package:fishing_competition/features/catch_box/presentation/catch_box_screen.dart';
import 'package:fishing_competition/features/league/data/league_model.dart';

final _png = base64Decode(
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNkYPhfDwAChwGA60e6kgAAAABJRU5ErkJggg==');

class _Uploader extends Fake implements CatchBoxUploader {
  final forces = <bool>[];
  @override
  Future<UploadRunResult> run(String userId, {bool force = false}) async {
    forces.add(force);
    return UploadRunResult.empty;
  }
}

class _Api extends Fake implements CatchSubmitApi {
  @override
  Future<bool> isCaptureSaved(String captureId) async => false;
  @override
  Future<void> discardPhoto(String imageUrl) async {}
}

League _league(String id, String title) => League(
      id: id,
      hostId: 'h',
      title: title,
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
  late _Uploader uploader;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    base = await Directory.systemTemp.createTemp('catch_box_screen');
    store = CatchBoxStore(baseDir: () async => base);
    uploader = _Uploader();
  });

  tearDown(() async {
    if (await base.exists()) await base.delete(recursive: true);
  });

  /// 보관함에 실제로 넣고(저장소 temp 폴더), 상태를 바꿔 적는다.
  Future<CatchBoxItem> put(
    WidgetTester tester, {
    CaptureTarget target = const CaptureTarget.personal(),
    CatchBoxStatus status = CatchBoxStatus.queued,
    CatchRejectReason? reason,
    int wall = 1,
  }) async {
    final item = await tester.runAsync(() async {
      final dir = await Directory('${base.path}/cam').create(recursive: true);
      final f = File('${dir.path}/p$wall.jpg')..writeAsBytesSync(_png);
      final added = await store.add(
        userId: 'u1',
        target: target,
        photo: f,
        stamp: CaptureStamp(monoMs: 1000, wallMs: wall),
      );
      final it = added.copyWith(status: status, rejectReason: reason);
      await store.put(it);
      return it;
    });
    return item!;
  }

  /// 보관함 파일이 [done] 상태가 될 때까지(실제 입출력) 기다린다. 전체
  /// 테스트를 함께 돌리면 입출력이 느려지므로 횟수가 아니라 상태로 본다.
  Future<void> settleUntil(WidgetTester tester,
      bool Function(List<CatchBoxItem> items) done) async {
    for (var i = 0; i < 250; i++) {
      final ok = await tester.runAsync(() async {
        await Future<void>.delayed(const Duration(milliseconds: 20));
        return done(await store.list('u1'));
      });
      await tester.pump(const Duration(milliseconds: 50));
      if (ok == true) break;
    }
    for (var i = 0; i < 5; i++) {
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pump(const Duration(milliseconds: 50));
    }
  }

  Future<void> open(WidgetTester tester, List<CatchBoxItem> items) async {
    await tester.binding.setSurfaceSize(const Size(420, 1400));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(ProviderScope(
      overrides: [
        catchBoxStoreProvider.overrideWithValue(store),
        catchBoxUploaderProvider.overrideWithValue(uploader),
        catchSubmitRepositoryProvider.overrideWithValue(_Api()),
        catchBoxItemsProvider.overrideWith((ref) => Stream.value(items)),
      ],
      child: MaterialApp(
        theme: AppTheme.darkTheme,
        home: const CatchBoxScreen(),
      ),
    ));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
  }

  testWidgets('안내 문구와 대상별 묶음을 보여 준다', (tester) async {
    final t = CaptureTarget.league(_league('l1', 'T백곡지'));
    final a = await put(tester, target: t, status: CatchBoxStatus.draft);
    final b = await put(tester, wall: 2);
    final c = await put(tester, target: t, status: CatchBoxStatus.draft, wall: 3);
    await open(tester, [a, b, c]);

    expect(find.text('앱을 지우면 올리지 않은 사진도 지워져요'), findsOneWidget);
    expect(find.text('T백곡지'), findsOneWidget);
    expect(find.text('개인 기록'), findsOneWidget);
    expect(find.text('2장'), findsOneWidget);
    expect(find.text('입력하기'), findsOneWidget);
  });

  testWidgets('입력 전 항목은 "입력 필요", 실패 항목은 실패 문구', (tester) async {
    final t = CaptureTarget.league(_league('l1', 'T백곡지'));
    final a = await put(tester, target: t, status: CatchBoxStatus.draft);
    final b = await put(tester, status: CatchBoxStatus.failed, wall: 2);
    final c = await put(tester,
        target: t,
        status: CatchBoxStatus.failed,
        reason: CatchRejectReason.notStarted,
        wall: 3);
    final d = await put(tester, status: CatchBoxStatus.queued, wall: 4);
    final e = await put(tester,
        target: t,
        status: CatchBoxStatus.rejected,
        reason: CatchRejectReason.duplicatePhoto,
        wall: 5);
    await open(tester, [a, b, c, d, e]);

    expect(find.textContaining('입력 필요'), findsOneWidget);
    expect(find.textContaining('실패 · 다시 시도할게요'), findsOneWidget);
    expect(find.textContaining('리그 시작 전 · 시작되면 올라가요'), findsOneWidget);
    expect(find.textContaining('대기'), findsOneWidget);
    expect(find.textContaining('이미 등록된 사진이에요'), findsOneWidget);
  });

  testWidgets('마감 거절 항목은 "개인 기록으로 남기기"로 개인 기록 대기가 된다',
      (tester) async {
    final a = await put(tester,
        target: CaptureTarget.league(_league('l1', 'T백곡지')),
        status: CatchBoxStatus.rejected,
        reason: CatchRejectReason.leagueClosed);
    await open(tester, [a]);
    expect(find.textContaining('리그 마감이 지났어요'), findsOneWidget);

    await tester.tap(find.text('개인 기록으로 남기기'));
    await settleUntil(
        tester, (items) => items.single.kind == CatchKind.personal);

    final saved = (await tester.runAsync(() => store.list('u1')))!.single;
    expect(saved.kind, CatchKind.personal);
    expect(saved.leagueId, isNull);
    expect(saved.status, CatchBoxStatus.queued);
    expect(saved.rejectReason, isNull);
    expect(uploader.forces, [true]);
    await tester.pump(const Duration(seconds: 3));
  });

  testWidgets('올리는 중인 항목은 지울 수 없고, 나머지는 확인 뒤 지운다', (tester) async {
    final a = await put(tester, status: CatchBoxStatus.uploading);
    final b = await put(tester, status: CatchBoxStatus.failed, wall: 2);
    await open(tester, [a, b]);

    final delete = find.byWidgetPredicate(
        (w) => w is AppIconButton && w.semanticLabel == '보관함에서 지우기');
    expect(delete, findsOneWidget);

    await tester.tap(delete);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.text('지우기'));
    await settleUntil(tester, (items) => items.length == 1);

    final left = (await tester.runAsync(() => store.list('u1')))!;
    expect(left.map((i) => i.id), [a.id]);
    await tester.pump(const Duration(seconds: 3));
  });

  testWidgets('맨 위 갤러리 사본 스위치 — 기본은 켜짐, 끄면 설정이 꺼진다',
      (tester) async {
    await open(tester, const []);
    expect(find.text('갤러리에 사본 저장'), findsOneWidget);
    expect(find.text('올린 조과 사진을 워터마크와 함께 갤러리에 저장해요'), findsOneWidget);
    expect(tester.widget<Switch>(find.byType(Switch)).value, isTrue);

    await tester.tap(find.byType(Switch));
    await tester.pump();

    expect(tester.widget<Switch>(find.byType(Switch)).value, isFalse);
    expect(await const GalleryCopySetting().isEnabled(), isFalse);
  });

  testWidgets('이미 꺼 두었으면 꺼진 채로 보인다', (tester) async {
    SharedPreferences.setMockInitialValues({'catch_box.gallery_copy': false});
    final b = await put(tester);
    await open(tester, [b]);
    expect(tester.widget<Switch>(find.byType(Switch)).value, isFalse);
  });

  testWidgets('비어 있으면 빈 상태', (tester) async {
    await open(tester, const []);

    expect(find.byType(EmptyState), findsOneWidget);
    expect(find.text('촬영하기'), findsOneWidget);
  });
}
