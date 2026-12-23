// ignore_for_file: invalid_annotation_target
import 'package:freezed_annotation/freezed_annotation.dart';

import '../../../core/utils/local_date_time.dart';

part 'league_model.freezed.dart';
part 'league_model.g.dart';

@freezed
abstract class League with _$League {
  /// freezed 는 클래스에 getter 를 두려면 private 생성자를 요구한다.
  const League._();

  const factory League({
    required String id,
    @JsonKey(name: 'host_id') required String hostId,
    required String title,
    String? description,
    @JsonKey(name: 'short_description') String? shortDescription,
    required String location,
    double? lat,
    double? lng,
    // DB 는 UTC, 화면은 로컬. 이 변환기가 없으면 DateFormat 이 UTC 벽시계를
    // 그대로 찍어, 저장 쪽 실수와 상쇄되며 화면만 맞아 보인다.
    @JsonKey(name: 'start_time')
    @LocalDateTimeConverter()
    required DateTime startTime,
    @JsonKey(name: 'end_time')
    @LocalDateTimeConverter()
    required DateTime endTime,
    @JsonKey(name: 'entry_fee') @Default(0) int entryFee,
    @JsonKey(name: 'max_participants') @Default(100) int maxParticipants,
    @Default('recruiting') String status,
    @JsonKey(name: 'fish_types') @Default('배스') String fishTypes,
    @Default('최대어') String rule,
    @JsonKey(name: 'catch_limit') @Default(1) int catchLimit,
    @JsonKey(name: 'prize_info') String? prizeInfo,
    @JsonKey(name: 'is_public') @Default(true) bool isPublic,
    /// 비공개 리그에 참가 비밀번호가 걸려 있는가.
    ///
    /// 비밀번호 자체는 해시로만 서버에 있고 내려오지 않는다. 앱은 참가
    /// 버튼을 '비밀번호 입력' 으로 그릴지 '초대 전용' 안내로 그릴지만
    /// 알면 되므로 이 플래그 하나로 충분하다.
    @JsonKey(name: 'has_join_password') @Default(false) bool hasJoinPassword,
    @JsonKey(name: 'allow_gallery') @Default(true) bool allowGallery,
    @JsonKey(name: 'is_team_mode') @Default(false) bool isTeamMode,
    @JsonKey(name: 'team_assign_mode') @Default('host') String teamAssignMode,
    @JsonKey(name: 'team_capacity') @Default(0) int teamCapacity,
    @JsonKey(name: 'intro_image_urls') @Default([]) List<String> introImageUrls,
    /// 블라인드 리그 — 진행중인 동안 남의 조과·순위를 개설자·관리자만 본다.
    /// 서버가 가린다(읽기 규칙·순위 함수). 앱은 [resultsHidden] 으로 안내만 그린다.
    @JsonKey(name: 'is_blind') @Default(false) bool isBlind,
    /// 서버가 계산해 주는 자동 종료 시각(계산된 칸). 리그 하나를 읽을 때만
    /// 내려오고, 목록·옛 캐시에서는 없다. 앱은 보여 주기만 한다 — 규칙을 앱이
    /// 따로 들고 있으면 서버 규칙을 바꾸는 날 문구가 틀린다.
    @JsonKey(name: 'auto_end_at')
    @LocalDateTimeNullableConverter()
    DateTime? autoEndAt,
    @JsonKey(name: 'created_at') required DateTime createdAt,
    // 조인된 데이터
    @JsonKey(includeFromJson: false, includeToJson: false) @Default(0) int participantsCount,
    @JsonKey(includeFromJson: false, includeToJson: false) @Default('') String hostUsername,
    @JsonKey(includeFromJson: false, includeToJson: false) String? hostAvatarUrl,
  }) = _League;

  factory League.fromJson(Map<String, dynamic> json) => _$LeagueFromJson(json);

  /// 참가자가 직접 팀을 고를 수 있는 리그인가.
  ///
  /// 팀전을 끄면 team_assign_mode 는 보존되므로(되돌릴 수 있게),
  /// isTeamMode 를 같이 봐야 개인전 리그에 배너가 뜨지 않는다.
  bool get isSelfPick => isTeamMode && teamAssignMode == 'self';

  /// 남의 조과·순위가 가려진 동안인가(블라인드 + 진행중). 끝나면 결과 공개.
  ///
  /// 모집중은 가리지 않는다 — 참가자 명단을 순위 함수로 그려서 가리면 명단이
  /// 빈다. 서버의 가림 조건(`is_blind AND status = 'in_progress'`)과 같다.
  bool get resultsHidden => isBlind && status == 'in_progress';

  /// 끝나는 시각이 지났는가. 그 순간부터 지난 것으로 본다.
  bool isPastEndTime(DateTime now) => !now.isBefore(endTime);

  /// 팀을 옮길 수 없는가 — 끝남·취소, 또는 끝나는 시각이 지남(서버도 막는다).
  bool teamLocked(DateTime now) =>
      status == 'completed' || status == 'canceled' || isPastEndTime(now);
}
