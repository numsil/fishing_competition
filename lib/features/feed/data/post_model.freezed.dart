// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'post_model.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// dart format off
T _$identity<T>(T value) => value;

/// @nodoc
mixin _$MediaItem {

 String get type;// 'image' | 'video'
 String get url;@JsonKey(name: 'thumbnail_url') String? get thumbnailUrl;@JsonKey(name: 'aspect_ratio') double? get aspectRatio;
/// Create a copy of MediaItem
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$MediaItemCopyWith<MediaItem> get copyWith => _$MediaItemCopyWithImpl<MediaItem>(this as MediaItem, _$identity);

  /// Serializes this MediaItem to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is MediaItem&&(identical(other.type, type) || other.type == type)&&(identical(other.url, url) || other.url == url)&&(identical(other.thumbnailUrl, thumbnailUrl) || other.thumbnailUrl == thumbnailUrl)&&(identical(other.aspectRatio, aspectRatio) || other.aspectRatio == aspectRatio));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,type,url,thumbnailUrl,aspectRatio);

@override
String toString() {
  return 'MediaItem(type: $type, url: $url, thumbnailUrl: $thumbnailUrl, aspectRatio: $aspectRatio)';
}


}

/// @nodoc
abstract mixin class $MediaItemCopyWith<$Res>  {
  factory $MediaItemCopyWith(MediaItem value, $Res Function(MediaItem) _then) = _$MediaItemCopyWithImpl;
@useResult
$Res call({
 String type, String url,@JsonKey(name: 'thumbnail_url') String? thumbnailUrl,@JsonKey(name: 'aspect_ratio') double? aspectRatio
});




}
/// @nodoc
class _$MediaItemCopyWithImpl<$Res>
    implements $MediaItemCopyWith<$Res> {
  _$MediaItemCopyWithImpl(this._self, this._then);

  final MediaItem _self;
  final $Res Function(MediaItem) _then;

/// Create a copy of MediaItem
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? type = null,Object? url = null,Object? thumbnailUrl = freezed,Object? aspectRatio = freezed,}) {
  return _then(_self.copyWith(
type: null == type ? _self.type : type // ignore: cast_nullable_to_non_nullable
as String,url: null == url ? _self.url : url // ignore: cast_nullable_to_non_nullable
as String,thumbnailUrl: freezed == thumbnailUrl ? _self.thumbnailUrl : thumbnailUrl // ignore: cast_nullable_to_non_nullable
as String?,aspectRatio: freezed == aspectRatio ? _self.aspectRatio : aspectRatio // ignore: cast_nullable_to_non_nullable
as double?,
  ));
}

}


/// Adds pattern-matching-related methods to [MediaItem].
extension MediaItemPatterns on MediaItem {
/// A variant of `map` that fallback to returning `orElse`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _MediaItem value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _MediaItem() when $default != null:
return $default(_that);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// Callbacks receives the raw object, upcasted.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case final Subclass2 value:
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _MediaItem value)  $default,){
final _that = this;
switch (_that) {
case _MediaItem():
return $default(_that);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `map` that fallback to returning `null`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _MediaItem value)?  $default,){
final _that = this;
switch (_that) {
case _MediaItem() when $default != null:
return $default(_that);case _:
  return null;

}
}
/// A variant of `when` that fallback to an `orElse` callback.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String type,  String url, @JsonKey(name: 'thumbnail_url')  String? thumbnailUrl, @JsonKey(name: 'aspect_ratio')  double? aspectRatio)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _MediaItem() when $default != null:
return $default(_that.type,_that.url,_that.thumbnailUrl,_that.aspectRatio);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// As opposed to `map`, this offers destructuring.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case Subclass2(:final field2):
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String type,  String url, @JsonKey(name: 'thumbnail_url')  String? thumbnailUrl, @JsonKey(name: 'aspect_ratio')  double? aspectRatio)  $default,) {final _that = this;
switch (_that) {
case _MediaItem():
return $default(_that.type,_that.url,_that.thumbnailUrl,_that.aspectRatio);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `when` that fallback to returning `null`
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String type,  String url, @JsonKey(name: 'thumbnail_url')  String? thumbnailUrl, @JsonKey(name: 'aspect_ratio')  double? aspectRatio)?  $default,) {final _that = this;
switch (_that) {
case _MediaItem() when $default != null:
return $default(_that.type,_that.url,_that.thumbnailUrl,_that.aspectRatio);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _MediaItem implements MediaItem {
  const _MediaItem({required this.type, required this.url, @JsonKey(name: 'thumbnail_url') this.thumbnailUrl, @JsonKey(name: 'aspect_ratio') this.aspectRatio});
  factory _MediaItem.fromJson(Map<String, dynamic> json) => _$MediaItemFromJson(json);

@override final  String type;
// 'image' | 'video'
@override final  String url;
@override@JsonKey(name: 'thumbnail_url') final  String? thumbnailUrl;
@override@JsonKey(name: 'aspect_ratio') final  double? aspectRatio;

/// Create a copy of MediaItem
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$MediaItemCopyWith<_MediaItem> get copyWith => __$MediaItemCopyWithImpl<_MediaItem>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$MediaItemToJson(this, );
}

@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _MediaItem&&(identical(other.type, type) || other.type == type)&&(identical(other.url, url) || other.url == url)&&(identical(other.thumbnailUrl, thumbnailUrl) || other.thumbnailUrl == thumbnailUrl)&&(identical(other.aspectRatio, aspectRatio) || other.aspectRatio == aspectRatio));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,type,url,thumbnailUrl,aspectRatio);

@override
String toString() {
  return 'MediaItem(type: $type, url: $url, thumbnailUrl: $thumbnailUrl, aspectRatio: $aspectRatio)';
}


}

