// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'post_model.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

_MediaItem _$MediaItemFromJson(Map<String, dynamic> json) => _MediaItem(
  type: json['type'] as String,
  url: json['url'] as String,
  thumbnailUrl: json['thumbnail_url'] as String?,
  aspectRatio: (json['aspect_ratio'] as num?)?.toDouble(),
);

Map<String, dynamic> _$MediaItemToJson(_MediaItem instance) =>
    <String, dynamic>{
      'type': instance.type,
      'url': instance.url,
      'thumbnail_url': instance.thumbnailUrl,
      'aspect_ratio': instance.aspectRatio,
    };

_Post _$PostFromJson(Map<String, dynamic> json) => _Post(
  id: json['id'] as String,
  userId: json['user_id'] as String,
  leagueId: json['league_id'] as String?,
  imageUrl: json['image_url'] as String,
  imageUrls: (json['image_urls'] as List<dynamic>?)
      ?.map((e) => e as String)
      .toList(),
  aspectRatio: (json['aspect_ratio'] as num?)?.toDouble(),
  videoUrl: json['video_url'] as String?,
  youtubeUrl: json['youtube_url'] as String?,
  media: (json['media'] as List<dynamic>?)
      ?.map((e) => MediaItem.fromJson(e as Map<String, dynamic>))
      .toList(),
  caption: json['caption'] as String?,
  fishType: json['fish_type'] as String? ?? '배스',
  length: (json['length'] as num?)?.toDouble(),
  lureType: json['lure_type'] as String?,
  depth: (json['depth'] as num?)?.toDouble(),
  temperature: (json['temperature'] as num?)?.toDouble(),
  location: json['location'] as String?,
  lat: (json['lat'] as num?)?.toDouble(),
  lng: (json['lng'] as num?)?.toDouble(),
  weight: (json['weight'] as num?)?.toDouble(),
  catchCount: (json['catch_count'] as num?)?.toInt() ?? 1,
  isLunker: json['is_lunker'] as bool? ?? false,
  isPersonalRecord: json['is_personal_record'] as bool? ?? false,
  score: (json['score'] as num?)?.toInt() ?? 0,
  reviewStatus: json['review_status'] as String? ?? 'pending',
  originalLength: (json['original_length'] as num?)?.toDouble(),
  originalWeight: (json['original_weight'] as num?)?.toDouble(),
  measureEditedAt: json['measure_edited_at'] == null
      ? null
      : DateTime.parse(json['measure_edited_at'] as String),
  capturedAt: json['captured_at'] == null
      ? null
      : DateTime.parse(json['captured_at'] as String),
  captureVerified: json['capture_verified'] as bool?,
  createdAt: DateTime.parse(json['created_at'] as String),
);

Map<String, dynamic> _$PostToJson(_Post instance) => <String, dynamic>{
  'id': instance.id,
  'user_id': instance.userId,
  'league_id': instance.leagueId,
  'image_url': instance.imageUrl,
  'image_urls': instance.imageUrls,
  'aspect_ratio': instance.aspectRatio,
  'video_url': instance.videoUrl,
  'youtube_url': instance.youtubeUrl,
  'media': instance.media,
  'caption': instance.caption,
  'fish_type': instance.fishType,
  'length': instance.length,
  'lure_type': instance.lureType,
  'depth': instance.depth,
  'temperature': instance.temperature,
  'location': instance.location,
  'lat': instance.lat,
  'lng': instance.lng,
  'weight': instance.weight,
  'catch_count': instance.catchCount,
  'is_lunker': instance.isLunker,
  'is_personal_record': instance.isPersonalRecord,
  'score': instance.score,
  'review_status': instance.reviewStatus,
  'original_length': instance.originalLength,
  'original_weight': instance.originalWeight,
  'measure_edited_at': instance.measureEditedAt?.toIso8601String(),
  'captured_at': instance.capturedAt?.toIso8601String(),
  'capture_verified': instance.captureVerified,
  'created_at': instance.createdAt.toIso8601String(),
};
