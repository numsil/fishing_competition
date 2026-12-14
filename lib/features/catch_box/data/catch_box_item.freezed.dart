// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'catch_box_item.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// dart format off
T _$identity<T>(T value) => value;

/// @nodoc
mixin _$CatchBoxItem {

/// 촬영 ID. 서버에서도 같은 조과를 한 번만 받는 열쇠다.
 String get id; String get userId; CatchKind get kind; String? get leagueId; String? get leagueTitle; String? get leagueRule;@LocalDateTimeNullableConverter() DateTime? get leagueEndTime; String get photoFile; double? get aspectRatio; int? get monoAtCaptureMs; int get wallAtCaptureMs; double? get length; double? get weight; String? get caption; double? get lat; double? get lng; String? get location; CatchBoxStatus get status; CatchRejectReason? get rejectReason; int get attempts;@LocalDateTimeNullableConverter() DateTime? get nextAttemptAt; String? get imageHash; String? get uploadedImageUrl;
/// Create a copy of CatchBoxItem
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$CatchBoxItemCopyWith<CatchBoxItem> get copyWith => _$CatchBoxItemCopyWithImpl<CatchBoxItem>(this as CatchBoxItem, _$identity);

  /// Serializes this CatchBoxItem to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is CatchBoxItem&&(identical(other.id, id) || other.id == id)&&(identical(other.userId, userId) || other.userId == userId)&&(identical(other.kind, kind) || other.kind == kind)&&(identical(other.leagueId, leagueId) || other.leagueId == leagueId)&&(identical(other.leagueTitle, leagueTitle) || other.leagueTitle == leagueTitle)&&(identical(other.leagueRule, leagueRule) || other.leagueRule == leagueRule)&&(identical(other.leagueEndTime, leagueEndTime) || other.leagueEndTime == leagueEndTime)&&(identical(other.photoFile, photoFile) || other.photoFile == photoFile)&&(identical(other.aspectRatio, aspectRatio) || other.aspectRatio == aspectRatio)&&(identical(other.monoAtCaptureMs, monoAtCaptureMs) || other.monoAtCaptureMs == monoAtCaptureMs)&&(identical(other.wallAtCaptureMs, wallAtCaptureMs) || other.wallAtCaptureMs == wallAtCaptureMs)&&(identical(other.length, length) || other.length == length)&&(identical(other.weight, weight) || other.weight == weight)&&(identical(other.caption, caption) || other.caption == caption)&&(identical(other.lat, lat) || other.lat == lat)&&(identical(other.lng, lng) || other.lng == lng)&&(identical(other.location, location) || other.location == location)&&(identical(other.status, status) || other.status == status)&&(identical(other.rejectReason, rejectReason) || other.rejectReason == rejectReason)&&(identical(other.attempts, attempts) || other.attempts == attempts)&&(identical(other.nextAttemptAt, nextAttemptAt) || other.nextAttemptAt == nextAttemptAt)&&(identical(other.imageHash, imageHash) || other.imageHash == imageHash)&&(identical(other.uploadedImageUrl, uploadedImageUrl) || other.uploadedImageUrl == uploadedImageUrl));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hashAll([runtimeType,id,userId,kind,leagueId,leagueTitle,leagueRule,leagueEndTime,photoFile,aspectRatio,monoAtCaptureMs,wallAtCaptureMs,length,weight,caption,lat,lng,location,status,rejectReason,attempts,nextAttemptAt,imageHash,uploadedImageUrl]);

@override
String toString() {
  return 'CatchBoxItem(id: $id, userId: $userId, kind: $kind, leagueId: $leagueId, leagueTitle: $leagueTitle, leagueRule: $leagueRule, leagueEndTime: $leagueEndTime, photoFile: $photoFile, aspectRatio: $aspectRatio, monoAtCaptureMs: $monoAtCaptureMs, wallAtCaptureMs: $wallAtCaptureMs, length: $length, weight: $weight, caption: $caption, lat: $lat, lng: $lng, location: $location, status: $status, rejectReason: $rejectReason, attempts: $attempts, nextAttemptAt: $nextAttemptAt, imageHash: $imageHash, uploadedImageUrl: $uploadedImageUrl)';
}


}