/// @nodoc
abstract mixin class _$MediaItemCopyWith<$Res> implements $MediaItemCopyWith<$Res> {
  factory _$MediaItemCopyWith(_MediaItem value, $Res Function(_MediaItem) _then) = __$MediaItemCopyWithImpl;
@override @useResult
$Res call({
 String type, String url,@JsonKey(name: 'thumbnail_url') String? thumbnailUrl,@JsonKey(name: 'aspect_ratio') double? aspectRatio
});




}
/// @nodoc
class __$MediaItemCopyWithImpl<$Res>
    implements _$MediaItemCopyWith<$Res> {
  __$MediaItemCopyWithImpl(this._self, this._then);

  final _MediaItem _self;
  final $Res Function(_MediaItem) _then;

/// Create a copy of MediaItem
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? type = null,Object? url = null,Object? thumbnailUrl = freezed,Object? aspectRatio = freezed,}) {
  return _then(_MediaItem(
type: null == type ? _self.type : type // ignore: cast_nullable_to_non_nullable
as String,url: null == url ? _self.url : url // ignore: cast_nullable_to_non_nullable
as String,thumbnailUrl: freezed == thumbnailUrl ? _self.thumbnailUrl : thumbnailUrl // ignore: cast_nullable_to_non_nullable
as String?,aspectRatio: freezed == aspectRatio ? _self.aspectRatio : aspectRatio // ignore: cast_nullable_to_non_nullable
as double?,
  ));
}


}


/// @nodoc
mixin _$Post {

 String get id;@JsonKey(name: 'user_id') String get userId;@JsonKey(name: 'league_id') String? get leagueId;@JsonKey(name: 'image_url') String get imageUrl;@JsonKey(name: 'image_urls') List<String>? get imageUrls;@JsonKey(name: 'aspect_ratio') double? get aspectRatio;@JsonKey(name: 'video_url') String? get videoUrl;@JsonKey(name: 'youtube_url') String? get youtubeUrl; List<MediaItem>? get media; String? get caption;@JsonKey(name: 'fish_type') String get fishType; double? get length;@JsonKey(name: 'lure_type') String? get lureType; double? get depth; double? get temperature; String? get location; double? get lat; double? get lng; double? get weight;@JsonKey(name: 'catch_count') int get catchCount;@JsonKey(name: 'is_lunker') bool get isLunker;@JsonKey(name: 'is_personal_record') bool get isPersonalRecord; int get score;@JsonKey(name: 'review_status') String get reviewStatus;// 리그 호스트가 수치를 수정한 경우 (original_*는 참가자가 올린 최초 값)
@JsonKey(name: 'original_length') double? get originalLength;@JsonKey(name: 'original_weight') double? get originalWeight;@JsonKey(name: 'measure_edited_at') DateTime? get measureEditedAt;// 낚스타 카메라 촬영 시각 (서버가 정함). 예전 글은 null.
@JsonKey(name: 'captured_at') DateTime? get capturedAt;// 서버가 촬영 시각을 확인했는가 ("낚스타 인증"). 예전 글은 null.
@JsonKey(name: 'capture_verified') bool? get captureVerified;@JsonKey(name: 'created_at') DateTime get createdAt;// Joined user data (can be populated after fetch)
@JsonKey(includeFromJson: false, includeToJson: false) String get username;@JsonKey(includeFromJson: false, includeToJson: false) String get userKey;@JsonKey(includeFromJson: false, includeToJson: false) int get commentsCount;@JsonKey(includeFromJson: false, includeToJson: false) String get avatarUrl;@JsonKey(includeFromJson: false, includeToJson: false) int get likeCount;@JsonKey(includeFromJson: false, includeToJson: false) bool get isLiked;
/// Create a copy of Post
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$PostCopyWith<Post> get copyWith => _$PostCopyWithImpl<Post>(this as Post, _$identity);

  /// Serializes this Post to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is Post&&(identical(other.id, id) || other.id == id)&&(identical(other.userId, userId) || other.userId == userId)&&(identical(other.leagueId, leagueId) || other.leagueId == leagueId)&&(identical(other.imageUrl, imageUrl) || other.imageUrl == imageUrl)&&const DeepCollectionEquality().equals(other.imageUrls, imageUrls)&&(identical(other.aspectRatio, aspectRatio) || other.aspectRatio == aspectRatio)&&(identical(other.videoUrl, videoUrl) || other.videoUrl == videoUrl)&&(identical(other.youtubeUrl, youtubeUrl) || other.youtubeUrl == youtubeUrl)&&const DeepCollectionEquality().equals(other.media, media)&&(identical(other.caption, caption) || other.caption == caption)&&(identical(other.fishType, fishType) || other.fishType == fishType)&&(identical(other.length, length) || other.length == length)&&(identical(other.lureType, lureType) || other.lureType == lureType)&&(identical(other.depth, depth) || other.depth == depth)&&(identical(other.temperature, temperature) || other.temperature == temperature)&&(identical(other.location, location) || other.location == location)&&(identical(other.lat, lat) || other.lat == lat)&&(identical(other.lng, lng) || other.lng == lng)&&(identical(other.weight, weight) || other.weight == weight)&&(identical(other.catchCount, catchCount) || other.catchCount == catchCount)&&(identical(other.isLunker, isLunker) || other.isLunker == isLunker)&&(identical(other.isPersonalRecord, isPersonalRecord) || other.isPersonalRecord == isPersonalRecord)&&(identical(other.score, score) || other.score == score)&&(identical(other.reviewStatus, reviewStatus) || other.reviewStatus == reviewStatus)&&(identical(other.originalLength, originalLength) || other.originalLength == originalLength)&&(identical(other.originalWeight, originalWeight) || other.originalWeight == originalWeight)&&(identical(other.measureEditedAt, measureEditedAt) || other.measureEditedAt == measureEditedAt)&&(identical(other.capturedAt, capturedAt) || other.capturedAt == capturedAt)&&(identical(other.captureVerified, captureVerified) || other.captureVerified == captureVerified)&&(identical(other.createdAt, createdAt) || other.createdAt == createdAt)&&(identical(other.username, username) || other.username == username)&&(identical(other.userKey, userKey) || other.userKey == userKey)&&(identical(other.commentsCount, commentsCount) || other.commentsCount == commentsCount)&&(identical(other.avatarUrl, avatarUrl) || other.avatarUrl == avatarUrl)&&(identical(other.likeCount, likeCount) || other.likeCount == likeCount)&&(identical(other.isLiked, isLiked) || other.isLiked == isLiked));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hashAll([runtimeType,id,userId,leagueId,imageUrl,const DeepCollectionEquality().hash(imageUrls),aspectRatio,videoUrl,youtubeUrl,const DeepCollectionEquality().hash(media),caption,fishType,length,lureType,depth,temperature,location,lat,lng,weight,catchCount,isLunker,isPersonalRecord,score,reviewStatus,originalLength,originalWeight,measureEditedAt,capturedAt,captureVerified,createdAt,username,userKey,commentsCount,avatarUrl,likeCount,isLiked]);

@override
String toString() {
  return 'Post(id: $id, userId: $userId, leagueId: $leagueId, imageUrl: $imageUrl, imageUrls: $imageUrls, aspectRatio: $aspectRatio, videoUrl: $videoUrl, youtubeUrl: $youtubeUrl, media: $media, caption: $caption, fishType: $fishType, length: $length, lureType: $lureType, depth: $depth, temperature: $temperature, location: $location, lat: $lat, lng: $lng, weight: $weight, catchCount: $catchCount, isLunker: $isLunker, isPersonalRecord: $isPersonalRecord, score: $score, reviewStatus: $reviewStatus, originalLength: $originalLength, originalWeight: $originalWeight, measureEditedAt: $measureEditedAt, capturedAt: $capturedAt, captureVerified: $captureVerified, createdAt: $createdAt, username: $username, userKey: $userKey, commentsCount: $commentsCount, avatarUrl: $avatarUrl, likeCount: $likeCount, isLiked: $isLiked)';
}


}

