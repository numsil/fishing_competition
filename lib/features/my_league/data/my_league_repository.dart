import 'dart:async';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../auth/data/auth_repository.dart';
import '../../league/data/league_model.dart';

part 'my_league_repository.g.dart';

class SeasonStats {
  final int? bestRank;
  final double? maxFishLength;
  final int? totalFishCount;

  const SeasonStats({this.bestRank, this.maxFishLength, this.totalFishCount});
}

class MyLeagueRepository {
  final SupabaseClient _supabase;

  MyLeagueRepository(this._supabase);

  Future<Map<String, List<League>>> getMyLeagues() async {
    final userId = _supabase.auth.currentUser?.id;
    if (userId == null) throw Exception('Not logged in');

    // 1. Hosted leagues
    final hostedRes = await _supabase
        .from('leagues')
        .select('id, host_id, title, short_description, location, status, start_time, end_time, entry_fee, max_participants, is_public, has_join_password, is_team_mode, team_assign_mode, team_capacity, created_at, league_participants(count), users!host_id(username)')
        .eq('host_id', userId)
        .eq('league_participants.status', 'approved')
        .order('created_at', ascending: false);

    // 2. Participated leagues
    final participatedRes = await _supabase
        .from('league_participants')
        .select('leagues(id, host_id, title, short_description, location, status, start_time, end_time, entry_fee, max_participants, is_public, has_join_password, is_team_mode, team_assign_mode, team_capacity, created_at, league_participants(count), users!host_id(username))')
        .eq('user_id', userId)
        .eq('leagues.league_participants.status', 'approved')
        .order('joined_at', ascending: false);

    final hosted = hostedRes.map((data) => _mapLeague(data)).toList();

    final participated = participatedRes.map((data) {
      final leagueData = data['leagues'] as Map<String, dynamic>;
      return _mapLeague(leagueData);
    }).toList();

    return {
      'hosted': hosted,
      'participated': participated,
    };
  }

  Future<SeasonStats> getSeasonStats() async {
    final userId = _supabase.auth.currentUser?.id;
    if (userId == null) throw Exception('Not logged in');

    final res = await _supabase.rpc(
      'get_user_season_stats',
      params: {'p_user_id': userId},
    ) as List;

    if (res.isEmpty) return const SeasonStats();

    final row = res.first as Map<String, dynamic>;
    return SeasonStats(
      bestRank: (row['best_rank'] as num?)?.toInt(),
      maxFishLength: (row['max_fish_length'] as num?)?.toDouble(),
      totalFishCount: (row['total_fish_count'] as num?)?.toInt(),
    );
  }

  League _mapLeague(Map<String, dynamic> data) {
    int pCount = 0;
    final lp = data['league_participants'];
    if (lp is List && lp.isNotEmpty) {
      pCount = (lp[0] as Map)['count'] as int? ?? 0;
    }
    // 리그 목록 상단의 '내 리그' 섹션이 전체 목록과 **같은 카드**를 쓴다.
    // 호스트명·간단소개·참가비가 비면 내 리그만 빈 칸이 생긴다.
    final hostUsername = (data['users'] as Map?)?['username'] as String? ?? '';
    return League.fromJson(data).copyWith(
      participantsCount: pCount,
      hostUsername: hostUsername,
    );
  }
}

@riverpod
MyLeagueRepository myLeagueRepository(MyLeagueRepositoryRef ref) {
  return MyLeagueRepository(Supabase.instance.client);
}

@riverpod
Future<Map<String, List<League>>> myLeagues(MyLeaguesRef ref) {
  // 로그인/로그아웃 시만 재빌드 (TOKEN_REFRESHED는 무시)
  ref.watch(authStateProvider.select(
    (async) => async.valueOrNull?.session?.user.id,
  ));
  final link = ref.keepAlive();
  Timer(const Duration(minutes: 5), link.close);
  return ref.watch(myLeagueRepositoryProvider).getMyLeagues();
}

@riverpod
Future<SeasonStats> mySeasonStats(MySeasonStatsRef ref) {
  ref.watch(authStateProvider.select(
    (async) => async.valueOrNull?.session?.user.id,
  ));
  final link = ref.keepAlive();
  Timer(const Duration(minutes: 3), link.close);
  return ref.watch(myLeagueRepositoryProvider).getSeasonStats();
}
