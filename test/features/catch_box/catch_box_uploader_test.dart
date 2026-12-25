import 'dart:async';
import 'dart:io';
import 'dart:math';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geocoding/geocoding.dart' show Placemark;
import 'package:supabase_flutter/supabase_flutter.dart'
    show PostgrestException, StorageException;
import 'package:fishing_competition/core/services/capture_clock.dart';
import 'package:fishing_competition/core/utils/placemark_text.dart';
import 'package:fishing_competition/features/catch_box/data/capture_target.dart';
import 'package:fishing_competition/features/catch_box/data/catch_box_item.dart';
import 'package:fishing_competition/features/catch_box/data/catch_box_store.dart';
import 'package:fishing_competition/features/catch_box/data/catch_box_uploader.dart';
import 'package:fishing_competition/features/catch_box/data/catch_submit_repository.dart';
import 'package:fishing_competition/features/league/data/league_model.dart';

SubmitAccepted accepted({bool existed = false}) => SubmitAccepted(
      postId: 'post-1',
      reviewStatus: 'approved',
      captureVerified: true,
      capturedAt: DateTime.utc(2026, 12, 14, 6, 32),
      existed: existed,
    );

class FakeApi implements CatchSubmitApi {
  final uploads = <String>[];
  final requests = <CatchSubmitRequest>[];
  Object? submitError;
  SubmitOutcome Function(CatchSubmitRequest r)? outcome;
  Completer<void>? gate;
  Future<void> Function(String captureId)? onUpload;
  int _inFlight = 0;
  int maxInFlight = 0;

  @override
  Future<String> uploadPhoto({
    required String userId,
    required String captureId,
    required File photo,
  }) async {
    expect(photo.existsSync(), isTrue, reason: '보관함 사진을 올려야 한다');
    uploads.add(captureId);
    await onUpload?.call(captureId);
    return 'https://x.invalid/posts/${userId}_$captureId.jpg';
  }

  @override
  Future<SubmitOutcome> submit(CatchSubmitRequest r) async {
    _inFlight++;
    maxInFlight = max(maxInFlight, _inFlight);
    try {
      requests.add(r);
      if (gate != null) await gate!.future;
      final e = submitError;
      if (e != null) throw e;
      return outcome?.call(r) ?? accepted();
    } finally {
      _inFlight--;
    }
  }

  @override
  Future<void> discardPhotos(List<String> imageUrls) async {}

  @override
  Future<Set<String>> savedCaptureIds(List<String> captureIds) async => {};
}

class FakeClock implements MonotonicClock {
  FakeClock(this.ms);
  final int? ms;
  @override
  Future<int> elapsedMs() async =>
      ms ?? (throw PlatformException(code: 'unavailable'));
}

class FakeGallery implements GalleryCopier {
  int saved = 0;
  @override
  Future<void> saveCopy(
      CatchBoxItem item, File photo, SubmitAccepted accepted) async {
    expect(photo.existsSync(), isTrue, reason: '지우기 전에 사본을 만든다');
    saved++;
  }
}

const w0 = 1765700000000;

final _league = League(
  id: 'l1',
  hostId: 'h',
  title: '백곡지 리그',
  location: 'x',
  startTime: DateTime(2026, 12, 14, 5, 0),
  endTime: DateTime(2026, 12, 14, 18, 0),
  createdAt: DateTime(2026, 12, 1),
);