/// @nodoc
abstract mixin class $PostCopyWith<$Res>  {
  factory $PostCopyWith(Post value, $Res Function(Post) _then) = _$PostCopyWithImpl;
@useResult
$Res call({
 String id,@JsonKey(name: 'user_id') String userId,@JsonKey(name: 'league_id') String? leagueId,@JsonKey(name: 'image_url') String imageUrl,@JsonKey(name: 'image_urls') List<String>? imageUrls,@JsonKey(name: 'aspect_ratio') double? aspectRatio,@JsonKey(name: 'video_url') String? videoUrl,@JsonKey(name: 'youtube_url') String? youtubeUrl, List<MediaItem>? media, String? caption,@JsonKey(name: 'fish_type') String fishType, double? length,@JsonKey(name: 'lure_type') String? lureType, double? depth, double? temperature, String? location, double? lat, double? lng, double? weight,@JsonKey(name: 'catch_count') int catchCount,@JsonKey(name: 'is_lunker') bool isLunker,@JsonKey(name: 'is_personal_record') bool isPersonalRecord, int score,@JsonKey(name: 'review_status') String reviewStatus,@JsonKey(name: 'original_length') double? originalLength,@JsonKey(name: 'original_weight') double? originalWeight,@JsonKey(name: 'measure_edited_at') DateTime? measureEditedAt,@JsonKey(name: 'captured_at') DateTime? capturedAt,@JsonKey(name: 'capture_verified') bool? captureVerified,@JsonKey(name: 'created_at') DateTime createdAt,@JsonKey(includeFromJson: false, includeToJson: false) String username,@JsonKey(includeFromJson: false, includeToJson: false) String userKey,@JsonKey(includeFromJson: false, includeToJson: false) int commentsCount,@JsonKey(includeFromJson: false, includeToJson: false) String avatarUrl,@JsonKey(includeFromJson: false, includeToJson: false) int likeCount,@JsonKey(includeFromJson: false, includeToJson: false) bool isLiked
});




}
/// @nodoc
class _$PostCopyWithImpl<$Res>
    implements $PostCopyWith<$Res> {
  _$PostCopyWithImpl(this._self, this._then);

  final Post _self;
  final $Res Function(Post) _then;

/// Create a copy of Post
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? id = null,Object? userId = null,Object? leagueId = freezed,Object? imageUrl = null,Object? imageUrls = freezed,Object? aspectRatio = freezed,Object? videoUrl = freezed,Object? youtubeUrl = freezed,Object? media = freezed,Object? caption = freezed,Object? fishType = null,Object? length = freezed,Object? lureType = freezed,Object? depth = freezed,Object? temperature = freezed,Object? location = freezed,Object? lat = freezed,Object? lng = freezed,Object? weight = freezed,Object? catchCount = null,Object? isLunker = null,Object? isPersonalRecord = null,Object? score = null,Object? reviewStatus = null,Object? originalLength = freezed,Object? originalWeight = freezed,Object? measureEditedAt = freezed,Object? capturedAt = freezed,Object? captureVerified = freezed,Object? createdAt = null,Object? username = null,Object? userKey = null,Object? commentsCount = null,Object? avatarUrl = null,Object? likeCount = null,Object? isLiked = null,}) {
  return _then(_self.copyWith(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,userId: null == userId ? _self.userId : userId // ignore: cast_nullable_to_non_nullable
as String,leagueId: freezed == leagueId ? _self.leagueId : leagueId // ignore: cast_nullable_to_non_nullable
as String?,imageUrl: null == imageUrl ? _self.imageUrl : imageUrl // ignore: cast_nullable_to_non_nullable
as String,imageUrls: freezed == imageUrls ? _self.imageUrls : imageUrls // ignore: cast_nullable_to_non_nullable
as List<String>?,aspectRatio: freezed == aspectRatio ? _self.aspectRatio : aspectRatio // ignore: cast_nullable_to_non_nullable
as double?,videoUrl: freezed == videoUrl ? _self.videoUrl : videoUrl // ignore: cast_nullable_to_non_nullable
as String?,youtubeUrl: freezed == youtubeUrl ? _self.youtubeUrl : youtubeUrl // ignore: cast_nullable_to_non_nullable
as String?,media: freezed == media ? _self.media : media // ignore: cast_nullable_to_non_nullable
as List<MediaItem>?,caption: freezed == caption ? _self.caption : caption // ignore: cast_nullable_to_non_nullable
as String?,fishType: null == fishType ? _self.fishType : fishType // ignore: cast_nullable_to_non_nullable
as String,length: freezed == length ? _self.length : length // ignore: cast_nullable_to_non_nullable
as double?,lureType: freezed == lureType ? _self.lureType : lureType // ignore: cast_nullable_to_non_nullable
as String?,depth: freezed == depth ? _self.depth : depth // ignore: cast_nullable_to_non_nullable
as double?,temperature: freezed == temperature ? _self.temperature : temperature // ignore: cast_nullable_to_non_nullable
as double?,location: freezed == location ? _self.location : location // ignore: cast_nullable_to_non_nullable
as String?,lat: freezed == lat ? _self.lat : lat // ignore: cast_nullable_to_non_nullable
as double?,lng: freezed == lng ? _self.lng : lng // ignore: cast_nullable_to_non_nullable
as double?,weight: freezed == weight ? _self.weight : weight // ignore: cast_nullable_to_non_nullable
as double?,catchCount: null == catchCount ? _self.catchCount : catchCount // ignore: cast_nullable_to_non_nullable
as int,isLunker: null == isLunker ? _self.isLunker : isLunker // ignore: cast_nullable_to_non_nullable
as bool,isPersonalRecord: null == isPersonalRecord ? _self.isPersonalRecord : isPersonalRecord // ignore: cast_nullable_to_non_nullable
as bool,score: null == score ? _self.score : score // ignore: cast_nullable_to_non_nullable
as int,reviewStatus: null == reviewStatus ? _self.reviewStatus : reviewStatus // ignore: cast_nullable_to_non_nullable
as String,originalLength: freezed == originalLength ? _self.originalLength : originalLength // ignore: cast_nullable_to_non_nullable
as double?,originalWeight: freezed == originalWeight ? _self.originalWeight : originalWeight // ignore: cast_nullable_to_non_nullable
as double?,measureEditedAt: freezed == measureEditedAt ? _self.measureEditedAt : measureEditedAt // ignore: cast_nullable_to_non_nullable
as DateTime?,capturedAt: freezed == capturedAt ? _self.capturedAt : capturedAt // ignore: cast_nullable_to_non_nullable
as DateTime?,captureVerified: freezed == captureVerified ? _self.captureVerified : captureVerified // ignore: cast_nullable_to_non_nullable
as bool?,createdAt: null == createdAt ? _self.createdAt : createdAt // ignore: cast_nullable_to_non_nullable
as DateTime,username: null == username ? _self.username : username // ignore: cast_nullable_to_non_nullable
as String,userKey: null == userKey ? _self.userKey : userKey // ignore: cast_nullable_to_non_nullable
as String,commentsCount: null == commentsCount ? _self.commentsCount : commentsCount // ignore: cast_nullable_to_non_nullable
as int,avatarUrl: null == avatarUrl ? _self.avatarUrl : avatarUrl // ignore: cast_nullable_to_non_nullable
as String,likeCount: null == likeCount ? _self.likeCount : likeCount // ignore: cast_nullable_to_non_nullable
as int,isLiked: null == isLiked ? _self.isLiked : isLiked // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}

}


/// Adds pattern-matching-related methods to [Post].
extension PostPatterns on Post {
/// A variant of `map` that fallback to returning `orElse`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _Post value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _Post() when $default != null:
return $default(_that);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// Callbacks receives the raw object, upcasted.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case final Subclass2 value:
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _Post value)  $default,){
final _that = this;
switch (_that) {
case _Post():
return $default(_that);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `map` that fallback to returning `null`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _Post value)?  $default,){
final _that = this;
switch (_that) {
case _Post() when $default != null:
return $default(_that);case _:
  return null;

}
}
/// A variant of `when` that fallback to an `orElse` callback.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String id, @JsonKey(name: 'user_id')  String userId, @JsonKey(name: 'league_id')  String? leagueId, @JsonKey(name: 'image_url')  String imageUrl, @JsonKey(name: 'image_urls')  List<String>? imageUrls, @JsonKey(name: 'aspect_ratio')  double? aspectRatio, @JsonKey(name: 'video_url')  String? videoUrl, @JsonKey(name: 'youtube_url')  String? youtubeUrl,  List<MediaItem>? media,  String? caption, @JsonKey(name: 'fish_type')  String fishType,  double? length, @JsonKey(name: 'lure_type')  String? lureType,  double? depth,  double? temperature,  String? location,  double? lat,  double? lng,  double? weight, @JsonKey(name: 'catch_count')  int catchCount, @JsonKey(name: 'is_lunker')  bool isLunker, @JsonKey(name: 'is_personal_record')  bool isPersonalRecord,  int score, @JsonKey(name: 'review_status')  String reviewStatus, @JsonKey(name: 'original_length')  double? originalLength, @JsonKey(name: 'original_weight')  double? originalWeight, @JsonKey(name: 'measure_edited_at')  DateTime? measureEditedAt, @JsonKey(name: 'captured_at')  DateTime? capturedAt, @JsonKey(name: 'capture_verified')  bool? captureVerified, @JsonKey(name: 'created_at')  DateTime createdAt, @JsonKey(includeFromJson: false, includeToJson: false)  String username, @JsonKey(includeFromJson: false, includeToJson: false)  String userKey, @JsonKey(includeFromJson: false, includeToJson: false)  int commentsCount, @JsonKey(includeFromJson: false, includeToJson: false)  String avatarUrl, @JsonKey(includeFromJson: false, includeToJson: false)  int likeCount, @JsonKey(includeFromJson: false, includeToJson: false)  bool isLiked)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _Post() when $default != null:
return $default(_that.id,_that.userId,_that.leagueId,_that.imageUrl,_that.imageUrls,_that.aspectRatio,_that.videoUrl,_that.youtubeUrl,_that.media,_that.caption,_that.fishType,_that.length,_that.lureType,_that.depth,_that.temperature,_that.location,_that.lat,_that.lng,_that.weight,_that.catchCount,_that.isLunker,_that.isPersonalRecord,_that.score,_that.reviewStatus,_that.originalLength,_that.originalWeight,_that.measureEditedAt,_that.capturedAt,_that.captureVerified,_that.createdAt,_that.username,_that.userKey,_that.commentsCount,_that.avatarUrl,_that.likeCount,_that.isLiked);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// As opposed to `map`, this offers destructuring.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case Subclass2(:final field2):
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String id, @JsonKey(name: 'user_id')  String userId, @JsonKey(name: 'league_id')  String? leagueId, @JsonKey(name: 'image_url')  String imageUrl, @JsonKey(name: 'image_urls')  List<String>? imageUrls, @JsonKey(name: 'aspect_ratio')  double? aspectRatio, @JsonKey(name: 'video_url')  String? videoUrl, @JsonKey(name: 'youtube_url')  String? youtubeUrl,  List<MediaItem>? media,  String? caption, @JsonKey(name: 'fish_type')  String fishType,  double? length, @JsonKey(name: 'lure_type')  String? lureType,  double? depth,  double? temperature,  String? location,  double? lat,  double? lng,  double? weight, @JsonKey(name: 'catch_count')  int catchCount, @JsonKey(name: 'is_lunker')  bool isLunker, @JsonKey(name: 'is_personal_record')  bool isPersonalRecord,  int score, @JsonKey(name: 'review_status')  String reviewStatus, @JsonKey(name: 'original_length')  double? originalLength, @JsonKey(name: 'original_weight')  double? originalWeight, @JsonKey(name: 'measure_edited_at')  DateTime? measureEditedAt, @JsonKey(name: 'captured_at')  DateTime? capturedAt, @JsonKey(name: 'capture_verified')  bool? captureVerified, @JsonKey(name: 'created_at')  DateTime createdAt, @JsonKey(includeFromJson: false, includeToJson: false)  String username, @JsonKey(includeFromJson: false, includeToJson: false)  String userKey, @JsonKey(includeFromJson: false, includeToJson: false)  int commentsCount, @JsonKey(includeFromJson: false, includeToJson: false)  String avatarUrl, @JsonKey(includeFromJson: false, includeToJson: false)  int likeCount, @JsonKey(includeFromJson: false, includeToJson: false)  bool isLiked)  $default,) {final _that = this;
switch (_that) {
case _Post():
return $default(_that.id,_that.userId,_that.leagueId,_that.imageUrl,_that.imageUrls,_that.aspectRatio,_that.videoUrl,_that.youtubeUrl,_that.media,_that.caption,_that.fishType,_that.length,_that.lureType,_that.depth,_that.temperature,_that.location,_that.lat,_that.lng,_that.weight,_that.catchCount,_that.isLunker,_that.isPersonalRecord,_that.score,_that.reviewStatus,_that.originalLength,_that.originalWeight,_that.measureEditedAt,_that.capturedAt,_that.captureVerified,_that.createdAt,_that.username,_that.userKey,_that.commentsCount,_that.avatarUrl,_that.likeCount,_that.isLiked);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `when` that fallback to returning `null`
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String id, @JsonKey(name: 'user_id')  String userId, @JsonKey(name: 'league_id')  String? leagueId, @JsonKey(name: 'image_url')  String imageUrl, @JsonKey(name: 'image_urls')  List<String>? imageUrls, @JsonKey(name: 'aspect_ratio')  double? aspectRatio, @JsonKey(name: 'video_url')  String? videoUrl, @JsonKey(name: 'youtube_url')  String? youtubeUrl,  List<MediaItem>? media,  String? caption, @JsonKey(name: 'fish_type')  String fishType,  double? length, @JsonKey(name: 'lure_type')  String? lureType,  double? depth,  double? temperature,  String? location,  double? lat,  double? lng,  double? weight, @JsonKey(name: 'catch_count')  int catchCount, @JsonKey(name: 'is_lunker')  bool isLunker, @JsonKey(name: 'is_personal_record')  bool isPersonalRecord,  int score, @JsonKey(name: 'review_status')  String reviewStatus, @JsonKey(name: 'original_length')  double? originalLength, @JsonKey(name: 'original_weight')  double? originalWeight, @JsonKey(name: 'measure_edited_at')  DateTime? measureEditedAt, @JsonKey(name: 'captured_at')  DateTime? capturedAt, @JsonKey(name: 'capture_verified')  bool? captureVerified, @JsonKey(name: 'created_at')  DateTime createdAt, @JsonKey(includeFromJson: false, includeToJson: false)  String username, @JsonKey(includeFromJson: false, includeToJson: false)  String userKey, @JsonKey(includeFromJson: false, includeToJson: false)  int commentsCount, @JsonKey(includeFromJson: false, includeToJson: false)  String avatarUrl, @JsonKey(includeFromJson: false, includeToJson: false)  int likeCount, @JsonKey(includeFromJson: false, includeToJson: false)  bool isLiked)?  $default,) {final _that = this;
switch (_that) {
case _Post() when $default != null:
return $default(_that.id,_that.userId,_that.leagueId,_that.imageUrl,_that.imageUrls,_that.aspectRatio,_that.videoUrl,_that.youtubeUrl,_that.media,_that.caption,_that.fishType,_that.length,_that.lureType,_that.depth,_that.temperature,_that.location,_that.lat,_that.lng,_that.weight,_that.catchCount,_that.isLunker,_that.isPersonalRecord,_that.score,_that.reviewStatus,_that.originalLength,_that.originalWeight,_that.measureEditedAt,_that.capturedAt,_that.captureVerified,_that.createdAt,_that.username,_that.userKey,_that.commentsCount,_that.avatarUrl,_that.likeCount,_that.isLiked);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _Post implements Post {
  const _Post({required this.id, @JsonKey(name: 'user_id') required this.userId, @JsonKey(name: 'league_id') this.leagueId, @JsonKey(name: 'image_url') required this.imageUrl, @JsonKey(name: 'image_urls') final  List<String>? imageUrls, @JsonKey(name: 'aspect_ratio') this.aspectRatio, @JsonKey(name: 'video_url') this.videoUrl, @JsonKey(name: 'youtube_url') this.youtubeUrl, final  List<MediaItem>? media, this.caption, @JsonKey(name: 'fish_type') this.fishType = '배스', this.length, @JsonKey(name: 'lure_type') this.lureType, this.depth, this.temperature, this.location, this.lat, this.lng, this.weight, @JsonKey(name: 'catch_count') this.catchCount = 1, @JsonKey(name: 'is_lunker') this.isLunker = false, @JsonKey(name: 'is_personal_record') this.isPersonalRecord = false, this.score = 0, @JsonKey(name: 'review_status') this.reviewStatus = 'pending', @JsonKey(name: 'original_length') this.originalLength, @JsonKey(name: 'original_weight') this.originalWeight, @JsonKey(name: 'measure_edited_at') this.measureEditedAt, @JsonKey(name: 'captured_at') this.capturedAt, @JsonKey(name: 'capture_verified') this.captureVerified, @JsonKey(name: 'created_at') required this.createdAt, @JsonKey(includeFromJson: false, includeToJson: false) this.username = 'Unknown', @JsonKey(includeFromJson: false, includeToJson: false) this.userKey = '', @JsonKey(includeFromJson: false, includeToJson: false) this.commentsCount = 0, @JsonKey(includeFromJson: false, includeToJson: false) this.avatarUrl = '', @JsonKey(includeFromJson: false, includeToJson: false) this.likeCount = 0, @JsonKey(includeFromJson: false, includeToJson: false) this.isLiked = false}): _imageUrls = imageUrls,_media = media;
  factory _Post.fromJson(Map<String, dynamic> json) => _$PostFromJson(json);

@override final  String id;
@override@JsonKey(name: 'user_id') final  String userId;
@override@JsonKey(name: 'league_id') final  String? leagueId;
@override@JsonKey(name: 'image_url') final  String imageUrl;
 final  List<String>? _imageUrls;
@override@JsonKey(name: 'image_urls') List<String>? get imageUrls {
  final value = _imageUrls;
  if (value == null) return null;
  if (_imageUrls is EqualUnmodifiableListView) return _imageUrls;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(value);
}

@override@JsonKey(name: 'aspect_ratio') final  double? aspectRatio;
@override@JsonKey(name: 'video_url') final  String? videoUrl;
@override@JsonKey(name: 'youtube_url') final  String? youtubeUrl;
 final  List<MediaItem>? _media;
@override List<MediaItem>? get media {
  final value = _media;
  if (value == null) return null;
  if (_media is EqualUnmodifiableListView) return _media;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(value);
}

@override final  String? caption;
@override@JsonKey(name: 'fish_type') final  String fishType;
@override final  double? length;
@override@JsonKey(name: 'lure_type') final  String? lureType;
@override final  double? depth;
@override final  double? temperature;
@override final  String? location;
@override final  double? lat;
@override final  double? lng;
@override final  double? weight;
@override@JsonKey(name: 'catch_count') final  int catchCount;
@override@JsonKey(name: 'is_lunker') final  bool isLunker;
@override@JsonKey(name: 'is_personal_record') final  bool isPersonalRecord;
@override@JsonKey() final  int score;
@override@JsonKey(name: 'review_status') final  String reviewStatus;
// 리그 호스트가 수치를 수정한 경우 (original_*는 참가자가 올린 최초 값)
@override@JsonKey(name: 'original_length') final  double? originalLength;
@override@JsonKey(name: 'original_weight') final  double? originalWeight;
@override@JsonKey(name: 'measure_edited_at') final  DateTime? measureEditedAt;
// 낚스타 카메라 촬영 시각 (서버가 정함). 예전 글은 null.
@override@JsonKey(name: 'captured_at') final  DateTime? capturedAt;
// 서버가 촬영 시각을 확인했는가 ("낚스타 인증"). 예전 글은 null.
@override@JsonKey(name: 'capture_verified') final  bool? captureVerified;
@override@JsonKey(name: 'created_at') final  DateTime createdAt;
// Joined user data (can be populated after fetch)
@override@JsonKey(includeFromJson: false, includeToJson: false) final  String username;
@override@JsonKey(includeFromJson: false, includeToJson: false) final  String userKey;
@override@JsonKey(includeFromJson: false, includeToJson: false) final  int commentsCount;
@override@JsonKey(includeFromJson: false, includeToJson: false) final  String avatarUrl;
@override@JsonKey(includeFromJson: false, includeToJson: false) final  int likeCount;
@override@JsonKey(includeFromJson: false, includeToJson: false) final  bool isLiked;

/// Create a copy of Post
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$PostCopyWith<_Post> get copyWith => __$PostCopyWithImpl<_Post>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$PostToJson(this, );
}

@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _Post&&(identical(other.id, id) || other.id == id)&&(identical(other.userId, userId) || other.userId == userId)&&(identical(other.leagueId, leagueId) || other.leagueId == leagueId)&&(identical(other.imageUrl, imageUrl) || other.imageUrl == imageUrl)&&const DeepCollectionEquality().equals(other._imageUrls, _imageUrls)&&(identical(other.aspectRatio, aspectRatio) || other.aspectRatio == aspectRatio)&&(identical(other.videoUrl, videoUrl) || other.videoUrl == videoUrl)&&(identical(other.youtubeUrl, youtubeUrl) || other.youtubeUrl == youtubeUrl)&&const DeepCollectionEquality().equals(other._media, _media)&&(identical(other.caption, caption) || other.caption == caption)&&(identical(other.fishType, fishType) || other.fishType == fishType)&&(identical(other.length, length) || other.length == length)&&(identical(other.lureType, lureType) || other.lureType == lureType)&&(identical(other.depth, depth) || other.depth == depth)&&(identical(other.temperature, temperature) || other.temperature == temperature)&&(identical(other.location, location) || other.location == location)&&(identical(other.lat, lat) || other.lat == lat)&&(identical(other.lng, lng) || other.lng == lng)&&(identical(other.weight, weight) || other.weight == weight)&&(identical(other.catchCount, catchCount) || other.catchCount == catchCount)&&(identical(other.isLunker, isLunker) || other.isLunker == isLunker)&&(identical(other.isPersonalRecord, isPersonalRecord) || other.isPersonalRecord == isPersonalRecord)&&(identical(other.score, score) || other.score == score)&&(identical(other.reviewStatus, reviewStatus) || other.reviewStatus == reviewStatus)&&(identical(other.originalLength, originalLength) || other.originalLength == originalLength)&&(identical(other.originalWeight, originalWeight) || other.originalWeight == originalWeight)&&(identical(other.measureEditedAt, measureEditedAt) || other.measureEditedAt == measureEditedAt)&&(identical(other.capturedAt, capturedAt) || other.capturedAt == capturedAt)&&(identical(other.captureVerified, captureVerified) || other.captureVerified == captureVerified)&&(identical(other.createdAt, createdAt) || other.createdAt == createdAt)&&(identical(other.username, username) || other.username == username)&&(identical(other.userKey, userKey) || other.userKey == userKey)&&(identical(other.commentsCount, commentsCount) || other.commentsCount == commentsCount)&&(identical(other.avatarUrl, avatarUrl) || other.avatarUrl == avatarUrl)&&(identical(other.likeCount, likeCount) || other.likeCount == likeCount)&&(identical(other.isLiked, isLiked) || other.isLiked == isLiked));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hashAll([runtimeType,id,userId,leagueId,imageUrl,const DeepCollectionEquality().hash(_imageUrls),aspectRatio,videoUrl,youtubeUrl,const DeepCollectionEquality().hash(_media),caption,fishType,length,lureType,depth,temperature,location,lat,lng,weight,catchCount,isLunker,isPersonalRecord,score,reviewStatus,originalLength,originalWeight,measureEditedAt,capturedAt,captureVerified,createdAt,username,userKey,commentsCount,avatarUrl,likeCount,isLiked]);

@override
String toString() {
  return 'Post(id: $id, userId: $userId, leagueId: $leagueId, imageUrl: $imageUrl, imageUrls: $imageUrls, aspectRatio: $aspectRatio, videoUrl: $videoUrl, youtubeUrl: $youtubeUrl, media: $media, caption: $caption, fishType: $fishType, length: $length, lureType: $lureType, depth: $depth, temperature: $temperature, location: $location, lat: $lat, lng: $lng, weight: $weight, catchCount: $catchCount, isLunker: $isLunker, isPersonalRecord: $isPersonalRecord, score: $score, reviewStatus: $reviewStatus, originalLength: $originalLength, originalWeight: $originalWeight, measureEditedAt: $measureEditedAt, capturedAt: $capturedAt, captureVerified: $captureVerified, createdAt: $createdAt, username: $username, userKey: $userKey, commentsCount: $commentsCount, avatarUrl: $avatarUrl, likeCount: $likeCount, isLiked: $isLiked)';
}


}

