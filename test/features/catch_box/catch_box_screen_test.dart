import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:fishing_competition/core/router/app_router.dart';
import 'package:fishing_competition/core/services/capture_clock.dart';
import 'package:fishing_competition/core/services/catch_camera_service.dart';
import 'package:fishing_competition/core/theme/app_theme.dart';
import 'package:fishing_competition/core/widgets/app_button.dart';
import 'package:fishing_competition/core/widgets/empty_state.dart';
import 'package:fishing_competition/core/widgets/status_dot.dart';
import 'package:fishing_competition/features/catch_box/data/capture_target.dart';
import 'package:fishing_competition/features/catch_box/data/catch_box_item.dart';
import 'package:fishing_competition/features/catch_box/data/catch_box_providers.dart';
import 'package:fishing_competition/features/catch_box/data/catch_box_store.dart';
import 'package:fishing_competition/features/catch_box/data/catch_box_uploader.dart';
import 'package:fishing_competition/features/catch_box/data/catch_submit_repository.dart';
import 'package:fishing_competition/features/catch_box/data/gallery_copy.dart';
import 'package:fishing_competition/features/catch_box/presentation/catch_box_screen.dart';
import 'package:fishing_competition/features/catch_box/presentation/widgets/catch_box_photo.dart';
import 'package:fishing_competition/features/catch_box/presentation/widgets/catch_input_parts.dart';
import 'package:fishing_competition/features/league/data/league_model.dart';
import 'package:fishing_competition/features/league/presentation/screens/league_catch_screen.dart';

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
  Future<Set<String>> savedCaptureIds(List<String> captureIds) async => {};
  @override
  Future<void> discardPhotos(List<String> imageUrls) async {}
}

