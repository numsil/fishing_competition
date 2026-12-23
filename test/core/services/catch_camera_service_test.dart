import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:fishing_competition/core/services/capture_clock.dart';
import 'package:fishing_competition/core/services/catch_camera_service.dart';

/// 도장을 찍을 때 플랫폼 채널 대신 쓰는 시계.
class _Clock implements MonotonicClock {
  const _Clock();

  @override
  Future<int> elapsedMs() async => 1000;
}

void main() {
  final now = DateTime.utc(2026, 11, 28, 8, 0);
  final photo = File('/tmp/lost.jpg');
  const stamp = CaptureStamp(monoMs: 5000, wallMs: 1764316800000);
  PendingCapture league({Duration ago = Duration.zero}) => PendingCapture(
        kind: CatchKind.league,
        leagueId: 'league-1',
        at: now.subtract(ago),
      );

  group('matchLostCapture', () {
    test('기록과 유실 사진이 모두 있으면 짝짓는다', () {
      final r = matchLostCapture(capture: league(), lostFile: photo, now: now, stamp: stamp);
      expect(r, isNotNull);
      expect(r!.capture.kind, CatchKind.league);
      expect(r.capture.leagueId, 'league-1');
      expect(r.file.path, photo.path);
    });

    test('유실 사진이 없으면 null (촬영 취소)', () {
      expect(matchLostCapture(capture: league(), lostFile: null, now: now, stamp: stamp), isNull);
    });

    test('기록이 없으면 null — 기록 없는 유실 사진(예: 갤러리)은 조과로 쓰지 않는다', () {
      expect(matchLostCapture(capture: null, lostFile: photo, now: now, stamp: stamp), isNull);
    });

    test('30분 이내 기록은 유효', () {
      final r = matchLostCapture(
          capture: league(ago: const Duration(minutes: 30)), lostFile: photo, now: now, stamp: stamp);
      expect(r, isNotNull);
    });

    test('30분이 지난 기록은 무효', () {
      final r = matchLostCapture(
          capture: league(ago: const Duration(minutes: 31)), lostFile: photo, now: now, stamp: stamp);
      expect(r, isNull);
    });

    test('복구한 사진에는 넘겨준 복구 순간의 도장이 붙는다', () {
      // 앱이 종료됐다 켜진 경우 촬영 순간은 복구한 순간으로 친다(늦어지는 쪽이 안전).
      const recoveredAt = CaptureStamp(monoMs: 777000, wallMs: 1764317000000);
      final r = matchLostCapture(
          capture: league(), lostFile: photo, now: now, stamp: recoveredAt);
      expect(r!.stamp.wallMs, 1764317000000);
      expect(r.stamp.monoMs, 777000);
    });

    test('미래 시각 기록(기기 시각 조작)은 무효', () {
      final r = matchLostCapture(
          capture: league(ago: const Duration(minutes: -5)), lostFile: photo, now: now, stamp: stamp);
      expect(r, isNull);
    });
  });

  group('PendingCapture JSON', () {
    test('왕복 변환', () {
      final c = league();
      final back = PendingCapture.fromJson(c.toJson())!;
      expect(back.kind, c.kind);
      expect(back.leagueId, c.leagueId);
      expect(back.at, c.at);
    });

    test('개인 조과는 leagueId 없이 유효', () {
      final c = PendingCapture(kind: CatchKind.personal, at: now);
      expect(PendingCapture.fromJson(c.toJson())?.kind, CatchKind.personal);
    });

    test('리그 조과인데 leagueId 가 없으면 무효', () {
      expect(
        PendingCapture.fromJson({'kind': 'league', 'league_id': null, 'at': now.toIso8601String()}),
        isNull,
      );
    });

    test('알 수 없는 종류나 깨진 시각은 무효', () {
      expect(PendingCapture.fromJson({'kind': 'video', 'at': now.toIso8601String()}), isNull);
      expect(PendingCapture.fromJson({'kind': 'personal', 'at': 'nope'}), isNull);
    });
  });

  group('PendingCaptureStore', () {
    late Directory dir;
    late PendingCaptureStore store;

    setUp(() async {
      dir = await Directory.systemTemp.createTemp('catch_camera_test');
      store = PendingCaptureStore(directory: () async => dir);
    });

    tearDown(() async {
      if (await dir.exists()) await dir.delete(recursive: true);
    });

    test('쓰기 → 읽기 → 지우기', () async {
      expect(await store.read(), isNull);
      await store.write(league());
      expect((await store.read())?.leagueId, 'league-1');
      await store.clear();
      expect(await store.read(), isNull);
    });

    test('깨진 파일은 null', () async {
      await File('${dir.path}/pending_catch_capture.json').writeAsString('{not json');
      expect(await store.read(), isNull);
    });
  });

  // 2026-12-16: 안드로이드에서 글쓰기 카메라 사이 앱이 꺼져도 찍던 사진·동영상을
  // 사진첩에 남긴다. 조과 보관함에는 넣지 않는다(부정행위 방지 그대로).
  group('matchLostFeedMedia — 글쓰기 카메라에서 찍던 것', () {
    final lostPhoto = LostMedia(file: photo, isVideo: false);

    test('표시와 되찾은 사진이 있으면 사진첩에 저장할 대상', () {
      final r = matchLostFeedMedia(openedAt: now, lost: lostPhoto, now: now);
      expect(r?.file.path, photo.path);
      expect(r?.isVideo, isFalse);
    });

    test('동영상도 대상', () {
      final r = matchLostFeedMedia(
          openedAt: now,
          lost: LostMedia(file: File('/tmp/lost.mp4'), isVideo: true),
          now: now);
      expect(r?.isVideo, isTrue);
    });

    test('표시가 없으면 null — 사진첩에서 고른 것일 수 있다(이미 사진첩에 있다)', () {
      expect(
          matchLostFeedMedia(openedAt: null, lost: lostPhoto, now: now), isNull);
    });

    test('30분이 지난 표시는 무효', () {
      expect(
          matchLostFeedMedia(
              openedAt: now.subtract(const Duration(minutes: 31)),
              lost: lostPhoto,
              now: now),
          isNull);
    });

    test('미래 시각 표시는 무효', () {
      expect(
          matchLostFeedMedia(
              openedAt: now.add(const Duration(minutes: 5)),
              lost: lostPhoto,
              now: now),
          isNull);
    });
  });

  group('FeedCameraMarker', () {
    late Directory dir;
    late FeedCameraMarker marker;

    setUp(() async {
      dir = await Directory.systemTemp.createTemp('feed_marker_test');
      marker = FeedCameraMarker(directory: () async => dir);
    });

    tearDown(() async {
      if (await dir.exists()) await dir.delete(recursive: true);
    });

    test('쓰기 → 읽기 → 지우기', () async {
      expect(await marker.read(), isNull);
      await marker.write(now);
      expect(await marker.read(), now);
      await marker.clear();
      expect(await marker.read(), isNull);
    });

    test('깨진 파일은 null', () async {
      await File('${dir.path}/pending_feed_camera.json').writeAsString('{not json');
      expect(await marker.read(), isNull);
    });
  });

  group('CatchCamera — 글쓰기 카메라 열기와 되찾기', () {
    late Directory dir;
    LostMedia? lost;
    final defaultReader = CatchCamera.lostMediaReader;

    setUp(() async {
      dir = await Directory.systemTemp.createTemp('recover_test');
      CatchCamera.store = PendingCaptureStore(directory: () async => dir);
      CatchCamera.feedMarker = FeedCameraMarker(directory: () async => dir);
      CatchCamera.lostMediaReader = () async => lost;
      CatchCamera.clock = const _Clock();
      CatchCamera.debugReset();
      lost = null;
    });

    tearDown(() async {
      CatchCamera.store = PendingCaptureStore();
      CatchCamera.feedMarker = FeedCameraMarker();
      CatchCamera.lostMediaReader = defaultReader;
      CatchCamera.clock = const PlatformMonotonicClock();
      if (await dir.exists()) await dir.delete(recursive: true);
    });

    test('openFeedCamera: 카메라가 열려 있는 동안만 표시가 있다', () async {
      DateTime? during;
      final out = await CatchCamera.openFeedCamera(() async {
        during = await CatchCamera.feedMarker.read();
        return 'shot';
      });
      expect(out, 'shot');
      expect(during, isNotNull);
      expect(await CatchCamera.feedMarker.read(), isNull);
    });

    test('openFeedCamera: 카메라가 실패해도 표시를 지운다', () async {
      await expectLater(
        CatchCamera.openFeedCamera<String>(() async => throw StateError('x')),
        throwsStateError,
      );
      expect(await CatchCamera.feedMarker.read(), isNull);
    });

    test('recover: 조과 촬영 기록과 되찾은 사진 → 보관함으로', () async {
      await CatchCamera.store
          .write(PendingCapture(kind: CatchKind.personal, at: DateTime.now()));
      lost = LostMedia(file: photo, isVideo: false);

      final r = await CatchCamera.recover();

      expect(r, isA<RecoveredCapture>());
      expect((r as RecoveredCapture).file.path, photo.path);
      expect(await CatchCamera.store.read(), isNull);
    });

    test('recover: 글쓰기 카메라 표시와 되찾은 동영상 → 사진첩으로', () async {
      await CatchCamera.feedMarker.write(DateTime.now());
      lost = LostMedia(file: File('/tmp/lost.mp4'), isVideo: true);

      final r = await CatchCamera.recover();

      expect(r, isA<RecoveredFeedMedia>());
      expect((r as RecoveredFeedMedia).isVideo, isTrue);
      expect(await CatchCamera.feedMarker.read(), isNull);
    });

    test('recover: 조과 기록이 있어도 동영상은 조과로 쓰지 않는다', () async {
      await CatchCamera.store
          .write(PendingCapture(kind: CatchKind.personal, at: DateTime.now()));
      lost = LostMedia(file: File('/tmp/lost.mp4'), isVideo: true);

      expect(await CatchCamera.recover(), isNull);
    });

    test('recover: 기록도 표시도 없으면 버린다(사진첩에서 고른 것)', () async {
      lost = LostMedia(file: photo, isVideo: false);

      expect(await CatchCamera.recover(), isNull);
    });

    test('recover: 앱을 켠 뒤 한 번만 돈다', () async {
      await CatchCamera.feedMarker.write(DateTime.now());
      lost = LostMedia(file: photo, isVideo: false);
      expect(await CatchCamera.recover(), isNotNull);

      await CatchCamera.feedMarker.write(DateTime.now());
      expect(await CatchCamera.recover(), isNull);
    });
  });
}
