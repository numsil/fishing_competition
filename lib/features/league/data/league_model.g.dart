// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'league_model.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

_League _$LeagueFromJson(Map<String, dynamic> json) => _League(
  id: json['id'] as String,
  hostId: json['host_id'] as String,
  title: json['title'] as String,
  description: json['description'] as String?,
  shortDescription: json['short_description'] as String?,
  location: json['location'] as String,
  lat: (json['lat'] as num?)?.toDouble(),
  lng: (json['lng'] as num?)?.toDouble(),
  startTime: const LocalDateTimeConverter().fromJson(
    json['start_time'] as String,
  ),
  endTime: const LocalDateTimeConverter().fromJson(json['end_time'] as String),
  entryFee: (json['entry_fee'] as num?)?.toInt() ?? 0,
  maxParticipants: (json['max_participants'] as num?)?.toInt() ?? 100,
  status: json['status'] as String? ?? 'recruiting',
  fishTypes: json['fish_types'] as String? ?? '배스',
  rule: json['rule'] as String? ?? '최대어',
  catchLimit: (json['catch_limit'] as num?)?.toInt() ?? 1,
  prizeInfo: json['prize_info'] as String?,
  isPublic: json['is_public'] as bool? ?? true,
  hasJoinPassword: json['has_join_password'] as bool? ?? false,
  allowGallery: json['allow_gallery'] as bool? ?? true,
  isTeamMode: json['is_team_mode'] as bool? ?? false,
  teamAssignMode: json['team_assign_mode'] as String? ?? 'host',
  teamCapacity: (json['team_capacity'] as num?)?.toInt() ?? 0,
  introImageUrls:
      (json['intro_image_urls'] as List<dynamic>?)
          ?.map((e) => e as String)
          .toList() ??
      const [],
  isBlind: json['is_blind'] as bool? ?? false,
  autoEndAt: const LocalDateTimeNullableConverter().fromJson(
    json['auto_end_at'] as String?,
  ),
  createdAt: DateTime.parse(json['created_at'] as String),
);

Map<String, dynamic> _$LeagueToJson(_League instance) => <String, dynamic>{
  'id': instance.id,
  'host_id': instance.hostId,
  'title': instance.title,
  'description': instance.description,
  'short_description': instance.shortDescription,
  'location': instance.location,
  'lat': instance.lat,
  'lng': instance.lng,
  'start_time': const LocalDateTimeConverter().toJson(instance.startTime),
  'end_time': const LocalDateTimeConverter().toJson(instance.endTime),
  'entry_fee': instance.entryFee,
  'max_participants': instance.maxParticipants,
  'status': instance.status,
  'fish_types': instance.fishTypes,
  'rule': instance.rule,
  'catch_limit': instance.catchLimit,
  'prize_info': instance.prizeInfo,
  'is_public': instance.isPublic,
  'has_join_password': instance.hasJoinPassword,
  'allow_gallery': instance.allowGallery,
  'is_team_mode': instance.isTeamMode,
  'team_assign_mode': instance.teamAssignMode,
  'team_capacity': instance.teamCapacity,
  'intro_image_urls': instance.introImageUrls,
  'is_blind': instance.isBlind,
  'auto_end_at': const LocalDateTimeNullableConverter().toJson(
    instance.autoEndAt,
  ),
  'created_at': instance.createdAt.toIso8601String(),
};
