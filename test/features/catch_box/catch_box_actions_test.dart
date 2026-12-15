import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:fishing_competition/core/services/capture_clock.dart';
import 'package:fishing_competition/core/services/catch_camera_service.dart';
import 'package:fishing_competition/features/catch_box/data/capture_target.dart';
import 'package:fishing_competition/features/catch_box/data/catch_box_actions.dart';
import 'package:fishing_competition/features/catch_box/data/catch_box_item.dart';
import 'package:fishing_competition/features/catch_box/data/catch_box_store.dart';
import 'package:fishing_competition/features/catch_box/data/catch_submit_repository.dart';
import 'package:fishing_competition/features/league/data/league_model.dart';

/// 서버 흉내. 부른 목록을 통째로 적는다 — 몇 번 불렀는지가 곧 서버를 몇 번
/// 불렀는지다. [gate] 를 주면 열 때까지 글 확인이 끝나지 않는다.
class _Api extends Fake implements CatchSubmitApi {
  Set<String> saved = {};
  Object? savedError;
  Completer<void>? gate;
  final checkCalls = <List<String>>[];
  final discardCalls = <List<String>>[];

  @override
  Future<Set<String>> savedCaptureIds(List<String> captureIds) async {
    checkCalls.add(List.of(captureIds));
    final g = gate;
    if (g != null) await g.future;
    final e = savedError;
    if (e != null) throw e;
    return saved;
  }

  @override
  Future<void> discardPhotos(List<String> imageUrls) async =>
      discardCalls.add(List.of(imageUrls));
}

final _league = League(
  id: 'l1',
  hostId: 'h',
  title: '백곡지 리그',
  location: 'x',
  rule: '최대어',
  startTime: DateTime(2026, 12, 14, 5),
  endTime: DateTime(2026, 12, 14, 18),
  createdAt: DateTime(2026, 12, 1),
);

