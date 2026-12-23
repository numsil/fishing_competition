import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/utils/image_compress.dart';
import '../../../core/utils/storage_cleanup.dart';
import 'catch_box_item.dart';

/// submit_catch 의 답.
sealed class SubmitOutcome {
  const SubmitOutcome();
}

/// 서버가 받았다 (새로 만들었거나, 이미 받은 촬영 ID).
final class SubmitAccepted extends SubmitOutcome {
  const SubmitAccepted({
    required this.postId,
    required this.reviewStatus,
    required this.captureVerified,
    required this.capturedAt,
    required this.existed,
  });

  final String postId;

  /// approved | held | pending
  final String reviewStatus;
  final bool captureVerified;
  final DateTime capturedAt;

  /// 이미 받은 촬영 ID 였다 (응답만 잃은 재시도).
  final bool existed;
}

/// 서버가 거절했다. 자동으로 다시 보낼지는 [reason] 에 달렸다.
final class SubmitRejected extends SubmitOutcome {
  const SubmitRejected(this.reason);
  final CatchRejectReason reason;
}

const _reasons = {
  'not_participant': CatchRejectReason.notParticipant,
  'not_started': CatchRejectReason.notStarted,
  'league_closed': CatchRejectReason.leagueClosed,
  'outside_window': CatchRejectReason.outsideWindow,
  'duplicate_photo': CatchRejectReason.duplicatePhoto,
  'invalid_input': CatchRejectReason.invalidInput,
};

/// 모르는 값이면 [FormatException]. 업로더는 그 항목을 실패로 두고 다시 시도한다.
SubmitOutcome parseSubmitOutcome(Map<String, dynamic> json) {
  final result = json['result'];
  if (result == 'created' || result == 'exists') {
    final postId = json['post_id'];
    final reviewStatus = json['review_status'];
    final verified = json['capture_verified'];
    final capturedAt = json['captured_at'] is String
        ? DateTime.tryParse(json['captured_at'] as String)
        : null;
    if (postId is! String ||
        reviewStatus is! String ||
        verified is! bool ||
        capturedAt == null) {
      throw FormatException('submit_catch: 받은 답이 불완전하다', '$json');
    }
    return SubmitAccepted(
      postId: postId,
      reviewStatus: reviewStatus,
      captureVerified: verified,
      capturedAt: capturedAt,
      existed: result == 'exists',
    );
  }
  if (result == 'rejected') {
    final reason = _reasons[json['reason']];
    if (reason == null) {
      throw FormatException('submit_catch: 모르는 거절 이유', '$json');
    }
    return SubmitRejected(reason);
  }
  throw FormatException('submit_catch: 모르는 result', '$json');
}

/// submit_catch 에 보내는 값.
@immutable
class CatchSubmitRequest {
  const CatchSubmitRequest({
    required this.captureId,
    this.leagueId,
    required this.imageUrl,
    required this.imageHash,
    this.aspectRatio,
    this.length,
    this.weight,
    this.caption,
    this.location,
    this.lat,
    this.lng,
    this.monoElapsedMs,
    required this.wallElapsedMs,
    required this.deviceCapturedAt,
  });

  final String captureId;
  final String? leagueId;
  final String imageUrl;
  final String imageHash;
  final double? aspectRatio;
  final double? length;
  final double? weight;
  final String? caption;
  final String? location;
  final double? lat;
  final double? lng;

  /// 찍은 뒤 흐른 스톱워치 시간. 못 읽었으면 null.
  final int? monoElapsedMs;

  /// 찍은 뒤 흐른 폰 시계 시간.
  final int wallElapsedMs;

  /// 폰이 기록한 촬영 시각. 서버가 확인하지 못했을 때만 쓴다.
  final DateTime deviceCapturedAt;

  Map<String, dynamic> toParams() => {
        'p_capture_id': captureId,
        'p_league_id': leagueId,
        'p_image_url': imageUrl,
        'p_image_hash': imageHash,
        'p_aspect_ratio': aspectRatio,
        'p_length': length,
        'p_weight': weight,
        'p_caption': caption,
        'p_location': location,
        'p_lat': lat,
        'p_lng': lng,
        'p_mono_elapsed_ms': monoElapsedMs,
        'p_wall_elapsed_ms': wallElapsedMs,
        'p_device_captured_at': deviceCapturedAt.toUtc().toIso8601String(),
      };
}

