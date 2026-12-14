import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:fishing_competition/core/services/catch_camera_service.dart';
import 'package:fishing_competition/features/catch_box/data/capture_target.dart';
import 'package:fishing_competition/features/catch_box/data/catch_box_item.dart';

CatchBoxItem _full() => CatchBoxItem(
      id: '3f2b8c1e-0d4a-4b6e-9a7c-5e1d2f3a4b5c',
      userId: 'u1',
      kind: CatchKind.league,
      leagueId: 'l1',
      leagueTitle: '백곡지 리그',
      leagueRule: '무게',
      leagueEndTime: DateTime(2026, 12, 14, 18, 0),
      photoFile: '3f2b8c1e-0d4a-4b6e-9a7c-5e1d2f3a4b5c.jpg',
      aspectRatio: 0.75,
      monoAtCaptureMs: 86400000,
      wallAtCaptureMs: 1765700000000,
      length: 45.5,
      weight: 1250,
      caption: '아침 입질',
      lat: 36.9,
      lng: 127.4,
      location: '충북 진천군',
      status: CatchBoxStatus.failed,
      rejectReason: CatchRejectReason.notStarted,
      attempts: 3,
      nextAttemptAt: DateTime(2026, 12, 14, 7, 30),
      imageHash: 'ab' * 32,
      uploadedImageUrl: 'https://x.invalid/posts/u1_3f2b.jpg',
    );

void main() {
  test('JSON 왕복', () {
    final item = _full();
    final back = CatchBoxItem.fromJson(
        jsonDecode(jsonEncode(item.toJson())) as Map<String, dynamic>);
    expect(back, item);
    expect(back.status, CatchBoxStatus.failed);
    expect(back.rejectReason, CatchRejectReason.notStarted);
    expect(back.leagueEndTime, DateTime(2026, 12, 14, 18, 0));
    expect(back.nextAttemptAt, DateTime(2026, 12, 14, 7, 30));
  });

  test('retarget 은 종류와 리그 칸만 바꾼다', () {
    final moved = _full().retarget(const CaptureTarget.personal());
    expect(moved.kind, CatchKind.personal);
    expect(moved.leagueId, isNull);
    expect(moved.leagueTitle, isNull);
    expect(moved.leagueRule, isNull);
    expect(moved.leagueEndTime, isNull);
    // 나머지는 그대로다: 같은 사진, 같은 촬영 ID, 같은 도장, 같은 입력값.
    expect(moved.id, _full().id);
    expect(moved.length, 45.5);
    expect(moved.stamp.monoMs, 86400000);
    expect(moved.stamp.wallMs, 1765700000000);
    expect(moved.photoFile, _full().photoFile);
    expect(moved.target.label, '개인 기록');
  });

  test('target 은 항목의 리그 칸으로 되살아난다', () {
    final t = _full().target;
    expect(t.kind, CatchKind.league);
    expect(t.leagueId, 'l1');
    expect(t.label, '백곡지 리그');
    expect(t.isWeightRule, isTrue);
  });

  test('isPending 은 거절된 것만 아니다', () {
    for (final s in CatchBoxStatus.values) {
      expect(_full().copyWith(status: s).isPending, s != CatchBoxStatus.rejected,
          reason: s.name);
    }
  });

  test('newCaptureId 는 UUID v4 형식이고 매번 다르다', () {
    final v4 = RegExp(
        r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$');
    final ids = List.generate(200, (_) => newCaptureId());
    for (final id in ids) {
      expect(v4.hasMatch(id), isTrue, reason: id);
    }
    expect(ids.toSet().length, 200);
  });
}
