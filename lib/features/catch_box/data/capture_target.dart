import 'package:flutter/foundation.dart';

import '../../../core/services/catch_camera_service.dart';
import '../../league/data/league_model.dart';

/// 찍은 사진이 들어갈 곳: 리그 조과 또는 개인 기록.
///
/// 리그 정보는 찍는 순간 폰에 있던 값(내 리그 캐시)을 그대로 적어 둔다.
/// 최종 판단은 올릴 때 서버가 한다.
@immutable
class CaptureTarget {
  const CaptureTarget.personal()
      : kind = CatchKind.personal,
        leagueId = null,
        leagueTitle = null,
        leagueRule = null,
        leagueEndTime = null;

  CaptureTarget.league(League l)
      : kind = CatchKind.league,
        leagueId = l.id,
        leagueTitle = l.title,
        leagueRule = l.rule,
        leagueEndTime = l.endTime;

  /// 앱이 복구한 사진인데 그 리그가 캐시에 없을 때.
  const CaptureTarget.unknownLeague(String this.leagueId)
      : kind = CatchKind.league,
        leagueTitle = null,
        leagueRule = null,
        leagueEndTime = null;

  /// 보관함 항목에 적힌 값으로 되살릴 때 ([CatchBoxItem.target]).
  const CaptureTarget.stored({
    required this.kind,
    this.leagueId,
    this.leagueTitle,
    this.leagueRule,
    this.leagueEndTime,
  });

  final CatchKind kind;
  final String? leagueId;
  final String? leagueTitle;
  final String? leagueRule;
  final DateTime? leagueEndTime;

  String get label =>
      kind == CatchKind.personal ? '개인 기록' : (leagueTitle ?? '리그 조과');

  bool get isWeightRule => leagueRule == '무게';
}
