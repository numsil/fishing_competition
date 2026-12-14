import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';

import '../../../core/services/capture_clock.dart';
import '../../../core/services/catch_camera_service.dart';
import '../../../core/utils/banned_error_handler.dart';
import '../../../core/utils/image_hash.dart';
import 'catch_box_item.dart';
import 'catch_box_store.dart';
import 'catch_submit_repository.dart';

/// 실패한 뒤 다시 보내기까지 기다리는 시간. 앱이 켜져 있는 동안만 돈다.
Duration backoffFor(int attempts) => switch (attempts) {
      <= 1 => const Duration(seconds: 30),
      2 => const Duration(minutes: 1),
      3 => const Duration(minutes: 2),
      4 => const Duration(minutes: 5),
      _ => const Duration(minutes: 10),
    };

/// 한 번 실행한 결과. 메인 화면이 안내와 새로고침에 쓴다.
@immutable
class UploadRunResult {
  const UploadRunResult({
    required this.uploaded,
    required this.leagueIds,
    required this.personal,
    required this.rejected,
    required this.failed,
    this.held = 0,
  });

  final int uploaded;

  /// 올린 리그 조과의 리그들 (순위·상세 새로고침용).
  final Set<String> leagueIds;

  /// 개인 기록을 하나라도 올렸는가.
  final bool personal;
  final int rejected;
  final int failed;

  /// 올린 것 가운데 촬영 시각을 확인하지 못해 보류(held)로 들어간 리그
  /// 조과. 호스트가 풀어 줘야 순위에 든다.
  final int held;

  static const empty = UploadRunResult(
      uploaded: 0, leagueIds: {}, personal: false, rejected: 0, failed: 0);

  UploadRunResult _plus(UploadRunResult o) => UploadRunResult(
        uploaded: uploaded + o.uploaded,
        leagueIds: {...leagueIds, ...o.leagueIds},
        personal: personal || o.personal,
        rejected: rejected + o.rejected,
        failed: failed + o.failed,
        held: held + o.held,
      );
}

/// 업로드 성공 뒤 갤러리에 워터마크 사본을 남기는 쪽.
abstract interface class GalleryCopier {
  Future<void> saveCopy(CatchBoxItem item, File photo, SubmitAccepted accepted);
}

/// 사본을 만들지 않는다 (Task 14 전까지의 기본값).
class NoGalleryCopy implements GalleryCopier {
  const NoGalleryCopy();
  @override
  Future<void> saveCopy(
      CatchBoxItem item, File photo, SubmitAccepted accepted) async {}
}

typedef ReverseGeocoder = Future<String?> Function(double lat, double lng);

/// 보내는 사이 로그인한 계정이 바뀌었다(로그아웃 포함). 이번 실행을 멈춘다.
class _AccountChanged implements Exception {
  const _AccountChanged();
}

/// 보관함을 한 장씩 올린다 (스펙 §5-3).
///
/// 서버가 받았다고 답하기 전에는 폰에서 아무것도 지우지 않는다. 같은
/// 조과가 두 번 가도 촬영 ID 로 서버가 한 건만 남긴다.
class CatchBoxUploader {
  CatchBoxUploader({
    required CatchBoxStore store,
    required CatchSubmitApi api,
    required MonotonicClock clock,
    required GalleryCopier gallery,
    required ReverseGeocoder geocode,
    required String? Function() currentUserId,
    DateTime Function() now = DateTime.now,
  })  : _store = store,
        _api = api,
        _clock = clock,
        _gallery = gallery,
        _geocode = geocode,
        _currentUserId = currentUserId,
        _now = now;

  final CatchBoxStore _store;
  final CatchSubmitApi _api;
  final MonotonicClock _clock;
  final GalleryCopier _gallery;
  final ReverseGeocoder _geocode;

  /// 지금 로그인한 계정. 보내는 사이 바뀌면 멈춘다(다른 계정 이름으로
  /// 글을 만들거나 로그아웃을 정지로 오해하지 않게).
  final String? Function() _currentUserId;
  final DateTime Function() _now;

  final StreamController<UploadRunResult> _results =
      StreamController<UploadRunResult>.broadcast();

  Future<UploadRunResult>? _running;
  bool _again = false;
  bool _againForce = false;
  String? _againUser;

  /// 실행이 끝날 때마다 결과를 내보낸다.
  Stream<UploadRunResult> get results => _results.stream;

  /// 보낼 항목을 한 장씩 보낸다. 실행 중에 또 불리면 겹치지 않고, 지금
  /// 실행이 끝난 뒤 한 번 더 돈다.
  Future<UploadRunResult> run(String userId, {bool force = false}) {
    final running = _running;
    if (running != null) {
      _again = true;
      _againForce = _againForce || force;
      _againUser = userId;
      return running;
    }
    final next = _loop(userId, force);
    _running = next;
    next.whenComplete(() => _running = null).ignore();
    return next;
  }

  Future<UploadRunResult> _loop(String userId, bool force) async {
    var total = UploadRunResult.empty;
    var user = userId;
    var f = force;
    while (true) {
      _again = false;
      total = total._plus(await _pass(user, f));
      if (!_again) break;
      user = _againUser ?? user;
      f = _againForce;
      _againForce = false;
      _againUser = null;
    }
    _results.add(total);
    return total;
  }

  bool _due(CatchBoxItem i, DateTime now, bool force) {
    if (i.status == CatchBoxStatus.draft ||
        i.status == CatchBoxStatus.rejected) {
      return false;
    }
    final next = i.nextAttemptAt;
    return force || next == null || !next.isAfter(now);
  }