/// @nodoc
abstract mixin class $CatchBoxItemCopyWith<$Res>  {
  factory $CatchBoxItemCopyWith(CatchBoxItem value, $Res Function(CatchBoxItem) _then) = _$CatchBoxItemCopyWithImpl;
@useResult
$Res call({
 String id, String userId, CatchKind kind, String? leagueId, String? leagueTitle, String? leagueRule,@LocalDateTimeNullableConverter() DateTime? leagueEndTime, String photoFile, double? aspectRatio, int? monoAtCaptureMs, int wallAtCaptureMs, double? length, double? weight, String? caption, double? lat, double? lng, String? location, CatchBoxStatus status, CatchRejectReason? rejectReason, int attempts,@LocalDateTimeNullableConverter() DateTime? nextAttemptAt, String? imageHash, String? uploadedImageUrl
});




}
/// @nodoc
class _$CatchBoxItemCopyWithImpl<$Res>
    implements $CatchBoxItemCopyWith<$Res> {
  _$CatchBoxItemCopyWithImpl(this._self, this._then);

  final CatchBoxItem _self;
  final $Res Function(CatchBoxItem) _then;

/// Create a copy of CatchBoxItem
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? id = null,Object? userId = null,Object? kind = null,Object? leagueId = freezed,Object? leagueTitle = freezed,Object? leagueRule = freezed,Object? leagueEndTime = freezed,Object? photoFile = null,Object? aspectRatio = freezed,Object? monoAtCaptureMs = freezed,Object? wallAtCaptureMs = null,Object? length = freezed,Object? weight = freezed,Object? caption = freezed,Object? lat = freezed,Object? lng = freezed,Object? location = freezed,Object? status = null,Object? rejectReason = freezed,Object? attempts = null,Object? nextAttemptAt = freezed,Object? imageHash = freezed,Object? uploadedImageUrl = freezed,}) {
  return _then(_self.copyWith(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,userId: null == userId ? _self.userId : userId // ignore: cast_nullable_to_non_nullable
as String,kind: null == kind ? _self.kind : kind // ignore: cast_nullable_to_non_nullable
as CatchKind,leagueId: freezed == leagueId ? _self.leagueId : leagueId // ignore: cast_nullable_to_non_nullable
as String?,leagueTitle: freezed == leagueTitle ? _self.leagueTitle : leagueTitle // ignore: cast_nullable_to_non_nullable
as String?,leagueRule: freezed == leagueRule ? _self.leagueRule : leagueRule // ignore: cast_nullable_to_non_nullable
as String?,leagueEndTime: freezed == leagueEndTime ? _self.leagueEndTime : leagueEndTime // ignore: cast_nullable_to_non_nullable
as DateTime?,photoFile: null == photoFile ? _self.photoFile : photoFile // ignore: cast_nullable_to_non_nullable
as String,aspectRatio: freezed == aspectRatio ? _self.aspectRatio : aspectRatio // ignore: cast_nullable_to_non_nullable
as double?,monoAtCaptureMs: freezed == monoAtCaptureMs ? _self.monoAtCaptureMs : monoAtCaptureMs // ignore: cast_nullable_to_non_nullable
as int?,wallAtCaptureMs: null == wallAtCaptureMs ? _self.wallAtCaptureMs : wallAtCaptureMs // ignore: cast_nullable_to_non_nullable
as int,length: freezed == length ? _self.length : length // ignore: cast_nullable_to_non_nullable
as double?,weight: freezed == weight ? _self.weight : weight // ignore: cast_nullable_to_non_nullable
as double?,caption: freezed == caption ? _self.caption : caption // ignore: cast_nullable_to_non_nullable
as String?,lat: freezed == lat ? _self.lat : lat // ignore: cast_nullable_to_non_nullable
as double?,lng: freezed == lng ? _self.lng : lng // ignore: cast_nullable_to_non_nullable
as double?,location: freezed == location ? _self.location : location // ignore: cast_nullable_to_non_nullable
as String?,status: null == status ? _self.status : status // ignore: cast_nullable_to_non_nullable
as CatchBoxStatus,rejectReason: freezed == rejectReason ? _self.rejectReason : rejectReason // ignore: cast_nullable_to_non_nullable
as CatchRejectReason?,attempts: null == attempts ? _self.attempts : attempts // ignore: cast_nullable_to_non_nullable
as int,nextAttemptAt: freezed == nextAttemptAt ? _self.nextAttemptAt : nextAttemptAt // ignore: cast_nullable_to_non_nullable
as DateTime?,imageHash: freezed == imageHash ? _self.imageHash : imageHash // ignore: cast_nullable_to_non_nullable
as String?,uploadedImageUrl: freezed == uploadedImageUrl ? _self.uploadedImageUrl : uploadedImageUrl // ignore: cast_nullable_to_non_nullable
as String?,
  ));
}

}


