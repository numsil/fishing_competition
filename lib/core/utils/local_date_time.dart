import 'package:freezed_annotation/freezed_annotation.dart';

/// 서버 시각 ↔ 화면 시각 변환. **DB 는 UTC, 화면은 로컬.**
///
/// 이게 없어서 리그 시각이 9시간 밀려 있었다. 저장할 때 `.toUtc()` 를
/// 빼먹으면 `toIso8601String()` 이 시간대 표시 없는 `"2026-12-02T15:00:00.000"`
/// 을 만들고, `timestamptz` 컬럼은 **표시가 없으면 UTC 로 간주**해서
/// 한국시간 익일 00:00 으로 저장한다.
///
/// 읽을 때 `.toLocal()` 이 없으면 `DateTime.parse` 가 UTC DateTime 을 주고,
/// `DateFormat` 은 그 UTC 벽시계를 그대로 찍는다. 그래서 **두 실수가 서로를
/// 상쇄해 화면만 멀쩡해 보였다.** 틀어진 것은 서버뿐이라
/// `end_time < NOW()` 비교가 9시간 늦게 성립했고, 대회가 끝난 뒤로도 9시간
/// 동안 조과 등록 버튼이 살아 있었다.
///
/// 한쪽만 고치면 상쇄가 깨져 화면이 9시간 틀어진다. 그래서 읽기와 쓰기를
/// **한 곳에 묶어** 둔다.
class LocalDateTimeConverter implements JsonConverter<DateTime, String> {
  const LocalDateTimeConverter();

  @override
  DateTime fromJson(String json) => DateTime.parse(json).toLocal();

  @override
  String toJson(DateTime object) => object.toUtc().toIso8601String();
}

/// 널 허용 필드용.
class LocalDateTimeNullableConverter
    implements JsonConverter<DateTime?, String?> {
  const LocalDateTimeNullableConverter();

  @override
  DateTime? fromJson(String? json) =>
      json == null ? null : DateTime.parse(json).toLocal();

  @override
  String? toJson(DateTime? object) => object?.toUtc().toIso8601String();
}

/// 서버로 보낼 시각 문자열. 모델을 거치지 않고 직접 쓰는 곳(리포지토리의
/// insert/update 맵)에서 쓴다.
///
/// `toIso8601String()` 을 그냥 부르지 말 것 — 그게 이 버그의 원인이었다.
String toServerTime(DateTime t) => t.toUtc().toIso8601String();