League _league(String id, String title, {String rule = '최대어'}) => League(
      id: id,
      hostId: 'h',
      title: title,
      location: 'x',
      rule: rule,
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

  /// [live] 를 주면 그 흐름으로 목록이 바뀐다(지우기·추가 흉내).
  Future<void> open(WidgetTester tester, List<CatchBoxItem> items,
      {Stream<List<CatchBoxItem>>? live}) async {
    await tester.binding.setSurfaceSize(const Size(420, 1400));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(ProviderScope(
      overrides: [
        catchBoxStoreProvider.overrideWithValue(store),
        catchBoxUploaderProvider.overrideWithValue(uploader),
        catchSubmitRepositoryProvider.overrideWithValue(_Api()),
        catchBoxItemsProvider
            .overrideWith((ref) => live ?? Stream.value(items)),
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

    expect(find.text('앱을 지우면 아직 안 올라간 사진도 함께 지워져요'), findsOneWidget);
    expect(find.text('T백곡지'), findsOneWidget);
    expect(find.text('개인 기록'), findsOneWidget);
    expect(find.text('2장'), findsOneWidget);
    expect(find.text('모두 입력'), findsOneWidget);
  });

  testWidgets('입력 전은 "길이 입력 필요"와 찍은 시각만, 나머지는 색 점과 상태',
      (tester) async {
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

    expect(find.text('길이 입력 필요'), findsOneWidget);
    expect(find.textContaining('다시 시도할게요'), findsOneWidget);
    expect(find.text('리그 시작 전에 찍은 사진이에요'), findsOneWidget);
    expect(find.textContaining('올리기 대기'), findsOneWidget);
    expect(find.text('이미 올린 사진이에요'), findsOneWidget);
    expect(find.byType(StatusDot), findsNWidgets(4), reason: '입력 전은 점 없음');
    // 예전 버전이 '시작되면 다시 보내기'로 남긴 항목(failed)은 아직 업로더가
    // 다시 보내는 중이라 버튼을 달지 않는다(보내는 사이에 바꾸면 덮어쓴다).
    // 서버 답을 받아 거절(rejected)이 되면 버튼이 생긴다.
    expect(find.text('개인 기록으로 남기기'), findsNothing);
  });

  testWidgets('무게 리그의 입력 전 사진은 "무게 입력 필요"', (tester) async {
    final w = CaptureTarget.league(_league('l2', '무게전', rule: '무게'));
    final a = await put(tester, target: w, status: CatchBoxStatus.draft);
    await open(tester, [a]);
    expect(find.text('무게 입력 필요'), findsOneWidget);
  });

  testWidgets('catchBoxStatus: 상태마다 문구와 점 색', (tester) async {
    final base = await put(tester);
    final time = catchShotTime(base);
    ({String text, StatusKind kind}) of(CatchBoxStatus s,
            [CatchRejectReason? r]) =>
        catchBoxStatus(base.copyWith(status: s, rejectReason: r));

    expect(of(CatchBoxStatus.draft), (text: time, kind: StatusKind.neutral));
    expect(of(CatchBoxStatus.queued),
        (text: '올리기 대기 · $time', kind: StatusKind.neutral));
    expect(of(CatchBoxStatus.uploading),
        (text: '올리는 중', kind: StatusKind.success));
    expect(of(CatchBoxStatus.failed),
        (text: '다시 시도할게요 · $time', kind: StatusKind.warning));
    expect(of(CatchBoxStatus.failed, CatchRejectReason.notStarted),
        (text: '리그 시작 전에 찍은 사진이에요', kind: StatusKind.danger));
    for (final (r, text) in [
      (CatchRejectReason.notStarted, '리그 시작 전에 찍은 사진이에요'),
      (CatchRejectReason.leagueClosed, '리그 마감이 지났어요'),
      (CatchRejectReason.outsideWindow, '리그 마감이 지났어요'),
      (CatchRejectReason.notParticipant, '참가 승인된 리그가 아니에요'),
      (CatchRejectReason.duplicatePhoto, '이미 올린 사진이에요'),
      (CatchRejectReason.invalidInput, '길이를 다시 입력해 주세요'),
      (null, '올리지 못했어요'),
    ]) {
      expect(of(CatchBoxStatus.rejected, r),
          (text: text, kind: StatusKind.danger),
          reason: '$r');
    }
  });

  testWidgets('길이를 다시 넣어야 하는 사진에는 "다시 입력" 버튼', (tester) async {
    final a = await put(tester,
        status: CatchBoxStatus.rejected,
        reason: CatchRejectReason.invalidInput);
    await open(tester, [a]);
    expect(find.text('길이를 다시 입력해 주세요'), findsOneWidget);
    expect(find.text('다시 입력'), findsOneWidget);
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

  // 2026-12-20: 리그 시작 전에 찍은 사진은 리그에 못 올린다(반칙). 시작되길
  // 기다리지 않고 바로 개인 기록으로 남길 수 있게 한다.
  testWidgets('리그 시작 전에 찍은 사진은 "개인 기록으로 남기기"로 개인 기록 대기가 된다',
      (tester) async {
    final a = await put(tester,
        target: CaptureTarget.league(_league('l1', 'T백곡지')),
        status: CatchBoxStatus.rejected,
        reason: CatchRejectReason.notStarted);
    await open(tester, [a]);
    expect(find.text('리그 시작 전에 찍은 사진이에요'), findsOneWidget);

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

  // 2026-12-15 사용자 요청: 여러 장을 골라 한꺼번에 지운다. '편집'(줄마다
  // 휴지통)을 앨범과 같은 '선택'으로 바꿨다. 2026-12-18 한 장은 다시 줄
  // 오른쪽 휴지통으로 바로 지운다("하나씩 지우기 너무 어려워졌어").
  Finder pickOn(CatchBoxItem i) => find.byKey(ValueKey('pick-on-${i.id}'));
  Finder pickOff(CatchBoxItem i) => find.byKey(ValueKey('pick-off-${i.id}'));
  Finder rowOf(CatchBoxItem i) =>
      find.byWidgetPredicate((w) => w is CatchBoxPhoto && w.item.id == i.id);
  AppButton buttonWith(WidgetTester tester, String label) =>
      tester.widget<AppButton>(find.ancestor(
          of: find.text(label), matching: find.byType(AppButton)));

  /// 위 오른쪽 '선택'/'취소', 묶음의 '모두 선택' 등을 누른다(눌림 효과가
  /// 풀릴 때까지 기다린다).
  Future<void> tapAppBar(WidgetTester tester, String label) async {
    await tester.tap(find.text(label));
    await tester.pump(const Duration(milliseconds: 300));
  }

  Future<void> tapRow(WidgetTester tester, CatchBoxItem i) async {
    await tester.tap(rowOf(i), warnIfMissed: false);
    await tester.pump(const Duration(milliseconds: 300));
  }

  /// [finder] 가 보일 때까지(실제 입출력) 기다린다.
  Future<void> settleUntilShown(WidgetTester tester, Finder finder) async {
    for (var i = 0; i < 250; i++) {
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pump(const Duration(milliseconds: 50));
      if (finder.evaluate().isNotEmpty) return;
    }
  }

  testWidgets('선택을 누르면 줄마다 동그라미, 아래는 "사진을 선택하세요"(꺼짐)로 바뀐다',
      (tester) async {
    final a = await put(tester, status: CatchBoxStatus.failed);
    final b = await put(tester, status: CatchBoxStatus.draft, wall: 2);
    await open(tester, [a, b]);
    expect(pickOff(a), findsNothing);
    expect(find.text('편집'), findsNothing);

    await tapAppBar(tester, '선택');

    expect(find.text('취소'), findsOneWidget);
    expect(pickOff(a), findsOneWidget);
    expect(pickOff(b), findsOneWidget);
    expect(find.text('촬영하기'), findsNothing);
    expect(find.textContaining('지금 올리기'), findsNothing);
    expect(buttonWith(tester, '사진을 선택하세요').onPressed, isNull);
  });

  testWidgets('줄을 누르면 골라지고 다시 누르면 풀린다', (tester) async {
    final a = await put(tester, status: CatchBoxStatus.failed);
    final b = await put(tester, status: CatchBoxStatus.queued, wall: 2);
    await open(tester, [a, b]);
    await tapAppBar(tester, '선택');

    await tapRow(tester, a);
    expect(pickOn(a), findsOneWidget);
    expect(find.text('1장 지우기'), findsOneWidget);
    await tapRow(tester, b);
    expect(find.text('2장 지우기'), findsOneWidget);
    await tapRow(tester, a);
    expect(pickOff(a), findsOneWidget);
    expect(find.text('1장 지우기'), findsOneWidget);
  });

  testWidgets('두 장 골라 지우면 확인 뒤 그 두 장만 지우고 고르기가 끝난다',
      (tester) async {
    final a = await put(tester, status: CatchBoxStatus.failed);
    final b = await put(tester, status: CatchBoxStatus.queued, wall: 2);
    final c = await put(tester, status: CatchBoxStatus.draft, wall: 3);
    await open(tester, [a, b, c]);
    await tapAppBar(tester, '선택');
    await tapRow(tester, a);
    await tapRow(tester, c);

    await tapAppBar(tester, '2장 지우기');
    expect(find.text('2장을 보관함에서 지울까요?'), findsOneWidget);
    expect(find.text('이 사진들은 올라가지 않고 폰에서도 지워져요. 되돌릴 수 없어요.'),
        findsOneWidget);
    await tester.tap(find.text('지우기'));
    await settleUntil(tester, (items) => items.length == 1);
    await settleUntilShown(tester, find.text('2장을 지웠어요'));

    final left = (await tester.runAsync(() => store.list('u1')))!;
    expect(left.map((i) => i.id), [b.id]);
    expect(find.text('2장을 지웠어요'), findsOneWidget);
    expect(find.text('선택'), findsOneWidget, reason: '고르기가 끝났다');
    expect(find.text('촬영하기'), findsOneWidget);
    await tester.pump(const Duration(seconds: 3));
  });

  testWidgets('한 장이면 확인 문구가 예전 그대로', (tester) async {
    final a = await put(tester, status: CatchBoxStatus.failed);
    await open(tester, [a]);
    await tapAppBar(tester, '선택');
    await tapRow(tester, a);

    await tapAppBar(tester, '1장 지우기');

    expect(find.text('보관함에서 지울까요?'), findsOneWidget);
    expect(find.text('이 사진은 올라가지 않고 폰에서도 지워져요. 되돌릴 수 없어요.'),
        findsOneWidget);
    await tester.tap(find.text('지우기'));
    await settleUntil(tester, (items) => items.isEmpty);
    await settleUntilShown(tester, find.text('1장을 지웠어요'));
    expect(find.text('1장을 지웠어요'), findsOneWidget);
    await tester.pump(const Duration(seconds: 3));
  });

  Finder trashOf(CatchBoxItem i) => find.byKey(ValueKey('trash-${i.id}'));

  testWidgets('줄마다 휴지통 — 올리는 중인 사진과 고르는 중에는 없다',
      (tester) async {
    final t = CaptureTarget.league(_league('l1', 'T백곡지'));
    final a = await put(tester, status: CatchBoxStatus.failed);
    final b = await put(tester, status: CatchBoxStatus.draft, wall: 2);
    final c = await put(tester, status: CatchBoxStatus.uploading, wall: 3);
    final d = await put(tester,
        target: t,
        status: CatchBoxStatus.rejected,
        reason: CatchRejectReason.leagueClosed,
        wall: 4);
    await open(tester, [a, b, c, d]);

    expect(trashOf(a), findsOneWidget);
    expect(trashOf(b), findsOneWidget, reason: '입력 전 사진도 지울 수 있다');
    expect(trashOf(c), findsNothing, reason: '올리는 중에는 못 지운다');
    expect(trashOf(d), findsOneWidget, reason: '버튼이 있는 줄에도 있다');
    expect(find.text('개인 기록으로 남기기'), findsOneWidget);

    await tapAppBar(tester, '선택');

    for (final i in [a, b, c, d]) {
      expect(trashOf(i), findsNothing, reason: '고르는 중엔 고르기 표시만');
    }
  });

  testWidgets('휴지통을 누르면 확인 뒤 그 한 장만 지운다', (tester) async {
    final a = await put(tester, status: CatchBoxStatus.failed);
    final b = await put(tester, status: CatchBoxStatus.queued, wall: 2);
    await open(tester, [a, b]);

    await tester.tap(trashOf(a));
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('보관함에서 지울까요?'), findsOneWidget);
    expect(find.text('이 사진은 올라가지 않고 폰에서도 지워져요. 되돌릴 수 없어요.'),
        findsOneWidget);
    await tester.tap(find.text('지우기'));
    await settleUntil(tester, (items) => items.length == 1);
    await settleUntilShown(tester, find.text('1장을 지웠어요'));

    final left = (await tester.runAsync(() => store.list('u1')))!;
    expect(left.map((i) => i.id), [b.id]);
    expect(find.text('1장을 지웠어요'), findsOneWidget);
    expect(find.text('촬영하기'), findsOneWidget, reason: '고르기로 바뀌지 않는다');
    await tester.pump(const Duration(seconds: 3));
  });

  testWidgets('휴지통 확인창에서 취소하면 지우지 않는다', (tester) async {
    final a = await put(tester, status: CatchBoxStatus.failed);
    await open(tester, [a]);

    await tester.tap(trashOf(a));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.text('취소'));
    await tester.pump(const Duration(milliseconds: 300));

    final left = (await tester.runAsync(() => store.list('u1')))!;
    expect(left.map((i) => i.id), [a.id]);
    expect(find.text('보관함에서 지울까요?'), findsNothing);
  });

  testWidgets('올라가는 중인 사진은 고를 수 없다', (tester) async {
    final a = await put(tester, status: CatchBoxStatus.uploading);
    final b = await put(tester, status: CatchBoxStatus.failed, wall: 2);
    await open(tester, [a, b]);
    await tapAppBar(tester, '선택');

    expect(pickOff(a), findsNothing);
    expect(pickOn(a), findsNothing);
    expect(pickOff(b), findsOneWidget);
    await tapRow(tester, a);
    expect(find.text('사진을 선택하세요'), findsOneWidget);
  });

  testWidgets('고르는 중에 고른 사진이 올라가기 시작하면 장수에서 빠진다',
      (tester) async {
    final a = await put(tester, status: CatchBoxStatus.failed);
    final b = await put(tester, status: CatchBoxStatus.failed, wall: 2);
    final live = StreamController<List<CatchBoxItem>>();
    addTearDown(live.close);
    await open(tester, const [], live: live.stream);
    Future<void> emit(List<CatchBoxItem> items) async {
      live.add(items);
      await tester.pump();
      await tester.pump();
    }

    await emit([a, b]);
    await tapAppBar(tester, '선택');
    await tapRow(tester, a);
    await tapRow(tester, b);
    expect(find.text('2장 지우기'), findsOneWidget);

    await emit([a.copyWith(status: CatchBoxStatus.uploading), b]);
    expect(find.text('1장 지우기'), findsOneWidget);
    expect(pickOn(a), findsNothing);

    // 올리기가 실패로 돌아와도 저절로 다시 골라져 있지 않다.
    await emit([a, b]);
    expect(find.text('1장 지우기'), findsOneWidget);
    expect(pickOff(a), findsOneWidget);
  });

  testWidgets('취소하면 고른 것이 풀린다 — 다시 선택해도 "사진을 선택하세요"',
      (tester) async {
    final a = await put(tester, status: CatchBoxStatus.failed);
    await open(tester, [a]);
    await tapAppBar(tester, '선택');
    await tapRow(tester, a);
    expect(find.text('1장 지우기'), findsOneWidget);

    await tapAppBar(tester, '취소');
    expect(find.text('선택'), findsOneWidget);
    expect(pickOff(a), findsNothing);
    expect(find.text('촬영하기'), findsOneWidget);

    await tapAppBar(tester, '선택');
    expect(find.text('사진을 선택하세요'), findsOneWidget);
    expect(pickOff(a), findsOneWidget);
  });

  testWidgets('모두 선택은 그 묶음의 고를 수 있는 사진만, 다 골라지면 "선택 해제"',
      (tester) async {
    final t = CaptureTarget.league(_league('l1', 'T백곡지'));
    final a = await put(tester, target: t, status: CatchBoxStatus.draft);
    final b = await put(tester,
        target: t, status: CatchBoxStatus.uploading, wall: 2);
    final c =
        await put(tester, target: t, status: CatchBoxStatus.failed, wall: 3);
    final d = await put(tester, status: CatchBoxStatus.queued, wall: 4);
    await open(tester, [a, b, c, d]);
    await tapAppBar(tester, '선택');
    expect(find.text('모두 선택'), findsNWidgets(2));

    // 리그 묶음이 먼저다.
    await tester.tap(find.text('모두 선택').first);
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('2장 지우기'), findsOneWidget);
    expect(pickOn(a), findsOneWidget);
    expect(pickOn(c), findsOneWidget);
    expect(pickOff(d), findsOneWidget);
    expect(find.text('선택 해제'), findsOneWidget);

    await tapAppBar(tester, '선택 해제');
    expect(find.text('사진을 선택하세요'), findsOneWidget);
    expect(find.text('모두 선택'), findsNWidgets(2));
  });

  testWidgets('확인 전에 올라가기 시작한 사진은 지우지 않고 알려 준다', (tester) async {
    final a = await put(tester, status: CatchBoxStatus.failed);
    await open(tester, [a]);
    await tapAppBar(tester, '선택');
    await tapRow(tester, a);
    await tapAppBar(tester, '1장 지우기');

    // 확인을 누르기 전에 업로더가 올리기 시작했다(화면 목록은 아직 옛것).
    await tester.runAsync(
        () => store.put(a.copyWith(status: CatchBoxStatus.uploading)));
    await tester.tap(find.text('지우기'));
    await settleUntilShown(tester, find.text('1장은 올리는 중이라 못 지웠어요'));

    expect(find.text('1장은 올리는 중이라 못 지웠어요'), findsOneWidget);
    final left = (await tester.runAsync(() => store.list('u1')))!;
    expect(left.single.id, a.id);
    await tester.pump(const Duration(seconds: 3));
  });

  testWidgets('맨 아래 갤러리 사본 스위치 — 기본은 켜짐, 끄면 설정이 꺼진다',
      (tester) async {
    await open(tester, const []);
    expect(find.text('갤러리에 사본 저장'), findsOneWidget);
    expect(find.text('올린 사진을 워터마크와 함께 저장해요'), findsOneWidget);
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

  testWidgets('비어 있으면 빈 상태, 선택 없음, 안내·스위치는 보임', (tester) async {
    await open(tester, const []);

    expect(find.byType(EmptyState), findsOneWidget);
    expect(find.text('촬영하기'), findsOneWidget);
    expect(find.text('선택'), findsNothing);
    expect(find.byType(Switch), findsOneWidget);
    expect(find.text('앱을 지우면 아직 안 올라간 사진도 함께 지워져요'), findsOneWidget);
  });

  testWidgets('올릴 장수가 버튼에 보인다(대기·실패·올리는 중)', (tester) async {
    final a = await put(tester, status: CatchBoxStatus.queued);
    final b = await put(tester, status: CatchBoxStatus.failed, wall: 2);
    final c = await put(tester, status: CatchBoxStatus.draft, wall: 3);
    await open(tester, [a, b, c]);
    expect(find.text('2장 지금 올리기'), findsOneWidget);
  });

  testWidgets('올릴 사진이 없으면 "지금 올리기"가 꺼져 있다', (tester) async {
    final c = await put(tester, status: CatchBoxStatus.draft);
    await open(tester, [c]);
    final up = tester.widget<AppButton>(find.ancestor(
        of: find.text('지금 올리기'), matching: find.byType(AppButton)));
    expect(up.onPressed, isNull);
  });

  testWidgets('입력 전 사진이 한 장뿐인 묶음에는 "모두 입력"이 없고, 고르는 중엔 숨는다',
      (tester) async {
    final t = CaptureTarget.league(_league('l1', 'T백곡지'));
    final a = await put(tester, target: t, status: CatchBoxStatus.draft);
    final b = await put(tester, status: CatchBoxStatus.draft, wall: 2);
    final c = await put(tester, status: CatchBoxStatus.draft, wall: 3);
    await open(tester, [a, b, c]);

    expect(find.text('모두 입력'), findsOneWidget, reason: '개인 기록 묶음(2장)만');
    await tapAppBar(tester, '선택');
    expect(find.text('모두 입력'), findsNothing);
  });

  testWidgets('고르는 중에는 거절 사진의 버튼 대신 고르기 표시가 보인다',
      (tester) async {
    final a = await put(tester,
        target: CaptureTarget.league(_league('l1', 'T백곡지')),
        status: CatchBoxStatus.rejected,
        reason: CatchRejectReason.leagueClosed);
    await open(tester, [a]);
    expect(find.text('개인 기록으로 남기기'), findsOneWidget);
    expect(pickOff(a), findsNothing);

    await tapAppBar(tester, '선택');
    expect(find.text('개인 기록으로 남기기'), findsNothing);
    expect(pickOff(a), findsOneWidget);
    expect(find.text('취소'), findsOneWidget);
  });

  testWidgets('고르는 중에 사진이 다 없어지면 고르기를 끝낸다', (tester) async {
    final a = await put(tester, status: CatchBoxStatus.failed);
    final live = StreamController<List<CatchBoxItem>>();
    addTearDown(live.close);
    await open(tester, const [], live: live.stream);
    Future<void> emit(List<CatchBoxItem> items) async {
      live.add(items);
      await tester.pump();
      await tester.pump();
    }

    await emit([a]);
    await tapAppBar(tester, '선택');
    expect(pickOff(a), findsOneWidget);

    await emit(const []);
    expect(find.text('취소'), findsNothing);
    expect(find.text('선택'), findsNothing);

    await emit([a]);
    expect(find.text('선택'), findsOneWidget, reason: '다시 생겨도 고르는 중이 아닌 채로');
    expect(pickOff(a), findsNothing);
  });

  // 2026-12-15 사용자 요청: 묶음 입력 말고도 목록에서 한 장씩 골라 등록.
  // 찍은 뒤 "길이 입력" 으로 여는 것과 같은 한 장 입력 화면을 연다.
  group('사진 줄을 눌러 한 장만 입력', () {
    /// 입력 화면으로 넘어가는지 보려고 길을 깐다. 개인 입력 화면은
    /// 이름표로 바꿔 둔다(리그 입력 화면은 진짜를 쓴다).
    Future<void> openRouted(
        WidgetTester tester, List<CatchBoxItem> items) async {
      await tester.binding.setSurfaceSize(const Size(420, 1400));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final router = GoRouter(routes: [
        GoRoute(path: '/', builder: (_, __) => const CatchBoxScreen()),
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
          catchBoxUploaderProvider.overrideWithValue(uploader),
          catchSubmitRepositoryProvider.overrideWithValue(_Api()),
          catchBoxItemsProvider.overrideWith((ref) => Stream.value(items)),
        ],
        child: MaterialApp.router(
          theme: AppTheme.darkTheme,
          routerConfig: router,
        ),
      ));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
    }

    Finder photoOf(CatchBoxItem item) => find.byWidgetPredicate(
        (w) => w is CatchBoxPhoto && w.item.id == item.id);

    Future<void> step(WidgetTester tester) async {
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));
    }

    testWidgets('개인 기록: 여러 장 중 누른 한 장만 개인 입력 화면으로 연다',
        (tester) async {
      final a = await put(tester, status: CatchBoxStatus.draft);
      final b = await put(tester, status: CatchBoxStatus.draft, wall: 2);
      await openRouted(tester, [a, b]);

      await tester.tap(photoOf(b));
      await step(tester);

      expect(find.text('ONE:${b.id}'), findsOneWidget);
    });

    testWidgets('리그: 앞 사진부터가 아니라 누른 사진을 연다', (tester) async {
      final t = CaptureTarget.league(_league('l1', 'T백곡지'));
      final a = await put(tester, target: t, status: CatchBoxStatus.draft);
      final b =
          await put(tester, target: t, status: CatchBoxStatus.draft, wall: 2);
      await openRouted(tester, [a, b]);

      await tester.tap(photoOf(b));
      await step(tester);

      expect(
          tester
              .widget<LeagueCatchScreen>(find.byType(LeagueCatchScreen))
              .item
              .id,
          b.id);
    });

    testWidgets('빠르게 두 번 눌러도 입력 화면은 하나만 열린다', (tester) async {
      final a = await put(tester, status: CatchBoxStatus.draft);
      await openRouted(tester, [a]);

      await tester.tap(photoOf(a));
      await tester.tap(photoOf(a));
      await step(tester);

      // 하나를 닫으면 보관함으로 돌아와야 한다(두 개 열렸으면 하나가 남는다).
      Navigator.of(tester.element(find.text('ONE:${a.id}'))).pop();
      await step(tester);
      expect(find.textContaining('ONE:'), findsNothing);
      expect(find.byType(CatchBoxScreen), findsOneWidget);
    });

    testWidgets('고르는 중에는 입력 전 줄을 눌러도 열지 않고(골라진다), 취소하면 다시 열린다',
        (tester) async {
      final a = await put(tester, status: CatchBoxStatus.draft);
      await openRouted(tester, [a]);

      await tester.tap(find.text('선택'));
      await step(tester);
      await tester.tap(photoOf(a));
      await step(tester);
      expect(find.textContaining('ONE:'), findsNothing);
      expect(find.text('1장 지우기'), findsOneWidget, reason: '열지 않고 골라진다');

      await tester.tap(find.text('취소'));
      await step(tester);
      await tester.tap(photoOf(a));
      await step(tester);
      expect(find.text('ONE:${a.id}'), findsOneWidget);
    });

    testWidgets('입력 필요가 아닌 사진 줄은 눌러도 아무것도 열지 않는다',
        (tester) async {
      final a = await put(tester, status: CatchBoxStatus.queued);
      await openRouted(tester, [a]);

      await tester.tap(photoOf(a));
      await step(tester);

      expect(find.textContaining('ONE:'), findsNothing);
      expect(find.byType(CatchBoxScreen), findsOneWidget);
    });

    testWidgets('입력 전 사진의 휴지통을 누르면 입력 화면 대신 지울지 묻는다',
        (tester) async {
      final a = await put(tester, status: CatchBoxStatus.draft);
      await openRouted(tester, [a]);

      await tester.tap(find.byKey(ValueKey('trash-${a.id}')));
      await step(tester);

      expect(find.textContaining('ONE:'), findsNothing);
      expect(find.text('보관함에서 지울까요?'), findsOneWidget);
    });
  });
}