/// Adds pattern-matching-related methods to [CatchBoxItem].
extension CatchBoxItemPatterns on CatchBoxItem {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _CatchBoxItem value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _CatchBoxItem() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _CatchBoxItem value)  $default,){
final _that = this;
switch (_that) {
case _CatchBoxItem():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _CatchBoxItem value)?  $default,){
final _that = this;
switch (_that) {
case _CatchBoxItem() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String id,  String userId,  CatchKind kind,  String? leagueId,  String? leagueTitle,  String? leagueRule, @LocalDateTimeNullableConverter()  DateTime? leagueEndTime,  String photoFile,  double? aspectRatio,  int? monoAtCaptureMs,  int wallAtCaptureMs,  double? length,  double? weight,  String? caption,  double? lat,  double? lng,  String? location,  CatchBoxStatus status,  CatchRejectReason? rejectReason,  int attempts, @LocalDateTimeNullableConverter()  DateTime? nextAttemptAt,  String? imageHash,  String? uploadedImageUrl)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _CatchBoxItem() when $default != null:
return $default(_that.id,_that.userId,_that.kind,_that.leagueId,_that.leagueTitle,_that.leagueRule,_that.leagueEndTime,_that.photoFile,_that.aspectRatio,_that.monoAtCaptureMs,_that.wallAtCaptureMs,_that.length,_that.weight,_that.caption,_that.lat,_that.lng,_that.location,_that.status,_that.rejectReason,_that.attempts,_that.nextAttemptAt,_that.imageHash,_that.uploadedImageUrl);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String id,  String userId,  CatchKind kind,  String? leagueId,  String? leagueTitle,  String? leagueRule, @LocalDateTimeNullableConverter()  DateTime? leagueEndTime,  String photoFile,  double? aspectRatio,  int? monoAtCaptureMs,  int wallAtCaptureMs,  double? length,  double? weight,  String? caption,  double? lat,  double? lng,  String? location,  CatchBoxStatus status,  CatchRejectReason? rejectReason,  int attempts, @LocalDateTimeNullableConverter()  DateTime? nextAttemptAt,  String? imageHash,  String? uploadedImageUrl)  $default,) {final _that = this;
switch (_that) {
case _CatchBoxItem():
return $default(_that.id,_that.userId,_that.kind,_that.leagueId,_that.leagueTitle,_that.leagueRule,_that.leagueEndTime,_that.photoFile,_that.aspectRatio,_that.monoAtCaptureMs,_that.wallAtCaptureMs,_that.length,_that.weight,_that.caption,_that.lat,_that.lng,_that.location,_that.status,_that.rejectReason,_that.attempts,_that.nextAttemptAt,_that.imageHash,_that.uploadedImageUrl);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String id,  String userId,  CatchKind kind,  String? leagueId,  String? leagueTitle,  String? leagueRule, @LocalDateTimeNullableConverter()  DateTime? leagueEndTime,  String photoFile,  double? aspectRatio,  int? monoAtCaptureMs,  int wallAtCaptureMs,  double? length,  double? weight,  String? caption,  double? lat,  double? lng,  String? location,  CatchBoxStatus status,  CatchRejectReason? rejectReason,  int attempts, @LocalDateTimeNullableConverter()  DateTime? nextAttemptAt,  String? imageHash,  String? uploadedImageUrl)?  $default,) {final _that = this;
switch (_that) {
case _CatchBoxItem() when $default != null:
return $default(_that.id,_that.userId,_that.kind,_that.leagueId,_that.leagueTitle,_that.leagueRule,_that.leagueEndTime,_that.photoFile,_that.aspectRatio,_that.monoAtCaptureMs,_that.wallAtCaptureMs,_that.length,_that.weight,_that.caption,_that.lat,_that.lng,_that.location,_that.status,_that.rejectReason,_that.attempts,_that.nextAttemptAt,_that.imageHash,_that.uploadedImageUrl);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _CatchBoxItem extends CatchBoxItem {
  const _CatchBoxItem({required this.id, required this.userId, required this.kind, this.leagueId, this.leagueTitle, this.leagueRule, @LocalDateTimeNullableConverter() this.leagueEndTime, required this.photoFile, this.aspectRatio, this.monoAtCaptureMs, required this.wallAtCaptureMs, this.length, this.weight, this.caption, this.lat, this.lng, this.location, this.status = CatchBoxStatus.draft, this.rejectReason, this.attempts = 0, @LocalDateTimeNullableConverter() this.nextAttemptAt, this.imageHash, this.uploadedImageUrl}): super._();
  factory _CatchBoxItem.fromJson(Map<String, dynamic> json) => _$CatchBoxItemFromJson(json);

/// 촬영 ID. 서버에서도 같은 조과를 한 번만 받는 열쇠다.
@override final  String id;
@override final  String userId;
@override final  CatchKind kind;
@override final  String? leagueId;
@override final  String? leagueTitle;
@override final  String? leagueRule;
@override@LocalDateTimeNullableConverter() final  DateTime? leagueEndTime;
@override final  String photoFile;
@override final  double? aspectRatio;
@override final  int? monoAtCaptureMs;
@override final  int wallAtCaptureMs;
@override final  double? length;
@override final  double? weight;
@override final  String? caption;
@override final  double? lat;
@override final  double? lng;
@override final  String? location;
@override@JsonKey() final  CatchBoxStatus status;
@override final  CatchRejectReason? rejectReason;
@override@JsonKey() final  int attempts;
@override@LocalDateTimeNullableConverter() final  DateTime? nextAttemptAt;
@override final  String? imageHash;
@override final  String? uploadedImageUrl;

/// Create a copy of CatchBoxItem
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$CatchBoxItemCopyWith<_CatchBoxItem> get copyWith => __$CatchBoxItemCopyWithImpl<_CatchBoxItem>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$CatchBoxItemToJson(this, );
}

@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _CatchBoxItem&&(identical(other.id, id) || other.id == id)&&(identical(other.userId, userId) || other.userId == userId)&&(identical(other.kind, kind) || other.kind == kind)&&(identical(other.leagueId, leagueId) || other.leagueId == leagueId)&&(identical(other.leagueTitle, leagueTitle) || other.leagueTitle == leagueTitle)&&(identical(other.leagueRule, leagueRule) || other.leagueRule == leagueRule)&&(identical(other.leagueEndTime, leagueEndTime) || other.leagueEndTime == leagueEndTime)&&(identical(other.photoFile, photoFile) || other.photoFile == photoFile)&&(identical(other.aspectRatio, aspectRatio) || other.aspectRatio == aspectRatio)&&(identical(other.monoAtCaptureMs, monoAtCaptureMs) || other.monoAtCaptureMs == monoAtCaptureMs)&&(identical(other.wallAtCaptureMs, wallAtCaptureMs) || other.wallAtCaptureMs == wallAtCaptureMs)&&(identical(other.length, length) || other.length == length)&&(identical(other.weight, weight) || other.weight == weight)&&(identical(other.caption, caption) || other.caption == caption)&&(identical(other.lat, lat) || other.lat == lat)&&(identical(other.lng, lng) || other.lng == lng)&&(identical(other.location, location) || other.location == location)&&(identical(other.status, status) || other.status == status)&&(identical(other.rejectReason, rejectReason) || other.rejectReason == rejectReason)&&(identical(other.attempts, attempts) || other.attempts == attempts)&&(identical(other.nextAttemptAt, nextAttemptAt) || other.nextAttemptAt == nextAttemptAt)&&(identical(other.imageHash, imageHash) || other.imageHash == imageHash)&&(identical(other.uploadedImageUrl, uploadedImageUrl) || other.uploadedImageUrl == uploadedImageUrl));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hashAll([runtimeType,id,userId,kind,leagueId,leagueTitle,leagueRule,leagueEndTime,photoFile,aspectRatio,monoAtCaptureMs,wallAtCaptureMs,length,weight,caption,lat,lng,location,status,rejectReason,attempts,nextAttemptAt,imageHash,uploadedImageUrl]);

@override
String toString() {
  return 'CatchBoxItem(id: $id, userId: $userId, kind: $kind, leagueId: $leagueId, leagueTitle: $leagueTitle, leagueRule: $leagueRule, leagueEndTime: $leagueEndTime, photoFile: $photoFile, aspectRatio: $aspectRatio, monoAtCaptureMs: $monoAtCaptureMs, wallAtCaptureMs: $wallAtCaptureMs, length: $length, weight: $weight, caption: $caption, lat: $lat, lng: $lng, location: $location, status: $status, rejectReason: $rejectReason, attempts: $attempts, nextAttemptAt: $nextAttemptAt, imageHash: $imageHash, uploadedImageUrl: $uploadedImageUrl)';
}


}

