import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/presentation/widgets/live_league_bar.dart';
import '../../league/data/league_model.dart';

/// 진행 중인 내 리그 정보를 폰에 적어 둔다 (스펙 §5-4).
///
/// 인터넷이 없는 낚시터에서 앱을 처음부터 켜도 촬영 입구를 보여 주기
/// 위해서다. 최종 판단은 올릴 때 서버가 한다. 참가가 **승인된** 리그만
/// 들어간다 (getMyJoinedLeagues 가 거른다).
class MyLeagueCache {
  const MyLeagueCache();

  static String _key(String userId) => 'my_league_cache.$userId';

  /// 실패해도 예외를 내지 않는다. 캐시는 보조 수단이다.
  Future<void> save(String userId, List<League> leagues) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
          _key(userId), jsonEncode(leagues.map((l) => l.toJson()).toList()));
    } catch (e) {
      debugPrint('[MyLeagueCache] 저장 실패: $e');
    }
  }

  /// 없거나 읽을 수 없으면 빈 목록.
  Future<List<League>> load(String userId) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_key(userId));
      if (raw == null) return [];
      return (jsonDecode(raw) as List)
          .map((e) => League.fromJson(e as Map<String, dynamic>))
          .toList();
    } catch (e) {
      debugPrint('[MyLeagueCache] 읽기 실패: $e');
      return [];
    }
  }
}

/// 촬영 입구에 보일 리그: 지금이 리그 시간 안인 것.
///
/// 적어 둔 상태가 '모집 중'이어도 시간 안이면 넣는다. 인터넷이 없는 사이
/// 호스트가 시작했을 수 있다. 완료·취소로 알고 있는 리그만 뺀다.
List<League> captureCandidates(List<League> leagues, DateTime now) =>
    leagues.where((l) {
      if (!now.isBefore(l.endTime)) return false;
      if (l.status == 'in_progress') return true;
      if (l.status == 'recruiting') return !now.isBefore(l.startTime);
      return false;
    }).toList();

/// 가운데 버튼 길게 누르기로 찍을 때 들어갈 리그.
///
/// 하단 라이브 바와 같은 리그를 먼저 고른다 (스펙 §5-5). 없으면 시간 안의
/// 후보 중 종료가 가장 이른 것.
League? pickCaptureLeague(List<League> leagues, DateTime now) {
  final live = pickLiveLeague(leagues, now);
  if (live != null) return live;
  League? best;
  for (final l in captureCandidates(leagues, now)) {
    if (best == null || l.endTime.isBefore(best.endTime)) best = l;
  }
  return best;
}