void main() {
  late Directory base;
  late CatchBoxStore store;
  late _Api api;

  setUp(() async {
    base = await Directory.systemTemp.createTemp('catch_box_actions');
    store = CatchBoxStore(baseDir: () async => base);
    api = _Api();
  });

  tearDown(() async {
    if (await base.exists()) await base.delete(recursive: true);
  });

  Future<CatchBoxItem> addOne({
    CaptureTarget? target,
    CatchBoxStatus status = CatchBoxStatus.failed,
    CatchRejectReason? reason,
    String? url,
  }) async {
    final f = File('${base.path}/cam${DateTime.now().microsecondsSinceEpoch}.jpg')
      ..writeAsBytesSync([0xFF, 0xD8, 1]);
    final added = await store.add(
      userId: 'u1',
      target: target ?? CaptureTarget.league(_league),
      photo: f,
      stamp: const CaptureStamp(monoMs: 1000, wallMs: 1),
    );
    final it = added.copyWith(
        status: status, rejectReason: reason, uploadedImageUrl: url, length: 40);
    await store.put(it);
    return it;
  }

  // 2026-12-15 사용자 요청: 여러 장을 한꺼번에 지운다. 한 장 지우기도 이 길.
  group('deleteCatchBoxItems', () {
    test('여러 장을 지우고, 올려 둔 사진은 서버에 한 번만 묻고 글 없는 것만 한 번에 지운다',
        () async {
      final a = await addOne(url: 'https://x/1.jpg');
      final b = await addOne(url: 'https://x/2.jpg');
      final c = await addOne(status: CatchBoxStatus.draft);
      // b 는 글을 만든 응답만 잃었다 — 서버에 글이 있으니 사진을 지우면 안 된다.
      api.saved = {b.id};

      final r = await deleteCatchBoxItems(store, api, [a, b, c]);
      await r.cleanup;

      expect(r.deleted, 3);
      expect(r.busy, 0);
      expect(await store.list('u1'), isEmpty);
      expect(api.checkCalls, [
        [a.id, b.id]
      ]);
      expect(api.discardCalls, [
        ['https://x/1.jpg']
      ]);
    });

    test('서버에 확인할 수 없으면(인터넷 없음) 사진을 남긴다', () async {
      api.savedError = const SocketException('offline');
      final a = await addOne(url: 'https://x/1.jpg');

      final r = await deleteCatchBoxItems(store, api, [a]);
      await r.cleanup;

      expect(r.deleted, 1);
      expect(await store.list('u1'), isEmpty);
      expect(api.discardCalls, isEmpty);
    });

    test('올린 사진이 없으면 서버를 부르지 않는다', () async {
      final a = await addOne(status: CatchBoxStatus.draft);
      final b = await addOne(status: CatchBoxStatus.queued);

      final r = await deleteCatchBoxItems(store, api, [a, b]);
      await r.cleanup;

      expect(r.deleted, 2);
      expect(api.checkCalls, isEmpty);
      expect(api.discardCalls, isEmpty);
    });

    test('올리는 중이면 지우지 않고 busy 로 센다', () async {
      final a = await addOne(status: CatchBoxStatus.uploading);
      final b = await addOne();

      final r = await deleteCatchBoxItems(store, api, [a, b]);
      await r.cleanup;

      expect(r.deleted, 1);
      expect(r.busy, 1);
      expect((await store.list('u1')).single.id, a.id);
    });

    test('이미 없는 사진(그사이 올라감)은 어느 쪽에도 세지 않는다', () async {
      final a = await addOne();
      await store.remove(a);

      final r = await deleteCatchBoxItems(store, api, [a]);
      await r.cleanup;

      expect(r.deleted, 0);
      expect(r.busy, 0);
    });

    test('서버 확인을 기다리지 않고 돌아온다 — 신호가 약해도 화면이 멈추지 않게',
        () async {
      api.gate = Completer<void>();
      final a = await addOne(url: 'https://x/1.jpg');

      final r = await deleteCatchBoxItems(store, api, [a]);

      expect(r.deleted, 1);
      expect(await store.list('u1'), isEmpty, reason: '폰에서는 이미 지워졌다');
      expect(api.discardCalls, isEmpty, reason: '서버 확인은 아직 안 끝났다');

      api.gate!.complete();
      await r.cleanup;
      expect(api.discardCalls, [
        ['https://x/1.jpg']
      ]);
    });
  });

  test('keepAsPersonal: 거절된 리그 조과를 개인 기록 대기로 바꾼다', () async {
    final a = await addOne(
        status: CatchBoxStatus.rejected,
        reason: CatchRejectReason.leagueClosed);

    final kept = await keepAsPersonal(store, a);

    final s = (await store.list('u1')).single;
    expect(kept!.id, a.id);
    expect(s.kind, CatchKind.personal);
    expect(s.leagueId, isNull);
    expect(s.leagueTitle, isNull);
    expect(s.status, CatchBoxStatus.queued);
    expect(s.rejectReason, isNull);
    expect(s.attempts, 0);
    expect(s.nextAttemptAt, isNull);
    expect(s.length, 40);
  });

  test('keepAsPersonal: 그 사이 지워졌으면 되살리지 않는다', () async {
    final a = await addOne(
        status: CatchBoxStatus.rejected,
        reason: CatchRejectReason.leagueClosed);
    await store.remove(a);

    expect(await keepAsPersonal(store, a), isNull);
    expect(await store.list('u1'), isEmpty);
  });

  test('reopenForInput: 입력값 거절 항목을 입력 전으로 되돌린다', () async {
    final a = await addOne(
        status: CatchBoxStatus.rejected,
        reason: CatchRejectReason.invalidInput);

    final reopened = await reopenForInput(store, a);

    expect(reopened!.status, CatchBoxStatus.draft);
    expect(reopened.rejectReason, isNull);
    expect((await store.list('u1')).single.status, CatchBoxStatus.draft);
  });
}
