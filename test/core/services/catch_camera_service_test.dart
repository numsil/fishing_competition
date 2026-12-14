import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:fishing_competition/core/services/capture_clock.dart';
import 'package:fishing_competition/core/services/catch_camera_service.dart';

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
}