void main() {
  late Directory base;
  late CatchBoxStore store;
  late FakeApi api;
  late FakeGallery gallery;
  late DateTime now;
  String? signedIn;
  final start = DateTime.fromMillisecondsSinceEpoch(w0 + 600000);

  setUp(() async {
    base = await Directory.systemTemp.createTemp('uploader_test');
    store = CatchBoxStore(baseDir: () async => base);
    api = FakeApi();
    gallery = FakeGallery();
    now = start;
    signedIn = 'u1';
  });

  tearDown(() async {
    if (await base.exists()) await base.delete(recursive: true);
  });

  CatchBoxUploader uploader({MonotonicClock? clock, ReverseGeocoder? geocode}) =>
      CatchBoxUploader(
        store: store,
        api: api,
        clock: clock ?? FakeClock(601000),
        gallery: gallery,
        geocode: geocode ?? (lat, lng) async => null,
        currentUserId: () => signedIn,
        now: () => now,
      );

  var seq = 0;
  Future<CatchBoxItem> item({
    String user = 'u1',
    CaptureTarget? target,
    CatchBoxStatus status = CatchBoxStatus.queued,
    double? lat,
    double? lng,
  }) async {
    final photo = File('${base.path}/cam${seq++}.jpg')
      ..writeAsBytesSync([0xFF, 0xD8, seq, 1, 2]);
    final added = await store.add(
      userId: user,
      target: target ?? CaptureTarget.league(_league),
      photo: photo,
      stamp: const CaptureStamp(monoMs: 1000, wallMs: w0),
    );
    final ready =
        added.copyWith(status: status, length: 45, lat: lat, lng: lng);
    await store.put(ready);
    return ready;
  }

  Future<CatchBoxItem> reload(CatchBoxItem i, {String user = 'u1'}) async =>
      (await store.list(user)).singleWhere((x) => x.id == i.id);

  test('확인 응답 전에는 사진을 지우지 않는다', () async {
    final it = await item();
    api.submitError = const SocketException('offline');

    final r = await uploader().run('u1');

    final saved = await reload(it);
    expect(saved.status, CatchBoxStatus.failed);
    expect(saved.attempts, 1);
    expect((await store.photoOf(saved)).existsSync(), isTrue);
    expect(r.failed, 1);
    expect(r.uploaded, 0);
  });

  test('성공하면 보관함에서 빠지고 갤러리 사본을 한 번 만든다', () async {
    await item();

    final r = await uploader().run('u1');

    expect(await store.list('u1'), isEmpty);
    expect(gallery.saved, 1);
    expect(r.uploaded, 1);
    expect(r.leagueIds, {'l1'});
    expect(r.personal, isFalse);
  });

  test('사진은 올라갔는데 글 저장이 끊기면, 다시 보낼 때 사진은 또 올리지 않는다', () async {
    await item();
    final u = uploader();
    api.submitError = const SocketException('offline');
    await u.run('u1');

    api.submitError = null;
    final r = await u.run('u1', force: true);

    expect(r.uploaded, 1);
    expect(api.uploads.length, 1);
    expect(api.requests.length, 2);
    expect(api.requests.last.imageUrl, api.requests.first.imageUrl);
    expect(await store.list('u1'), isEmpty);
  });

  test('응답만 잃은 재시도는 exists 로 받고 보관함에서 빠진다', () async {
    await item();
    api.outcome = (_) => accepted(existed: true);

    final r = await uploader().run('u1');

    expect(r.uploaded, 1);
    expect(await store.list('u1'), isEmpty);
  });

  test('입력 전·거절된 항목은 보내지 않는다', () async {
    await item(status: CatchBoxStatus.draft);
    await item(status: CatchBoxStatus.rejected);

    await uploader().run('u1', force: true);

    expect(api.requests, isEmpty);
    expect((await store.list('u1')).length, 2);
  });

  test('다른 계정 항목은 보내지 않는다', () async {
    await item(user: 'u2');

    await uploader().run('u1', force: true);

    expect(api.requests, isEmpty);
    expect((await store.list('u2')).single.status, CatchBoxStatus.queued);
  });

  test('리그 마감 거절은 rejected 로 남고 다음 실행에서도 보내지 않는다', () async {
    final it = await item();
    api.outcome = (_) => const SubmitRejected(CatchRejectReason.leagueClosed);
    final u = uploader();

    final r = await u.run('u1');
    await u.run('u1', force: true);

    final saved = await reload(it);
    expect(saved.status, CatchBoxStatus.rejected);
    expect(saved.rejectReason, CatchRejectReason.leagueClosed);
    expect(api.requests.length, 1);
    expect(r.rejected, 1);
  });

  // 2026-12-20: 리그 시작 전에 찍은 사진은 리그 조과가 아니다(반칙). 시작되길
  // 기다렸다 다시 보내지 않고 바로 거절로 남긴다 — 보관함에서 개인 기록으로
  // 옮길 수 있다.
  test('리그 시작 전에 찍은 사진은 rejected 로 남고 다시 보내지 않는다', () async {
    final it = await item();
    api.outcome = (_) => const SubmitRejected(CatchRejectReason.notStarted);
    final u = uploader();

    final r = await u.run('u1');
    now = start.add(const Duration(minutes: 5));
    await u.run('u1', force: true);

    final saved = await reload(it);
    expect(saved.status, CatchBoxStatus.rejected);
    expect(saved.rejectReason, CatchRejectReason.notStarted);
    expect(saved.nextAttemptAt, isNull);
    expect(api.requests.length, 1);
    expect((r.rejected, r.failed), (1, 0));
    expect(await u.nextRetryIn('u1'), isNull);
  });

  // 2026-12-16: 인터넷이 돌아오면 늦어도 1분 안에 다시 보낸다(리그가 닫히기
  // 전에 올라가게).
  test('backoffFor: 30초 다음부터는 1분에서 멈춘다', () {
    expect([for (var a = 1; a <= 6; a++) backoffFor(a)], const [
      Duration(seconds: 30),
      Duration(minutes: 1),
      Duration(minutes: 1),
      Duration(minutes: 1),
      Duration(minutes: 1),
      Duration(minutes: 1),
    ]);
  });

  test('force 는 간격을 무시한다', () async {
    final it = await item();
    await store.put(it.copyWith(
      status: CatchBoxStatus.failed,
      attempts: 3,
      nextAttemptAt: start.add(const Duration(minutes: 2)),
    ));
    final u = uploader();

    await u.run('u1');
    expect(api.requests, isEmpty);

    await u.run('u1', force: true);
    expect(api.requests.length, 1);
  });

  test('nextRetryIn: 가장 이른 재시도까지 남은 시간, 없으면 null', () async {
    final u = uploader();
    expect(await u.nextRetryIn('u1'), isNull);

    final a = await item();
    final b = await item();
    await store.put(a.copyWith(
        status: CatchBoxStatus.failed,
        nextAttemptAt: start.add(const Duration(minutes: 5))));
    await store.put(b.copyWith(
        status: CatchBoxStatus.failed,
        nextAttemptAt: start.add(const Duration(seconds: 30))));
    expect(await u.nextRetryIn('u1'), const Duration(seconds: 30));

    now = start.add(const Duration(minutes: 1));
    expect(await u.nextRetryIn('u1'), Duration.zero);
  });

  test('스톱워치·폰 시계 차이를 보낸다', () async {
    await item();

    await uploader().run('u1');

    final r = api.requests.single;
    expect(r.monoElapsedMs, 600000);
    expect(r.wallElapsedMs, 600000);
    expect(r.deviceCapturedAt, DateTime.fromMillisecondsSinceEpoch(w0));
    expect(r.leagueId, 'l1');
    expect(r.length, 45);
    expect(r.imageHash, hasLength(64));
  });

  test('스톱워치를 못 읽으면 monoElapsedMs 는 null 로 보낸다', () async {
    await item();

    await uploader(clock: FakeClock(null)).run('u1');

    expect(api.requests.single.monoElapsedMs, isNull);
    expect(api.requests.single.wallElapsedMs, 600000);
  });

  test('개인 기록: 좌표만 있으면 올릴 때 주소를 채운다', () async {
    await item(target: const CaptureTarget.personal(), lat: 36.9, lng: 127.4);

    final r = await uploader(geocode: (lat, lng) async => '충북 진천군').run('u1');

    expect(api.requests.single.location, '충북 진천군');
    expect(api.requests.single.leagueId, isNull);
    expect(r.personal, isTrue);
  });

  test('리그 조과도 좌표가 있으면 올릴 때 주소를 채운다 (2026-12-25)', () async {
    await item(
        target: CaptureTarget.league(_league), lat: 36.9, lng: 127.4);

    await uploader(geocode: (lat, lng) async => '충북 진천군').run('u1');

    expect(api.requests.single.location, '충북 진천군');
    expect(api.requests.single.leagueId, 'l1');
    expect(api.requests.single.lat, 36.9);
    expect(api.requests.single.lng, 127.4);
  });

  test('개인 기록: 사용자가 지운 주소(빈 값)는 다시 채우지 않고 주소 없이 보낸다', () async {
    final it =
        await item(target: const CaptureTarget.personal(), lat: 36.9, lng: 127.4);
    await store.put(it.copyWith(location: ''));
    var looked = 0;

    await uploader(geocode: (lat, lng) async {
      looked++;
      return '충북 진천군';
    }).run('u1');

    expect(looked, 0);
    expect(api.requests.single.location, isNull);
  });

  test('중간에 꺼져 uploading 으로 남은 항목도 다음 실행에서 보낸다', () async {
    await item(status: CatchBoxStatus.uploading);

    final r = await uploader().run('u1');

    expect(r.uploaded, 1);
    expect(await store.list('u1'), isEmpty);
  });

  test('run 중에 다시 부르면 겹치지 않고, 끝난 뒤 한 번 더 돈다', () async {
    final first = await item();
    api.gate = Completer<void>();
    final u = uploader();

    final run1 = u.run('u1');
    while (api.requests.isEmpty) {
      await Future<void>.delayed(const Duration(milliseconds: 1));
    }
    final second = await item(); // 첫 실행 중에 새로 입력을 마친 항목
    final run2 = u.run('u1');
    api.gate!.complete();
    await Future.wait([run1, run2]);

    expect(api.maxInFlight, 1);
    expect(api.requests.map((r) => r.captureId), [first.id, second.id]);
    expect(await store.list('u1'), isEmpty);
  });

  test('정지 계정 오류는 항목을 대기로 돌리고 밖으로 던진다', () async {
    final it = await item();
    api.submitError =
        const PostgrestException(message: '이용이 정지된 계정입니다.', code: '42501');

    await expectLater(uploader().run('u1'), throwsA(isA<PostgrestException>()));

    expect((await reload(it)).status, CatchBoxStatus.queued);
  });

  test('results 는 실행이 끝날 때 결과를 내보낸다', () async {
    await item();
    final u = uploader();
    final got = <UploadRunResult>[];
    final sub = u.results.listen(got.add);
    addTearDown(sub.cancel);

    await u.run('u1');
    await Future<void>.delayed(Duration.zero);

    expect(got.single.uploaded, 1);
  });

  test('placemarkText 는 연속 중복을 뺀다', () {
    expect(
      placemarkText(const Placemark(
          administrativeArea: '서울특별시',
          locality: '서울특별시',
          subLocality: '역삼동')),
      '서울특별시 역삼동',
    );
    expect(placemarkText(const Placemark()), isNull);
  });

  test('목록을 읽은 뒤 보관함에서 지워진 항목은 되살리지 않고 건너뛴다', () async {
    final a = await item();
    final b = await item();
    // 한 장을 올리는 사이 사용자가 보관함에서 다른 한 장을 지운다.
    api.onUpload = (id) async {
      if (api.uploads.length == 1) await store.remove(id == a.id ? b : a);
    };

    final r = await uploader().run('u1');

    expect(await store.list('u1'), isEmpty);
    expect(api.uploads, hasLength(1));
    expect(api.requests, hasLength(1));
    expect(r.uploaded, 1);
    expect(r.failed, 0);
  });

  test('보내는 사이 계정이 바뀌면 멈추고, 항목은 대기로 남아 그 계정이 다시 보낸다', () async {
    final a = await item();
    final b = await item();
    // 첫 장의 사진을 올리는 사이 로그아웃하고 다른 계정으로 들어온다.
    api.onUpload = (_) async => signedIn = 'u2';

    final r = await uploader().run('u1');

    expect(api.uploads, hasLength(1));
    expect(api.requests, isEmpty, reason: '다른 계정으로 글을 만들면 안 된다');
    expect((await reload(a)).status, CatchBoxStatus.queued);
    expect((await reload(b)).status, CatchBoxStatus.queued);
    expect(r.uploaded, 0);
    expect(r.failed, 0);

    signedIn = 'u1';
    api.onUpload = null;
    final again = await uploader().run('u1');
    expect(again.uploaded, 2);
    expect(api.uploads, hasLength(2), reason: '올려 둔 사진은 다시 올리지 않는다');
  });

  test('로그인한 계정의 항목이 아니면 아무것도 보내지 않는다', () async {
    final it = await item();
    signedIn = null;

    final r = await uploader().run('u1', force: true);

    expect(api.uploads, isEmpty);
    expect(api.requests, isEmpty);
    expect((await reload(it)).status, CatchBoxStatus.queued);
    expect(r.uploaded, 0);
  });

  test('보내는 중 로그아웃해서 난 권한 오류는 정지 계정으로 다루지 않는다', () async {
    final it = await item();
    api.onUpload = (_) async {
      signedIn = null;
      throw const StorageException(
          'new row violates row-level security policy',
          statusCode: '403');
    };

    final r = await uploader().run('u1'); // 정지 처리(밖으로 던지기)를 하지 않는다

    expect(api.requests, isEmpty);
    expect((await reload(it)).status, CatchBoxStatus.queued);
    expect(r.failed, 0);
  });

  test('촬영 시각을 확인 못해 보류로 들어간 조과는 올린 것으로 세고 held 로도 센다', () async {
    final heldOne = await item();
    await item();
    api.outcome = (r) => r.captureId == heldOne.id
        ? SubmitAccepted(
            postId: 'post-h',
            reviewStatus: 'held',
            captureVerified: false,
            capturedAt: DateTime.utc(2026, 12, 14, 6, 32),
            existed: false,
          )
        : accepted();

    final r = await uploader().run('u1');

    expect(r.uploaded, 2);
    expect(r.held, 1);
    expect(await store.list('u1'), isEmpty);
  });
}