/// @nodoc
abstract mixin class _$CatchBoxItemCopyWith<$Res> implements $CatchBoxItemCopyWith<$Res> {
  factory _$CatchBoxItemCopyWith(_CatchBoxItem value, $Res Function(_CatchBoxItem) _then) = __$CatchBoxItemCopyWithImpl;
@override @useResult
$Res call({
 String id, String userId, CatchKind kind, String? leagueId, String? leagueTitle, String? leagueRule,@LocalDateTimeNullableConverter() DateTime? leagueEndTime, String photoFile, double? aspectRatio, int? monoAtCaptureMs, int wallAtCaptureMs, double? length, double? weight, String? caption, double? lat, double? lng, String? location, CatchBoxStatus status, CatchRejectReason? rejectReason, int attempts,@LocalDateTimeNullableConverter() DateTime? nextAttemptAt, String? imageHash, String? uploadedImageUrl
});




}
/// @nodoc
class __$CatchBoxItemCopyWithImpl<$Res>
    implements _$CatchBoxItemCopyWith<$Res> {
  __$CatchBoxItemCopyWithImpl(this._self, this._then);

  final _CatchBoxItem _self;
  final $Res Function(_CatchBoxItem) _then;

/// Create a copy of CatchBoxItem
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? id = null,Object? userId = null,Object? kind = null,Object? leagueId = freezed,Object? leagueTitle = freezed,Object? leagueRule = freezed,Object? leagueEndTime = freezed,Object? photoFile = null,Object? aspectRatio = freezed,Object? monoAtCaptureMs = freezed,Object? wallAtCaptureMs = null,Object? length = freezed,Object? weight = freezed,Object? caption = freezed,Object? lat = freezed,Object? lng = freezed,Object? location = freezed,Object? status = null,Object? rejectReason = freezed,Object? attempts = null,Object? nextAttemptAt = freezed,Object? imageHash = freezed,Object? uploadedImageUrl = freezed,}) {
  return _then(_CatchBoxItem(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,userId: null == userId ? _self.userId : userId // ignore: cast_nullable_to_non_nullable
as String,kind: null == kind ? _self.kind : kind // ignore: cast_nullable_to_non_nullable
as CatchKind,leagueId: freezed == leagueId ? _self.leagueId : leagueId // ignore: cast_nullable_to_non_nullable
as String?,leagueTitle: freezed == leagueTitle ? _self.leagueTitle : leagueTitle // ignore: cast_nullable_to_non_nullable
as String?,leagueRule: freezed == leagueRule ? _self.leagueRule : leagueRule // ignore: cast_nullable_to_non_nullable
as String?,leagueEndTime: freezed == leagueEndTime ? _self.leagueEndTime : leagueEndTime // ignore: cast_nullable_to_non_nullable
as DateTime?,photoFile: null == photoFile ? _self.photoFile : photoFile // ignore: cast_nullable_to_non_nullable
as String,aspectRatio: freezed == aspectRatio ? _self.aspectRatio : aspectRatio // ignore: cast_nullable_to_non_nullable
as double?,monoAtCaptureMs: freezed == monoAtCaptureMs ? _self.monoAtCaptureMs : monoAtCaptureMs // ignore: cast_nullable_to_non_nullable
as int?,wallAtCaptureMs: null == wallAtCaptureMs ? _self.wallAtCaptureMs : wallAtCaptureMs // ignore: cast_nullable_to_non_nullable
as int,length: freezed == length ? _self.length : length // ignore: cast_nullable_to_non_nullable
as double?,weight: freezed == weight ? _self.weight : weight // ignore: cast_nullable_to_non_nullable
as double?,caption: freezed == caption ? _self.caption : caption // ignore: cast_nullable_to_non_nullable
as String?,lat: freezed == lat ? _self.lat : lat // ignore: cast_nullable_to_non_nullable
as double?,lng: freezed == lng ? _self.lng : lng // ignore: cast_nullable_to_non_nullable
as double?,location: freezed == location ? _self.location : location // ignore: cast_nullable_to_non_nullable
as String?,status: null == status ? _self.status : status // ignore: cast_nullable_to_non_nullable
as CatchBoxStatus,rejectReason: freezed == rejectReason ? _self.rejectReason : rejectReason // ignore: cast_nullable_to_non_nullable
as CatchRejectReason?,attempts: null == attempts ? _self.attempts : attempts // ignore: cast_nullable_to_non_nullable
as int,nextAttemptAt: freezed == nextAttemptAt ? _self.nextAttemptAt : nextAttemptAt // ignore: cast_nullable_to_non_nullable
as DateTime?,imageHash: freezed == imageHash ? _self.imageHash : imageHash // ignore: cast_nullable_to_non_nullable
as String?,uploadedImageUrl: freezed == uploadedImageUrl ? _self.uploadedImageUrl : uploadedImageUrl // ignore: cast_nullable_to_non_nullable
as String?,
  ));
}


}

// dart format on