/// @nodoc
abstract mixin class _$PostCopyWith<$Res> implements $PostCopyWith<$Res> {
  factory _$PostCopyWith(_Post value, $Res Function(_Post) _then) = __$PostCopyWithImpl;
@override @useResult
$Res call({
 String id,@JsonKey(name: 'user_id') String userId,@JsonKey(name: 'league_id') String? leagueId,@JsonKey(name: 'image_url') String imageUrl,@JsonKey(name: 'image_urls') List<String>? imageUrls,@JsonKey(name: 'aspect_ratio') double? aspectRatio,@JsonKey(name: 'video_url') String? videoUrl,@JsonKey(name: 'youtube_url') String? youtubeUrl, List<MediaItem>? media, String? caption,@JsonKey(name: 'fish_type') String fishType, double? length,@JsonKey(name: 'lure_type') String? lureType, double? depth, double? temperature, String? location, double? lat, double? lng, double? weight,@JsonKey(name: 'catch_count') int catchCount,@JsonKey(name: 'is_lunker') bool isLunker,@JsonKey(name: 'is_personal_record') bool isPersonalRecord, int score,@JsonKey(name: 'review_status') String reviewStatus,@JsonKey(name: 'original_length') double? originalLength,@JsonKey(name: 'original_weight') double? originalWeight,@JsonKey(name: 'measure_edited_at') DateTime? measureEditedAt,@JsonKey(name: 'captured_at') DateTime? capturedAt,@JsonKey(name: 'capture_verified') bool? captureVerified,@JsonKey(name: 'created_at') DateTime createdAt,@JsonKey(includeFromJson: false, includeToJson: false) String username,@JsonKey(includeFromJson: false, includeToJson: false) String userKey,@JsonKey(includeFromJson: false, includeToJson: false) int commentsCount,@JsonKey(includeFromJson: false, includeToJson: false) String avatarUrl,@JsonKey(includeFromJson: false, includeToJson: false) int likeCount,@JsonKey(includeFromJson: false, includeToJson: false) bool isLiked
});




}
/// @nodoc
class __$PostCopyWithImpl<$Res>
    implements _$PostCopyWith<$Res> {
  __$PostCopyWithImpl(this._self, this._then);

  final _Post _self;
  final $Res Function(_Post) _then;

/// Create a copy of Post
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? id = null,Object? userId = null,Object? leagueId = freezed,Object? imageUrl = null,Object? imageUrls = freezed,Object? aspectRatio = freezed,Object? videoUrl = freezed,Object? youtubeUrl = freezed,Object? media = freezed,Object? caption = freezed,Object? fishType = null,Object? length = freezed,Object? lureType = freezed,Object? depth = freezed,Object? temperature = freezed,Object? location = freezed,Object? lat = freezed,Object? lng = freezed,Object? weight = freezed,Object? catchCount = null,Object? isLunker = null,Object? isPersonalRecord = null,Object? score = null,Object? reviewStatus = null,Object? originalLength = freezed,Object? originalWeight = freezed,Object? measureEditedAt = freezed,Object? capturedAt = freezed,Object? captureVerified = freezed,Object? createdAt = null,Object? username = null,Object? userKey = null,Object? commentsCount = null,Object? avatarUrl = null,Object? likeCount = null,Object? isLiked = null,}) {
  return _then(_Post(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,userId: null == userId ? _self.userId : userId // ignore: cast_nullable_to_non_nullable
as String,leagueId: freezed == leagueId ? _self.leagueId : leagueId // ignore: cast_nullable_to_non_nullable
as String?,imageUrl: null == imageUrl ? _self.imageUrl : imageUrl // ignore: cast_nullable_to_non_nullable
as String,imageUrls: freezed == imageUrls ? _self._imageUrls : imageUrls // ignore: cast_nullable_to_non_nullable
as List<String>?,aspectRatio: freezed == aspectRatio ? _self.aspectRatio : aspectRatio // ignore: cast_nullable_to_non_nullable
as double?,videoUrl: freezed == videoUrl ? _self.videoUrl : videoUrl // ignore: cast_nullable_to_non_nullable
as String?,youtubeUrl: freezed == youtubeUrl ? _self.youtubeUrl : youtubeUrl // ignore: cast_nullable_to_non_nullable
as String?,media: freezed == media ? _self._media : media // ignore: cast_nullable_to_non_nullable
as List<MediaItem>?,caption: freezed == caption ? _self.caption : caption // ignore: cast_nullable_to_non_nullable
as String?,fishType: null == fishType ? _self.fishType : fishType // ignore: cast_nullable_to_non_nullable
as String,length: freezed == length ? _self.length : length // ignore: cast_nullable_to_non_nullable
as double?,lureType: freezed == lureType ? _self.lureType : lureType // ignore: cast_nullable_to_non_nullable
as String?,depth: freezed == depth ? _self.depth : depth // ignore: cast_nullable_to_non_nullable
as double?,temperature: freezed == temperature ? _self.temperature : temperature // ignore: cast_nullable_to_non_nullable
as double?,location: freezed == location ? _self.location : location // ignore: cast_nullable_to_non_nullable
as String?,lat: freezed == lat ? _self.lat : lat // ignore: cast_nullable_to_non_nullable
as double?,lng: freezed == lng ? _self.lng : lng // ignore: cast_nullable_to_non_nullable
as double?,weight: freezed == weight ? _self.weight : weight // ignore: cast_nullable_to_non_nullable
as double?,catchCount: null == catchCount ? _self.catchCount : catchCount // ignore: cast_nullable_to_non_nullable
as int,isLunker: null == isLunker ? _self.isLunker : isLunker // ignore: cast_nullable_to_non_nullable
as bool,isPersonalRecord: null == isPersonalRecord ? _self.isPersonalRecord : isPersonalRecord // ignore: cast_nullable_to_non_nullable
as bool,score: null == score ? _self.score : score // ignore: cast_nullable_to_non_nullable
as int,reviewStatus: null == reviewStatus ? _self.reviewStatus : reviewStatus // ignore: cast_nullable_to_non_nullable
as String,originalLength: freezed == originalLength ? _self.originalLength : originalLength // ignore: cast_nullable_to_non_nullable
as double?,originalWeight: freezed == originalWeight ? _self.originalWeight : originalWeight // ignore: cast_nullable_to_non_nullable
as double?,measureEditedAt: freezed == measureEditedAt ? _self.measureEditedAt : measureEditedAt // ignore: cast_nullable_to_non_nullable
as DateTime?,capturedAt: freezed == capturedAt ? _self.capturedAt : capturedAt // ignore: cast_nullable_to_non_nullable
as DateTime?,captureVerified: freezed == captureVerified ? _self.captureVerified : captureVerified // ignore: cast_nullable_to_non_nullable
as bool?,createdAt: null == createdAt ? _self.createdAt : createdAt // ignore: cast_nullable_to_non_nullable
as DateTime,username: null == username ? _self.username : username // ignore: cast_nullable_to_non_nullable
as String,userKey: null == userKey ? _self.userKey : userKey // ignore: cast_nullable_to_non_nullable
as String,commentsCount: null == commentsCount ? _self.commentsCount : commentsCount // ignore: cast_nullable_to_non_nullable
as int,avatarUrl: null == avatarUrl ? _self.avatarUrl : avatarUrl // ignore: cast_nullable_to_non_nullable
as String,likeCount: null == likeCount ? _self.likeCount : likeCount // ignore: cast_nullable_to_non_nullable
as int,isLiked: null == isLiked ? _self.isLiked : isLiked // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}


}

// dart format on