/// 같은 이름의 사진이 저장소에 이미 있다는 오류인가.
///
/// 다시 시도할 때 사진을 덮어쓰지 않는다 — `post_images` 버킷에는 UPDATE
/// 정책이 없어서 upsert 가 실패한다. 이미 있으면 지난번에 올라간 것이다.
bool isStorageAlreadyExists(Object e) {
  if (e is! StorageException) return false;
  if (e.statusCode == '409') return true;
  final text = '${e.message} ${e.error ?? ''}';
  return text.contains('already exists') || text.contains('Duplicate');
}

/// 업로더가 쓰는 서버 쪽 동작. 테스트에서 바꿔 끼운다.
abstract interface class CatchSubmitApi {
  /// 사진을 올리고 공개 URL 을 돌려준다. 이미 있으면 같은 URL.
  Future<String> uploadPhoto({
    required String userId,
    required String captureId,
    required File photo,
  });

  Future<SubmitOutcome> submit(CatchSubmitRequest r);

  /// 올렸지만 글이 안 된 사진들을 한 번에 지운다. 실패해도 예외를 내지
  /// 않는다.
  Future<void> discardPhotos(List<String> imageUrls);

  /// 이 촬영 ID 들 중 서버에 글이 있는 것. 글을 만든 응답만 잃었을 때 그
  /// 글의 사진을 지우지 않으려고 쓴다. 여러 장이어도 한 번만 묻는다.
  /// 확인하지 못하면 예외를 낸다.
  Future<Set<String>> savedCaptureIds(List<String> captureIds);
}

class CatchSubmitRepository implements CatchSubmitApi {
  CatchSubmitRepository(this._client);

  final SupabaseClient _client;
  static const _bucket = 'post_images';

  @override
  Future<String> uploadPhoto({
    required String userId,
    required String captureId,
    required File photo,
  }) async {
    final path = 'posts/${userId}_$captureId.jpg';
    final storage = _client.storage.from(_bucket);
    final compressed = await compressForUpload(photo, maxDimension: 1280);
    try {
      await storage.upload(
        path,
        compressed,
        fileOptions: const FileOptions(
          contentType: 'image/jpeg',
          upsert: false,
          cacheControl: '31536000',
        ),
      );
    } catch (e) {
      if (!isStorageAlreadyExists(e)) rethrow;
    } finally {
      // 압축한 임시 파일만 지운다. 압축에 실패하면 원본(보관함 사진)이
      // 그대로 돌아오므로, 그때는 지우지 않는다.
      if (compressed.path != photo.path) {
        try {
          await compressed.delete();
        } catch (_) {}
      }
    }
    return storage.getPublicUrl(path);
  }

  @override
  Future<SubmitOutcome> submit(CatchSubmitRequest r) async {
    final res = await _client.rpc('submit_catch', params: r.toParams());
    if (res is! Map) {
      throw FormatException('submit_catch: 예상 밖의 답', '$res');
    }
    return parseSubmitOutcome(Map<String, dynamic>.from(res));
  }

  @override
  Future<void> discardPhotos(List<String> imageUrls) async {
    if (imageUrls.isEmpty) return;
    try {
      await removePostStorageFiles(_client, imageUrls: imageUrls);
    } catch (e) {
      debugPrint('[CatchSubmit] 사진 지우기 실패(무시): $e');
    }
  }

  @override
  Future<Set<String>> savedCaptureIds(List<String> captureIds) async {
    if (captureIds.isEmpty) return {};
    // capture_id 는 겹칠 수 없어서(posts_capture_id_unique) 한 ID 에 많아야
    // 한 줄이다.
    final rows = await _client
        .from('posts')
        .select('capture_id')
        .inFilter('capture_id', captureIds)
        .limit(captureIds.length);
    return {for (final r in rows) r['capture_id'] as String};
  }
}
