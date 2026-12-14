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

class _Api extends Fake implements CatchSubmitApi {
  bool saved = false;
  Object? savedError;
  final checked = <String>[];
  final discarded = <String>[];

  @override
  Future<bool> isCaptureSaved(String captureId) async {
    checked.add(captureId);
    final e = savedError;
    if (e != null) throw e;
    return saved;
  }

  @override
  Future<void> discardPhoto(String imageUrl) async => discarded.add(imageUrl);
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

  group('deleteCatchBoxItem', () {
    test('보관함에서 지우고, 올려 둔 사진은 서버에 글이 없을 때만 지운다', () async {
      final a = await addOne(url: 'https://x/1.jpg');

      expect(await deleteCatchBoxItem(store, api, a), isTrue);

      expect(await store.list('u1'), isEmpty);
      expect(api.checked, [a.id]);
      expect(api.discarded, ['https://x/1.jpg']);
    });

    test('이미 글이 된 사진(응답만 잃은 경우)은 지우지 않는다', () async {
      api.saved = true;
      final a = await addOne(url: 'https://x/1.jpg');

      expect(await deleteCatchBoxItem(store, api, a), isTrue);

      expect(await store.list('u1'), isEmpty);
      expect(api.discarded, isEmpty);
    });

    test('서버에 확인할 수 없으면(인터넷 없음) 사진을 남긴다', () async {
      api.savedError = const SocketException('offline');
      final a = await addOne(url: 'https://x/1.jpg');

      expect(await deleteCatchBoxItem(store, api, a), isTrue);

      expect(await store.list('u1'), isEmpty);
      expect(api.discarded, isEmpty);
    });

    test('올린 사진이 없으면 서버를 부르지 않는다', () async {
      final a = await addOne(status: CatchBoxStatus.draft);

      expect(await deleteCatchBoxItem(store, api, a), isTrue);

      expect(api.checked, isEmpty);
      expect(api.discarded, isEmpty);
    });

    test('올리는 중이면 지우지 않고 false', () async {
      final a = await addOne(status: CatchBoxStatus.uploading);

      expect(await deleteCatchBoxItem(store, api, a), isFalse);

      expect((await store.list('u1')).single.id, a.id);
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