  Future<UploadRunResult> _pass(String userId, bool force) async {
    var total = UploadRunResult.empty;
    final items = await _store.list(userId);
    for (final item in items) {
      if (_currentUserId() != userId) break;
      if (!_due(item, _now(), force)) continue;
      try {
        total = total._plus(await _send(item, force));
      } on _AccountChanged {
        break;
      }
    }
    return total;
  }

  Future<UploadRunResult> _send(CatchBoxItem item, bool force) async {
    // 목록을 읽은 뒤 사용자가 보관함에서 지웠거나 바꿨을 수 있다. 지금
    // 저장된 내용으로 '올리는 중'을 적고, 없거나 더는 보낼 때가 아니면
    // 건너뛴다(지워진 항목을 되살리지 않는다).
    var due = false;
    final started = await _store.update(item, (cur) {
      if (!_due(cur, _now(), force)) return cur;
      due = true;
      return cur.copyWith(status: CatchBoxStatus.uploading);
    });
    if (started == null || !due) return UploadRunResult.empty;
    var it = started;
    try {
      final photo = await _store.photoOf(it);
      if (it.imageHash == null) {
        it = it.copyWith(imageHash: await computeImageHash(photo));
        await _store.put(it);
      }
      if (it.uploadedImageUrl == null) {
        final url = await _api.uploadPhoto(
            userId: it.userId, captureId: it.id, photo: photo);
        it = it.copyWith(uploadedImageUrl: url);
        await _store.put(it);
      }
      final lat = it.lat;
      final lng = it.lng;
      // 주소 글자를 정한 적이 없을 때(null)만 채운다. 빈 값('')은 사용자가
      // 보이던 주소를 지운 것이라 주소 없이 보낸다.
      if (it.kind == CatchKind.personal &&
          it.location == null &&
          lat != null &&
          lng != null) {
        final text = await _geocode(lat, lng);
        if (text != null && text.isNotEmpty) {
          it = it.copyWith(location: text);
          await _store.put(it);
        }
      }

      final elapsed =
          elapsedSince(it.stamp, await CaptureStamp.take(_clock, wall: _now));
      // 글은 지금 로그인한 계정 이름으로 만들어진다.
      if (_currentUserId() != it.userId) throw const _AccountChanged();
      final outcome = await _api.submit(CatchSubmitRequest(
        captureId: it.id,
        leagueId: it.leagueId,
        imageUrl: it.uploadedImageUrl!,
        imageHash: it.imageHash!,
        aspectRatio: it.aspectRatio,
        length: it.length,
        weight: it.weight,
        caption: it.caption,
        location: (it.location?.trim().isEmpty ?? true) ? null : it.location,
        lat: it.lat,
        lng: it.lng,
        monoElapsedMs: elapsed.monoMs,
        wallElapsedMs: elapsed.wallMs,
        deviceCapturedAt: it.stamp.deviceTime,
      ));

      switch (outcome) {
        case SubmitAccepted():
          try {
            await _gallery.saveCopy(it, photo, outcome);
          } catch (e) {
            debugPrint('[CatchBox] 갤러리 사본 실패(무시): $e');
          }
          await _store.remove(it);
          return UploadRunResult(
            uploaded: 1,
            leagueIds: {if (it.leagueId != null) it.leagueId!},
            personal: it.kind == CatchKind.personal,
            rejected: 0,
            failed: 0,
            held: outcome.reviewStatus == 'held' ? 1 : 0,
          );
        case SubmitRejected(reason: CatchRejectReason.notStarted):
          // 모집 중 리그: 시작되면 받는다. 시간을 두고 다시 보낸다.
          await _store.put(_failed(it, reason: CatchRejectReason.notStarted));
          return const UploadRunResult(
              uploaded: 0, leagueIds: {}, personal: false, rejected: 0, failed: 1);
        case SubmitRejected(:final reason):
          await _store.put(it.copyWith(
              status: CatchBoxStatus.rejected, rejectReason: reason));
          return const UploadRunResult(
              uploaded: 0, leagueIds: {}, personal: false, rejected: 1, failed: 0);
      }
    } catch (e) {
      if (e is _AccountChanged || _currentUserId() != it.userId) {
        // 로그아웃·계정 전환으로 난 권한 오류는 정지가 아니다. 그 계정이
        // 다시 들어오면 이어서 보낸다(올려 둔 사진 주소는 남긴다).
        await _store.put(it.copyWith(status: CatchBoxStatus.queued));
        throw const _AccountChanged();
      }
      if (isBannedWriteError(e)) {
        await _store.put(it.copyWith(status: CatchBoxStatus.queued));
        rethrow;
      }
      debugPrint('[CatchBox] 업로드 실패, 나중에 다시: $e');
      await _store.put(_failed(it, reason: it.rejectReason));
      return const UploadRunResult(
          uploaded: 0, leagueIds: {}, personal: false, rejected: 0, failed: 1);
    }
  }

  CatchBoxItem _failed(CatchBoxItem it, {CatchRejectReason? reason}) {
    final attempts = it.attempts + 1;
    return it.copyWith(
      status: CatchBoxStatus.failed,
      attempts: attempts,
      nextAttemptAt: _now().add(backoffFor(attempts)),
      rejectReason: reason,
    );
  }

  /// 가장 이른 재시도까지 남은 시간. 기다리는 항목이 없으면 null.
  Future<Duration?> nextRetryIn(String userId) async {
    DateTime? earliest;
    for (final i in await _store.list(userId)) {
      final next = i.nextAttemptAt;
      if (i.status != CatchBoxStatus.failed || next == null) continue;
      if (earliest == null || next.isBefore(earliest)) earliest = next;
    }
    if (earliest == null) return null;
    final left = earliest.difference(_now());
    return left.isNegative ? Duration.zero : left;
  }
}
