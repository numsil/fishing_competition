import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart'
    show StorageException, SupabaseClient;
import 'package:fishing_competition/features/catch_box/data/catch_box_item.dart';
import 'package:fishing_competition/features/catch_box/data/catch_submit_repository.dart';

void main() {
  group('parseSubmitOutcome', () {
    test('created/exists → SubmitAccepted', () {
      final created = parseSubmitOutcome({
        'result': 'created',
        'post_id': 'p1',
        'review_status': 'held',
        'capture_verified': false,
        'captured_at': '2026-12-13T21:32:05.5+00:00',
      });
      expect(created, isA<SubmitAccepted>());
      created as SubmitAccepted;
      expect(created.postId, 'p1');
      expect(created.reviewStatus, 'held');
      expect(created.captureVerified, isFalse);
      expect(created.capturedAt, DateTime.utc(2026, 12, 13, 21, 32, 5, 500));
      expect(created.existed, isFalse);

      final existed = parseSubmitOutcome({
        'result': 'exists',
        'post_id': 'p1',
        'review_status': 'approved',
        'capture_verified': true,
        'captured_at': '2026-12-13T21:32:00+00:00',
      }) as SubmitAccepted;
      expect(existed.existed, isTrue);
      expect(existed.captureVerified, isTrue);
      expect(existed.reviewStatus, 'approved');
    });

    test('거절 이유 6개를 모두 enum 으로 바꾼다', () {
      const want = {
        'not_participant': CatchRejectReason.notParticipant,
        'not_started': CatchRejectReason.notStarted,
        'league_closed': CatchRejectReason.leagueClosed,
        'outside_window': CatchRejectReason.outsideWindow,
        'duplicate_photo': CatchRejectReason.duplicatePhoto,
        'invalid_input': CatchRejectReason.invalidInput,
      };
      for (final e in want.entries) {
        final r = parseSubmitOutcome({'result': 'rejected', 'reason': e.key});
        expect((r as SubmitRejected).reason, e.value, reason: e.key);
      }
    });

    test('모르는 result 나 reason 은 FormatException', () {
      expect(() => parseSubmitOutcome({'result': 'maybe'}),
          throwsA(isA<FormatException>()));
      expect(() => parseSubmitOutcome({'result': 'rejected', 'reason': 'too_big'}),
          throwsA(isA<FormatException>()));
      expect(
          () => parseSubmitOutcome({'result': 'created', 'post_id': 'p1'}),
          throwsA(isA<FormatException>()));
    });
  });

  test('toParams: p_* 키 14개, 리그 없으면 p_league_id null, 시각은 UTC ISO', () {
    final r = CatchSubmitRequest(
      captureId: 'c1',
      imageUrl: 'https://x.invalid/posts/u1_c1.jpg',
      imageHash: 'ab' * 32,
      aspectRatio: 0.8,
      length: 38.5,
      caption: '메모',
      location: '충북 진천군',
      lat: 36.9,
      lng: 127.4,
      monoElapsedMs: 600000,
      wallElapsedMs: 600400,
      deviceCapturedAt: DateTime.utc(2026, 12, 13, 21, 32),
    );
    expect(r.toParams(), {
      'p_capture_id': 'c1',
      'p_league_id': null,
      'p_image_url': 'https://x.invalid/posts/u1_c1.jpg',
      'p_image_hash': 'ab' * 32,
      'p_aspect_ratio': 0.8,
      'p_length': 38.5,
      'p_weight': null,
      'p_caption': '메모',
      'p_location': '충북 진천군',
      'p_lat': 36.9,
      'p_lng': 127.4,
      'p_mono_elapsed_ms': 600000,
      'p_wall_elapsed_ms': 600400,
      'p_device_captured_at': '2026-12-13T21:32:00.000Z',
    });
    final local = CatchSubmitRequest(
      captureId: 'c2',
      leagueId: 'l1',
      imageUrl: 'u',
      imageHash: 'h',
      wallElapsedMs: 0,
      deviceCapturedAt: DateTime.utc(2026, 12, 13, 21, 32).toLocal(),
    ).toParams();
    expect(local['p_league_id'], 'l1');
    expect(local['p_mono_elapsed_ms'], isNull);
    expect(local['p_device_captured_at'], '2026-12-13T21:32:00.000Z');
  });

  // 2026-12-15 여러 장 지우기: 묻을 촬영 ID 가 없으면 서버를 부르지 않는다.
  // 없는 주소로 만든 저장소라 서버를 부르면 실패한다.
  test('savedCaptureIds: 빈 목록이면 서버를 부르지 않고 빈 모음', () async {
    final repo =
        CatchSubmitRepository(SupabaseClient('https://x.invalid', 'anon'));
    expect(await repo.savedCaptureIds(const []), isEmpty);
  });

  test('isStorageAlreadyExists: 409 는 true, 400 다른 메시지·일반 예외는 false', () {
    expect(isStorageAlreadyExists(const StorageException('x', statusCode: '409')),
        isTrue);
    expect(
        isStorageAlreadyExists(const StorageException('The resource already exists',
            error: 'Duplicate', statusCode: '400')),
        isTrue);
    expect(
        isStorageAlreadyExists(
            const StorageException('Invalid key', statusCode: '400')),
        isFalse);
    expect(isStorageAlreadyExists(Exception('Duplicate key in posts')), isFalse);
    expect(isStorageAlreadyExists(const StorageException('timeout')), isFalse);
  });
}
