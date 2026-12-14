// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'catch_box_item.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

_CatchBoxItem _$CatchBoxItemFromJson(Map<String, dynamic> json) =>
    _CatchBoxItem(
      id: json['id'] as String,
      userId: json['userId'] as String,
      kind: $enumDecode(_$CatchKindEnumMap, json['kind']),
      leagueId: json['leagueId'] as String?,
      leagueTitle: json['leagueTitle'] as String?,
      leagueRule: json['leagueRule'] as String?,
      leagueEndTime: const LocalDateTimeNullableConverter().fromJson(
        json['leagueEndTime'] as String?,
      ),
      photoFile: json['photoFile'] as String,
      aspectRatio: (json['aspectRatio'] as num?)?.toDouble(),
      monoAtCaptureMs: (json['monoAtCaptureMs'] as num?)?.toInt(),
      wallAtCaptureMs: (json['wallAtCaptureMs'] as num).toInt(),
      length: (json['length'] as num?)?.toDouble(),
      weight: (json['weight'] as num?)?.toDouble(),
      caption: json['caption'] as String?,
      lat: (json['lat'] as num?)?.toDouble(),
      lng: (json['lng'] as num?)?.toDouble(),
      location: json['location'] as String?,
      status:
          $enumDecodeNullable(_$CatchBoxStatusEnumMap, json['status']) ??
          CatchBoxStatus.draft,
      rejectReason: $enumDecodeNullable(
        _$CatchRejectReasonEnumMap,
        json['rejectReason'],
      ),
      attempts: (json['attempts'] as num?)?.toInt() ?? 0,
      nextAttemptAt: const LocalDateTimeNullableConverter().fromJson(
        json['nextAttemptAt'] as String?,
      ),
      imageHash: json['imageHash'] as String?,
      uploadedImageUrl: json['uploadedImageUrl'] as String?,
    );

Map<String, dynamic> _$CatchBoxItemToJson(_CatchBoxItem instance) =>
    <String, dynamic>{
      'id': instance.id,
      'userId': instance.userId,
      'kind': _$CatchKindEnumMap[instance.kind]!,
      'leagueId': instance.leagueId,
      'leagueTitle': instance.leagueTitle,
      'leagueRule': instance.leagueRule,
      'leagueEndTime': const LocalDateTimeNullableConverter().toJson(
        instance.leagueEndTime,
      ),
      'photoFile': instance.photoFile,
      'aspectRatio': instance.aspectRatio,
      'monoAtCaptureMs': instance.monoAtCaptureMs,
      'wallAtCaptureMs': instance.wallAtCaptureMs,
      'length': instance.length,
      'weight': instance.weight,
      'caption': instance.caption,
      'lat': instance.lat,
      'lng': instance.lng,
      'location': instance.location,
      'status': _$CatchBoxStatusEnumMap[instance.status]!,
      'rejectReason': _$CatchRejectReasonEnumMap[instance.rejectReason],
      'attempts': instance.attempts,
      'nextAttemptAt': const LocalDateTimeNullableConverter().toJson(
        instance.nextAttemptAt,
      ),
      'imageHash': instance.imageHash,
      'uploadedImageUrl': instance.uploadedImageUrl,
    };

const _$CatchKindEnumMap = {
  CatchKind.league: 'league',
  CatchKind.personal: 'personal',
};

const _$CatchBoxStatusEnumMap = {
  CatchBoxStatus.draft: 'draft',
  CatchBoxStatus.queued: 'queued',
  CatchBoxStatus.uploading: 'uploading',
  CatchBoxStatus.failed: 'failed',
  CatchBoxStatus.rejected: 'rejected',
};

const _$CatchRejectReasonEnumMap = {
  CatchRejectReason.notParticipant: 'notParticipant',
  CatchRejectReason.notStarted: 'notStarted',
  CatchRejectReason.leagueClosed: 'leagueClosed',
  CatchRejectReason.outsideWindow: 'outsideWindow',
  CatchRejectReason.duplicatePhoto: 'duplicatePhoto',
  CatchRejectReason.invalidInput: 'invalidInput',
};
