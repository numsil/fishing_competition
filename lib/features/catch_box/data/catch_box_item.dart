// ignore_for_file: invalid_annotation_target
import 'dart:math';

import 'package:freezed_annotation/freezed_annotation.dart';

import '../../../core/services/capture_clock.dart';
import '../../../core/services/catch_camera_service.dart';
import '../../../core/utils/local_date_time.dart';
import 'capture_target.dart';

part 'catch_box_item.freezed.dart';
part 'catch_box_item.g.dart';

/// 보관함 항목의 상태.
///
/// - draft: 찍기만 했다. 길이(무게)를 입력해야 올라간다.
/// - queued: 입력을 마쳤다. 인터넷이 되면 올라간다.
/// - uploading: 올리는 중. 앱이 꺼져 남으면 다음 실행에서 다시 보낸다.
/// - failed: 실패. 시간을 두고 다시 보낸다.
/// - rejected: 서버가 거절했다. 자동으로 다시 보내지 않는다.
enum CatchBoxStatus { draft, queued, uploading, failed, rejected }

/// 서버(submit_catch)가 거절한 이유.
enum CatchRejectReason {
  notParticipant,
  notStarted,
  leagueClosed,
  outsideWindow,
  duplicatePhoto,
  invalidInput,
}

/// 보관함 항목 하나 = 낚스타 카메라로 찍은 조과 사진 한 장.
///
/// 사진은 보관함 폴더 안에 `{id}.jpg` 로 있고, 여기에는 **파일 이름만**
/// 적는다. iOS 는 앱 업데이트 때 앱 폴더 경로가 바뀌기 때문이다.
@freezed
abstract class CatchBoxItem with _$CatchBoxItem {
  const CatchBoxItem._();

  const factory CatchBoxItem({
    /// 촬영 ID. 서버에서도 같은 조과를 한 번만 받는 열쇠다.
    required String id,
    required String userId,
    required CatchKind kind,
    String? leagueId,
    String? leagueTitle,
    String? leagueRule,
    @LocalDateTimeNullableConverter() DateTime? leagueEndTime,
    required String photoFile,
    double? aspectRatio,
    int? monoAtCaptureMs,
    required int wallAtCaptureMs,
    double? length,
    double? weight,
    String? caption,
    double? lat,
    double? lng,
    String? location,
    @Default(CatchBoxStatus.draft) CatchBoxStatus status,
    CatchRejectReason? rejectReason,
    @Default(0) int attempts,
    @LocalDateTimeNullableConverter() DateTime? nextAttemptAt,
    String? imageHash,
    String? uploadedImageUrl,
  }) = _CatchBoxItem;

  factory CatchBoxItem.fromJson(Map<String, dynamic> json) =>
      _$CatchBoxItemFromJson(json);

  /// 찍은 순간의 도장.
  CaptureStamp get stamp =>
      CaptureStamp(monoMs: monoAtCaptureMs, wallMs: wallAtCaptureMs);

  CaptureTarget get target => CaptureTarget.stored(
        kind: kind,
        leagueId: leagueId,
        leagueTitle: leagueTitle,
        leagueRule: leagueRule,
        leagueEndTime: leagueEndTime,
      );

  /// 아직 올라가야 하는 항목 (입력 전 포함). 거절된 것만 아니다.
  bool get isPending => status != CatchBoxStatus.rejected;

  /// 들어갈 곳만 바꾼다. 사진·촬영 ID·도장·입력값은 그대로다.
  CatchBoxItem retarget(CaptureTarget t) => copyWith(
        kind: t.kind,
        leagueId: t.leagueId,
        leagueTitle: t.leagueTitle,
        leagueRule: t.leagueRule,
        leagueEndTime: t.leagueEndTime,
      );
}

/// 촬영 ID: `Random.secure()` 로 만든 UUID v4.
String newCaptureId() {
  final r = Random.secure();
  final b = List<int>.generate(16, (_) => r.nextInt(256));
  b[6] = (b[6] & 0x0f) | 0x40; // 버전 4
  b[8] = (b[8] & 0x3f) | 0x80; // RFC 4122 변형
  final h = b.map((x) => x.toRadixString(16).padLeft(2, '0')).join();
  return '${h.substring(0, 8)}-${h.substring(8, 12)}-${h.substring(12, 16)}-'
      '${h.substring(16, 20)}-${h.substring(20)}';
}
