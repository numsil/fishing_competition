import 'dart:async';
import '../../../core/utils/local_date_time.dart';
import 'package:image_picker/image_picker.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../feed/data/post_model.dart';
import '../../../core/utils/storage_cleanup.dart';
import 'league_model.dart';
import '../../auth/data/auth_repository.dart';
import '../../catch_box/data/my_league_cache.dart';
import 'league_team_model.dart';
import '../../../core/utils/load_error_text.dart';

part 'league_repository.g.dart';

/// 리그가 성립하는 최소 인원.
///
/// 혼자 하는 리그는 없다 — 겨룰 상대가 있어야 순위도 기록도 뜻이 생긴다.
/// 개설할 때의 정원 하한이자, 대회를 시작할 수 있는 참가자 수 하한이다.
/// 서버도 같은 값으로 막는다 (마이그레이션 20261201_min_participants_to_start).
const int kMinLeagueParticipants = 2;

/// 참가 비밀번호 최소 길이. 1234 같은 짧은 숫자를 허용하되 빈 값·한 자는
/// 막는다 — 비번방의 비번은 외워서 단톡방에 적는 용도다.
const int kMinJoinPasswordLength = 2;

const int kLeagueListPageSize = 20;

// ── 순위 항목 모델 ──────────────────────────────────────
class LeagueRankEntry {
  final String userId;
  final String username;
  /// 프로필에 `@` 와 함께 보이는 고유 이름. 팀원 추가·이동 시트의
  /// 검색이 닉네임과 함께 이 값도 본다.
  final String userKey;
  final String? avatarUrl;
  final double? bestLength;   // 최대어 (cm)
  final double totalLength;   // 합산 길이 (cm)
  final int totalCount;       // 총 마릿수
  final int totalScore;       // 점수 합산
  final int bestScore;        // 단일 최고 점수
  final String fishType;
  final bool isLunker;

  const LeagueRankEntry({
    required this.userId,
    required this.username,
    this.userKey = '',
    this.avatarUrl,
    this.bestLength,
    required this.totalLength,
    required this.totalCount,
    required this.totalScore,
    required this.bestScore,
    required this.fishType,
    required this.isLunker,
  });
}

// ── 대기 참가자 모델 ──────────────────────────────────────
class LeaguePendingEntry {
  const LeaguePendingEntry({
    required this.userId,
    required this.username,
    required this.joinedAt,
    this.avatarUrl,
  });
  final String userId;
  final String username;
  final DateTime joinedAt;
  final String? avatarUrl;
}

// ── 참가자(승인됨) 모델 ────────────────────────────────────
/// 리그에 참가한(승인된) 사람 — 얼굴과 이름만.
///
/// 블라인드 탭의 참가자 목록용(2026-12-22). 조과·점수·마릿수는 순위를
/// 짐작하게 하므로 일부러 싣지 않는다.
class LeagueMember {
  const LeagueMember({
    required this.userId,
    required this.username,
    this.avatarUrl,
  });
  final String userId;
  final String username;
  final String? avatarUrl;
}

/// 조과 수치 수정 결과 (RPC 반환값).
class CatchMeasureResult {
  const CatchMeasureResult({
    required this.length,
    required this.weight,
    required this.score,
    required this.isLunker,
  });

  final double? length;
  final double? weight;
  final int score;
  final bool isLunker;
}

/// 수치 수정 실패 사유를 사용자 문구로 변환.
String catchMeasureErrorMessage(Object error) {
  final text = error.toString();
  if (text.contains('NOT_LEAGUE_HOST')) return '리그 개설자만 수정할 수 있습니다';
  if (text.contains('INVALID_VALUE')) return '올바른 값을 입력해주세요';
  if (text.contains('POST_NOT_FOUND')) return '수정할 조과를 찾을 수 없습니다';
  if (text.contains('AUTH_REQUIRED')) return '로그인이 필요합니다';
  return actionErrorText(error, failed: '수정하지 못했어요.');
}

/// 리그가 없다 — 지워졌거나 내 권한으로는 안 보인다.
class LeagueNotFoundException implements Exception {
  const LeagueNotFoundException(this.leagueId);
  final String leagueId;

  @override
  String toString() => 'LeagueNotFoundException($leagueId)';
}

class LeagueRepository {
  final SupabaseClient _supabase;

  LeagueRepository(this._supabase);

  Future<List<String>> _uploadIntroImages(
      String hostId, List<XFile> files) async {
    final ts = DateTime.now().millisecondsSinceEpoch;
    final futures = List.generate(files.length, (i) async {
      final bytes = await files[i].readAsBytes();
      final ext = files[i].path.split('.').last.toLowerCase();
      final path = 'leagues/${hostId}_${ts}_$i.$ext';
      await _supabase.storage.from('league_images').uploadBinary(
        path,
        bytes,
        fileOptions: FileOptions(
          contentType: 'image/$ext',
          upsert: false,
          cacheControl: '31536000',
        ),
      );
      return _supabase.storage.from('league_images').getPublicUrl(path);
    });
    return Future.wait(futures);
  }

  /// 만든 리그의 ID 를 돌려준다 — 개설 직후 참가 비밀번호를 거는 데 쓴다.
  Future<String> createLeague({
    required String hostId,
    required String title,
    String? description,
    String? shortDescription,
    required String location,
    double? lat,
    double? lng,
    DateTime? startTime,
    DateTime? endTime,
    int entryFee = 0,
    int maxParticipants = 100,
    String fishTypes = '배스',
    String rule = '최대어',
    int catchLimit = 1,
    String? prizeInfo,
    bool isPublic = true,
    bool allowGallery = true,
    bool isTeamMode = false,
    String teamAssignMode = 'host',
    int teamCapacity = 0,
    bool isBlind = false,
    List<XFile> introImageFiles = const [],
  }) async {
    final imageUrls = introImageFiles.isNotEmpty
        ? await _uploadIntroImages(hostId, introImageFiles)
        : <String>[];
    final row = await _supabase.from('leagues').insert({
      'host_id': hostId,
      'title': title,
      'description': description,
      if (shortDescription != null) 'short_description': shortDescription,
      'location': location,
      'lat': lat,
      'lng': lng,
      // toIso8601String() 을 그냥 쓰면 시간대 표시가 없어 DB 가 UTC 로
      // 오해한다 — 리그 시각이 9시간 밀렸던 원인이다.
      if (startTime != null) 'start_time': toServerTime(startTime),
      if (endTime != null) 'end_time': toServerTime(endTime),
      'entry_fee': entryFee,
      'max_participants': maxParticipants,
      'status': 'recruiting',
      'fish_types': fishTypes,
      'rule': rule,
      'catch_limit': catchLimit,
      'prize_info': prizeInfo,
      'is_public': isPublic,
      'allow_gallery': allowGallery,
      'is_team_mode': isTeamMode,
      'team_assign_mode': teamAssignMode,
      'team_capacity': teamCapacity,
      'is_blind': isBlind,
      'intro_image_urls': imageUrls,
    }).select('id').single();
    return row['id'] as String;
  }

  /// 그 리그가 없을 때 던진다.
  ///
  /// 삭제됐거나, 비공개로 바뀌어 내 권한으로는 안 보이는 경우다. 예전에는
  /// `.single()` 이 PostgrestException(PGRST116) 을 던졌고 화면이 그 문장을
  /// 그대로 보여 줬다 — 사용자에게 'Cannot coerce the result to a single
  /// JSON object' 라고 말하는 셈이었다.
  Future<League> getLeague(String id) async {
    final data = await _supabase
        .from('leagues')
        .select(
          'id, host_id, title, description, short_description, location, '
          'lat, lng, start_time, end_time, entry_fee, max_participants, '
          'status, fish_types, rule, catch_limit, prize_info, is_public, '
          'allow_gallery, is_team_mode, team_assign_mode, team_capacity, '
          'intro_image_urls, created_at, has_join_password, is_blind, '
          'auto_end_at, '
          'league_participants(count), users!host_id(username, avatar_url)',
        )
        .eq('id', id)
        .eq('league_participants.status', 'approved')
        .maybeSingle();
    if (data == null) throw LeagueNotFoundException(id);
    final lpData = data['league_participants'];
    final pCount = (lpData is List && lpData.isNotEmpty)
        ? ((lpData[0] as Map)['count'] as int? ?? 0)
        : 0;
    final hostUsername = (data['users'] as Map?)?['username'] as String? ?? '';
    final hostAvatarUrl = (data['users'] as Map?)?['avatar_url'] as String?;
    return League.fromJson(data).copyWith(
      participantsCount: pCount,
      hostUsername: hostUsername,
      hostAvatarUrl: hostAvatarUrl,
    );
  }

  Future<List<League>> getLeagues({
    int limit = kLeagueListPageSize,
    DateTime? before,
  }) async {
    var query = _supabase
        .from('leagues')
        .select('id, host_id, title, short_description, location, status, start_time, end_time, entry_fee, max_participants, is_public, has_join_password, is_team_mode, team_assign_mode, team_capacity, is_blind, created_at, league_participants(count), users!host_id(username)')
        .eq('league_participants.status', 'approved')
        .neq('status', 'canceled');

    if (before != null) {
      query = query.lt('created_at', before.toUtc().toIso8601String());
    }

    final response = await query
        .order('created_at', ascending: false)
        .limit(limit);

    return response.map((data) {
      int pCount = 0;
      final lp = data['league_participants'];
      if (lp is List && lp.isNotEmpty) {
        pCount = (lp[0] as Map)['count'] as int? ?? 0;
      }
      final hostUsername = (data['users'] as Map?)?['username'] as String? ?? '';
      final hostAvatarUrl = (data['users'] as Map?)?['avatar_url'] as String?;
      return League.fromJson(data).copyWith(participantsCount: pCount, hostUsername: hostUsername, hostAvatarUrl: hostAvatarUrl);
    }).toList();
  }

  // ── 참가 신청 ────────────────────────────────────────
  /// 공개 리그: 'pending'으로 INSERT → 호스트 승인 대기.
  /// 호스트 본인이 자기 리그에 가입하면 즉시 'approved'.
  /// 비공개 리그는 이 메서드 호출 금지(RPC respond_league_invite 사용).
  Future<void> joinLeague(String leagueId) async {
    final userId = _supabase.auth.currentUser?.id;
    if (userId == null) throw Exception('Not logged in');

    final hostRow = await _supabase
        .from('leagues')
        .select('host_id')
        .eq('id', leagueId)
        .maybeSingle();
    final isHost = hostRow != null && hostRow['host_id'] == userId;

    await _supabase.from('league_participants').insert({
      'league_id': leagueId,
      'user_id': userId,
      'status': isHost ? 'approved' : 'pending',
    });
  }

  // ── 비번방 ──────────────────────────────────────────
  /// 참가 비밀번호를 정하거나(빈 값이면) 없앤다. 호스트만 가능하다.
  ///
  /// 평문은 서버에서 바로 해시로 바뀌고 저장되지 않는다. 해시는 클라이언트
  /// 롤에 권한이 없는 `league_join_secrets` 테이블에 있어 앱으로 내려오지
  /// 않는다. `leagues` 에는 비번방인지 여부(`has_join_password`)만 있다.
  Future<void> setJoinPassword(String leagueId, String? password) async {
    await _supabase.rpc('set_league_join_password', params: {
      'p_league_id': leagueId,
      'p_password': password,
    });
  }

  /// 비밀번호를 넣어 참가한다. 맞으면 승인 대기 없이 바로 들어간다.
  ///
  /// 반환값은 서버가 주는 코드다 — joined / already / wrong / no_password /
  /// full / not_recruiting / not_found. 화면이 이 코드로 문구를 고른다.
  Future<String> joinWithPassword(String leagueId, String password) async {
    final res = await _supabase.rpc('join_league_with_password', params: {
      'p_league_id': leagueId,
      'p_password': password,
    });
    return res is String ? res : 'not_found';
  }

  // ── 내가 참가한 리그 목록 ──────────────────────────────
  Future<List<League>> getMyJoinedLeagues() async {
    final userId = _supabase.auth.currentUser?.id;
    if (userId == null) return [];

    final response = await _supabase
        .from('league_participants')
        .select('leagues(id, host_id, title, short_description, location, status, rule, start_time, end_time, entry_fee, max_participants, is_public, has_join_password, is_team_mode, team_assign_mode, team_capacity, is_blind, created_at)')
        .eq('user_id', userId)
        .eq('status', 'approved');

    return response
        .map((d) => d['leagues'] as Map<String, dynamic>?)
        .whereType<Map<String, dynamic>>()
        .map(League.fromJson)
        .where((l) => l.status == 'recruiting' || l.status == 'in_progress')
        .toList();
  }

  // ── 이미 참가했는지 확인 ──────────────────────────────
  Future<bool> isJoined(String leagueId) async {
    final userId = _supabase.auth.currentUser?.id;
    if (userId == null) return false;
    final res = await _supabase
        .from('league_participants')
        .select('id')
        .eq('league_id', leagueId)
        .eq('user_id', userId)
        .maybeSingle();
    return res != null;
  }

  /// 내 참가 상태 반환: 'pending' | 'approved' | 'rejected' | null(미신청).
  Future<String?> getMyParticipantStatus(String leagueId) async {
    final userId = _supabase.auth.currentUser?.id;
    if (userId == null) return null;
    final res = await _supabase
        .from('league_participants')
        .select('status')
        .eq('league_id', leagueId)
        .eq('user_id', userId)
        .maybeSingle();
    return res?['status'] as String?;
  }

  // ── 순위표 조회 (리그 룰 + catch_limit 기반) ──────────
  Future<List<LeagueRankEntry>> getLeagueRanking(String leagueId) async {
    final res = await _supabase.rpc(
      'get_league_ranking',
      params: {'p_league_id': leagueId},
    ) as List;

    return res.map((row) {
      final m = row as Map<String, dynamic>;
      return LeagueRankEntry(
        userId: m['user_id'] as String,
        username: m['username'] as String? ?? '알 수 없음',
        userKey: m['user_key'] as String? ?? '',
        avatarUrl: m['avatar_url'] as String?,
        bestLength: (m['best_length'] as num?)?.toDouble(),
        totalLength: (m['total_length'] as num?)?.toDouble() ?? 0.0,
        totalCount: (m['total_count'] as num?)?.toInt() ?? 0,
        totalScore: (m['total_score'] as num?)?.toInt() ?? 0,
        bestScore: (m['best_score'] as num?)?.toInt() ?? 0,
        fishType: m['fish_type'] as String? ?? '배스',
        isLunker: m['is_lunker'] as bool? ?? false,
      );
    }).toList();
  }

  // ── 심사 탭용: 리그 전체 조과 최신순 ──────────────────────
  Future<List<Post>> getLeagueCatchesForReview(String leagueId) async {
    final data = await _supabase
        .from('posts')
        .select('id, user_id, league_id, image_url, image_urls, media, aspect_ratio, fish_type, length, weight, score, review_status, original_length, original_weight, measure_edited_at, captured_at, capture_verified, location, lat, lng, created_at, users(username, avatar_url)')
        .eq('league_id', leagueId)
        .eq('is_deleted', false)
        .order('created_at', ascending: false)
        .limit(100);

    return data.map<Post>((d) {
      final user = d['users'] as Map?;
      return Post.fromJson(d).copyWith(
        username: user?['username'] as String? ?? '알 수 없음',
        avatarUrl: user?['avatar_url'] as String? ?? '',
      );
    }).toList();
  }

  // ── 조과 보류 ──────────────────────────────────────────────
  Future<void> holdPost(String postId) async {
    await _supabase
        .from('posts')
        .update({'review_status': 'held'})
        .eq('id', postId);
  }

  // ── 보류 해지 ──────────────────────────────────────────────
  Future<void> unholdPost(String postId) async {
    await _supabase
        .from('posts')
        .update({'review_status': 'approved'})
        .eq('id', postId);
  }

  // ── 조과 수치 수정 (호스트/어드민) ─────────────────────────
  //
  // 점수·런커 재계산, 최초 원본 보존, 작성자 알림을 RPC가 한 트랜잭션에서 처리한다.
  // 규칙이 '무게'인 리그는 weight, 그 외는 length가 대상이다.
  Future<CatchMeasureResult> editCatchMeasure(String postId, double value) async {
    final rows = await _supabase.rpc('host_edit_catch_measure', params: {
      'p_post_id': postId,
      'p_value': value,
    });

    final row = (rows as List).first as Map<String, dynamic>;
    return CatchMeasureResult(
      length: (row['length'] as num?)?.toDouble(),
      weight: (row['weight'] as num?)?.toDouble(),
      score: (row['score'] as num?)?.toInt() ?? 0,
      isLunker: row['is_lunker'] as bool? ?? false,
    );
  }

  // ── 특정 참가자의 조과 목록 ──────────────────────────────────
  Future<List<Post>> getUserLeaguePosts(String leagueId, String userId) async {
    final data = await _supabase
        .from('posts')
        .select(
          'id, user_id, league_id, image_url, image_urls, media, aspect_ratio, '
          'video_url, caption, fish_type, length, weight, lure_type, '
          'catch_count, score, is_lunker, is_personal_record, review_status, '
          'original_length, original_weight, measure_edited_at, '
          'captured_at, capture_verified, '
          'location, lat, lng, created_at, users(username, avatar_url)',
        )
        .eq('league_id', leagueId)
        .eq('user_id', userId)
        .eq('is_deleted', false)
        .order('created_at', ascending: false);

    return data.map<Post>((d) {
      final user = d['users'] as Map?;
      return Post.fromJson(d).copyWith(
        username: user?['username'] as String? ?? '알 수 없음',
        avatarUrl: user?['avatar_url'] as String? ?? '',
      );
    }).toList();
  }

  // ── 대기 중 참가 신청 목록 ─────────────────────────────────
  Future<List<LeaguePendingEntry>> getPendingParticipants(String leagueId) async {
    final data = await _supabase
        .from('league_participants')
        .select('user_id, joined_at, users(username, avatar_url)')
        .eq('league_id', leagueId)
        .eq('status', 'pending')
        .order('joined_at');
    return data.map((d) {
      final user = d['users'] as Map?;
      return LeaguePendingEntry(
        userId: d['user_id'] as String,
        username: user?['username'] as String? ?? '알 수 없음',
        avatarUrl: user?['avatar_url'] as String?,
        joinedAt: DateTime.parse(d['joined_at'] as String),
      );
    }).toList();
  }

  // ── 참가자 목록(승인됨) ─────────────────────────────────────
  /// 승인된 참가자를 들어온 순서대로. 얼굴·이름만 가져온다.
  ///
  /// 정원이 '무제한'(0)일 수 있어 넉넉히 500 명에서 자른다.
  Future<List<LeagueMember>> getApprovedMembers(String leagueId) async {
    final data = await _supabase
        .from('league_participants')
        .select('user_id, users!inner(username, avatar_url)')
        .eq('league_id', leagueId)
        .eq('status', 'approved')
        .order('joined_at')
        .limit(500);
    return data.map((d) {
      final user = d['users'] as Map;
      return LeagueMember(
        userId: d['user_id'] as String,
        username: user['username'] as String? ?? '알 수 없음',
        avatarUrl: user['avatar_url'] as String?,
      );
    }).toList();
  }

  // ── 참가 신청 수락 ──────────────────────────────────────────
  Future<void> approveParticipant(String leagueId, String userId) async {
    await _supabase
        .from('league_participants')
        .update({'status': 'approved'})
        .eq('league_id', leagueId)
        .eq('user_id', userId);
  }

  // ── 참가자 제거 (추방 / 거절) ───────────────────────────────
  Future<void> removeParticipant(String leagueId, String userId) async {
    await _supabase
        .from('league_participants')
        .delete()
        .eq('league_id', leagueId)
        .eq('user_id', userId);
  }

  // ── 참가 취소 ──────────────────────────────────────────────
  /// 실제로 빠졌으면 true. 서버 RLS 는 모집중일 때만 본인 이탈을 허용하므로
  /// 대회가 이미 시작됐으면 0건 삭제 → false (에러가 아님에 주의).
  Future<bool> leaveLeague(String leagueId) async {
    final userId = _supabase.auth.currentUser?.id;
    if (userId == null) throw Exception('Not logged in');
    final rows = await _supabase
        .from('league_participants')
        .delete()
        .eq('league_id', leagueId)
        .eq('user_id', userId)
        .select('id');
    return (rows as List).isNotEmpty;
  }

  /// 캐시를 거치지 않은 리그 상태 (status 한 컬럼).
  Future<String?> getLeagueStatus(String leagueId) async {
    final res = await _supabase
        .from('leagues')
        .select('status')
        .eq('id', leagueId)
        .maybeSingle();
    return res?['status'] as String?;
  }

  // ── 리그 삭제 ──────────────────────────────────────────────
  Future<void> deleteLeague(String leagueId) async {
    // 1. 삭제 전에 storage path 추출용 데이터 모음
    final postsRows = await _supabase
        .from('posts')
        .select('image_url, image_urls, video_url, media')
        .eq('league_id', leagueId);

    final leagueRow = await _supabase
        .from('leagues')
        .select('intro_image_urls')
        .eq('id', leagueId)
        .maybeSingle();

    // 2. DB 삭제는 RPC 로 처리한다.
    //    클라이언트에서 posts 를 직접 지우면 posts DELETE RLS
    //    (auth.uid() = user_id) 때문에 호스트 자기 글만 지워지고 다른 참가자의
    //    조과는 조용히 남는다. delete_league 는 SECURITY DEFINER 로
    //    "기록이 전혀 없는 리그"만 삭제하며, 기록이 있으면 예외를 던진다.
    await _supabase.rpc('delete_league', params: {'p_league_id': leagueId});

    // 3. Storage 파일 best-effort 정리
    //    DB 삭제는 이미 끝났으므로, 스토리지 정리 실패가 삭제 작업 전체를
    //    실패로 만들지 않도록 예외를 삼킨다(목록 무효화가 건너뛰어지는 것 방지).
    try {
      for (final row in postsRows) {
        final imageUrls = (row['image_urls'] as List?)?.cast<String>();
        await removePostStorageFiles(
          _supabase,
          imageUrl: row['image_url'] as String?,
          imageUrls: imageUrls,
          videoUrl: row['video_url'] as String?,
          media: row['media'] as List?,
        );
      }

      if (leagueRow != null) {
        final introUrls =
            (leagueRow['intro_image_urls'] as List?)?.cast<String>();
        await removeLeagueIntroFiles(_supabase, introUrls);
      }
    } catch (_) {
      // 스토리지 잔여 파일은 무시(베스트 에포트). DB 행은 이미 삭제됨.
    }
  }

  // ── 리그 취소 ──────────────────────────────────────────────
  /// 조과·참가자가 있는 리그는 삭제할 수 없다(기록이 사라지고, 과거에는
  /// 남은 조과가 공개 피드로 유출되기도 했다). 대신 '취소됨' 으로 돌려
  /// 기록을 보존한다.
  Future<void> cancelLeague(String leagueId) async {
    await _supabase.rpc('cancel_league', params: {'p_league_id': leagueId});
  }

  /// 리그를 완전히 삭제할 수 있는지 여부.
  /// 살아있는 조과가 없고, 호스트 외 승인 참가자가 없을 때만 true.
  Future<bool> canDeleteLeague(String leagueId, String hostId) async {
    final posts = await _supabase
        .from('posts')
        .select('id')
        .eq('league_id', leagueId)
        .eq('is_deleted', false)
        .limit(1);
    if (posts.isNotEmpty) return false;

    final others = await _supabase
        .from('league_participants')
        .select('user_id')
        .eq('league_id', leagueId)
        .eq('status', 'approved')
        .neq('user_id', hostId)
        .limit(1);
    return others.isEmpty;
  }

  // ── 리그 상태 변경 ──────────────────────────────────────────
  /// 리그 상태를 바꾼다.
  ///
  /// **보너스는 여기서 부르지 않는다.** 서버 트리거
  /// (trg_award_bonus_on_complete)가 같은 트랜잭션에서 지급한다.
  ///
  /// 전에는 여기서 상태를 바꾼 뒤 RPC 를 따로 불렀는데, 두 번에 나뉘어
  /// 있어서 ②가 실패하면(네트워크 끊김, 앱 종료) 보너스가 영영 안 들어왔다.
  /// 실제로 리그 2건이 그 상태로 한 달 넘게 있었다.
  Future<void> updateLeagueStatus(String leagueId, String status) async {
    await _supabase
        .from('leagues')
        .update({'status': status})
        .eq('id', leagueId);
  }

  // ── 리그 정보 수정 ──────────────────────────────────────────
  Future<void> updateLeague({
    required String id,
    String? title,
    String? description,
    String? shortDescription,
    bool clearShortDescription = false,
    String? location,
    double? lat,
    double? lng,
    DateTime? startTime,
    DateTime? endTime,
    String? rule,
    int? catchLimit,
    String? prizeInfo,
    int? maxParticipants,
    int? entryFee,
    bool? isPublic,
    bool? allowGallery,
    bool? isTeamMode,
    String? teamAssignMode,
    int? teamCapacity,
    bool? isBlind,
    List<XFile>? newImageFiles,
    List<String>? existingImageUrls,
    String? hostId,
  }) async {
    final update = <String, dynamic>{};
    if (title != null) update['title'] = title;
    if (description != null) update['description'] = description;
    if (shortDescription != null) update['short_description'] = shortDescription;
    if (clearShortDescription) update['short_description'] = null;
    if (location != null) update['location'] = location;
    if (lat != null) update['lat'] = lat;
    if (lng != null) update['lng'] = lng;
    if (startTime != null) update['start_time'] = toServerTime(startTime);
    if (endTime != null) update['end_time'] = toServerTime(endTime);
    if (rule != null) update['rule'] = rule;
    if (catchLimit != null) update['catch_limit'] = catchLimit;
    if (prizeInfo != null) update['prize_info'] = prizeInfo;
    if (maxParticipants != null) update['max_participants'] = maxParticipants;
    if (entryFee != null) update['entry_fee'] = entryFee;
    if (isPublic != null) update['is_public'] = isPublic;
    if (allowGallery != null) update['allow_gallery'] = allowGallery;
    if (isTeamMode != null) update['is_team_mode'] = isTeamMode;
    if (teamAssignMode != null) update['team_assign_mode'] = teamAssignMode;
    if (teamCapacity != null) update['team_capacity'] = teamCapacity;
    // 시작한 리그는 서버가 블라인드 바꾸기를 거부한다 — 수정 화면은 그때 null 을 넘긴다.
    if (isBlind != null) update['is_blind'] = isBlind;
    if (newImageFiles != null || existingImageUrls != null) {
      final uploaded = (newImageFiles?.isNotEmpty == true && hostId != null)
          ? await _uploadIntroImages(hostId, newImageFiles!)
          : <String>[];
      update['intro_image_urls'] = [...?existingImageUrls, ...uploaded];
    }
    if (update.isEmpty) return;
    await _supabase.from('leagues').update(update).eq('id', id);
  }

  // ── 팀전 (Team Mode) ───────────────────────────────────────
  //
  // 팀 집계용 RPC 는 만들지 않는다. 팀 점수는 이미 받아온 개인 순위
  // (get_league_ranking) 를 team_id 로 묶어 더한 값이므로, 여기서는
  // "누가 어느 팀인지"만 가져온다. 빈 팀도 나와야 하므로 league_teams
  // 를 기준으로 조회하고 참가자를 embed 한다 (쿼리 1회).

  Future<List<LeagueTeam>> getLeagueTeams(String leagueId) async {
    final rows = await _supabase
        .from('league_teams')
        .select('id, league_id, name, color, sort_order, league_participants(user_id)')
        .eq('league_id', leagueId)
        .order('sort_order')
        .order('created_at');
    return (rows as List)
        .map((r) => LeagueTeam.fromRow(r as Map<String, dynamic>))
        .toList(growable: false);
  }

  Future<void> createLeagueTeam({
    required String leagueId,
    required String name,
    String? color,
    int sortOrder = 0,
  }) async {
    await _supabase.from('league_teams').insert({
      'league_id': leagueId,
      'name': name,
      'color': color,
      'sort_order': sortOrder,
    });
  }

  Future<void> updateLeagueTeam({
    required String teamId,
    String? name,
    String? color,
  }) async {
    final update = <String, dynamic>{};
    if (name != null) update['name'] = name;
    if (color != null) update['color'] = color;
    if (update.isEmpty) return;
    await _supabase.from('league_teams').update(update).eq('id', teamId);
  }

  /// 팀을 지우면 FK ON DELETE SET NULL 로 멤버가 미배정으로 돌아간다.
  /// 조과(posts)는 영향을 받지 않는다.
  Future<void> deleteLeagueTeam(String teamId) async {
    await _supabase.from('league_teams').delete().eq('id', teamId);
  }

  /// 호스트 일괄 배정. 다중 추가 / 셔플 되돌리기 / 단건 이동이 모두 이 경로다.
  ///
  /// 정원 검증이 한 곳(RPC)에만 있어야 하므로 league_participants 직접
  /// UPDATE 를 쓰지 않는다.
  Future<void> assignLeagueTeams({
    required String leagueId,
    required List<TeamAssignment> assignments,
  }) async {
    if (assignments.isEmpty) return;
    await _supabase.rpc('assign_league_teams', params: {
      'p_league_id': leagueId,
      'p_assignments': assignments.map((a) => a.toJson()).toList(),
    });
  }

  /// teamId == null 이면 미배정으로 되돌린다. 단건 = 1개 원소 일괄 배정.
  Future<void> assignParticipantTeam({
    required String leagueId,
    required String userId,
    String? teamId,
  }) {
    return assignLeagueTeams(
      leagueId: leagueId,
      assignments: [TeamAssignment(userId: userId, teamId: teamId)],
    );
  }

  /// 참가자 본인의 팀 선택. 자율 선택 리그에서만 통한다.
  /// teamId == null 이면 팀에서 나간다(미배정).
  Future<void> setMyLeagueTeam({
    required String leagueId,
    String? teamId,
  }) async {
    await _supabase.rpc('set_my_league_team', params: {
      'p_league_id': leagueId,
      'p_team_id': teamId,
    });
  }

  /// 참가자가 직접 팀을 만든다. 만든 팀의 id 를 돌려주고, 호출자(본인)는
  /// RPC 안에서 그 팀에 합류된다.
  ///
  /// 팀 개수 상한과 권한 판정이 모두 RPC 안에 있다 — 직접 insert 를 쓰면
  /// 상한을 동시 생성에서 지킬 수 없다 (RLS 정책은 테이블 전체 개수를 셀 수
  /// 없다). 규칙: lib/features/league/data/team_create_options.dart
  Future<String> createMyLeagueTeam({
    required String leagueId,
    required String name,
    String? color,
  }) async {
    final id = await _supabase.rpc('create_my_league_team', params: {
      'p_league_id': leagueId,
      'p_name': name,
      'p_color': color,
    });
    return id as String;
  }

  /// 셔플하고 **직전** 배정 스냅샷을 돌려준다. 호출자가 이 값을 들고 있다가
  /// `되돌리기` 에서 assignLeagueTeams 로 그대로 되돌린다.
  Future<List<TeamAssignment>> shuffleLeagueTeams(String leagueId) async {
    final rows = await _supabase.rpc(
      'shuffle_league_teams',
      params: {'p_league_id': leagueId},
    );
    if (rows is! List) return const [];
    return rows
        .map((r) => TeamAssignment.fromJson(r as Map<String, dynamic>))
        .toList(growable: false);
  }
}

@riverpod
LeagueRepository leagueRepository(LeagueRepositoryRef ref) {
  return LeagueRepository(Supabase.instance.client);
}

@riverpod
class Leagues extends _$Leagues {
  bool _hasMore = true;
  bool _loading = false;

  bool get hasMore => _hasMore;

  @override
  Future<List<League>> build() async {
    _hasMore = true;
    _loading = false;
    final link = ref.keepAlive();
    Timer(const Duration(minutes: 5), link.close);
    final first = await ref.watch(leagueRepositoryProvider)
        .getLeagues(limit: kLeagueListPageSize);
    _hasMore = first.length >= kLeagueListPageSize;
    return first;
  }

  Future<void> loadMore() async {
    if (_loading || !_hasMore) return;
    final current = state.valueOrNull;
    if (current == null || current.isEmpty) return;
    _loading = true;
    try {
      final next = await ref.read(leagueRepositoryProvider).getLeagues(
        limit: kLeagueListPageSize,
        before: current.last.createdAt,
      );
      _hasMore = next.length >= kLeagueListPageSize;
      if (next.isNotEmpty) {
        state = AsyncData([...current, ...next]);
      }
    } finally {
      _loading = false;
    }
  }
}

/// 서버에서 받으면 폰에 적어 두고, 못 받으면(인터넷 없음) 적어 둔 것을 준다.
/// 계정은 watch 하지 않는다 — 토큰이 갱신될 때마다 다시 불러오지 않게.
@riverpod
Future<List<League>> myJoinedLeagues(MyJoinedLeaguesRef ref) async {
  final link = ref.keepAlive();
  Timer(const Duration(minutes: 5), link.close);
  final repo = ref.watch(leagueRepositoryProvider);
  final uid = ref.read(currentUserProvider)?.id;
  const cache = MyLeagueCache();
  try {
    final leagues = await repo.getMyJoinedLeagues();
    if (uid != null) await cache.save(uid, leagues);
    return leagues;
  } catch (_) {
    if (uid != null) {
      final cached = await cache.load(uid);
      if (cached.isNotEmpty) return cached;
    }
    rethrow;
  }
}

@riverpod
Future<bool> isJoined(IsJoinedRef ref, String leagueId) {
  final link = ref.keepAlive();
  Timer(const Duration(minutes: 3), link.close);
  return ref.watch(leagueRepositoryProvider).isJoined(leagueId);
}

@riverpod
Future<String?> myParticipantStatus(MyParticipantStatusRef ref, String leagueId) {
  final link = ref.keepAlive();
  Timer(const Duration(minutes: 3), link.close);
  return ref.watch(leagueRepositoryProvider).getMyParticipantStatus(leagueId);
}

@riverpod
Future<List<LeagueRankEntry>> leagueRanking(LeagueRankingRef ref, String leagueId) {
  final link = ref.keepAlive();
  Timer(const Duration(minutes: 5), link.close);
  return ref.watch(leagueRepositoryProvider).getLeagueRanking(leagueId);
}

// 팀전: 팀 목록 + 각 팀의 멤버 user_id (집계는 team_ranking.dart 에서)
@riverpod
Future<List<LeagueTeam>> leagueTeams(LeagueTeamsRef ref, String leagueId) {
  final link = ref.keepAlive();
  Timer(const Duration(minutes: 5), link.close);
  return ref.watch(leagueRepositoryProvider).getLeagueTeams(leagueId);
}

// 특정 참가자의 조과 목록
@riverpod
Future<List<Post>> leagueUserPosts(
  LeagueUserPostsRef ref,
  String leagueId,
  String userId,
) {
  final link = ref.keepAlive();
  Timer(const Duration(minutes: 3), link.close);
  return ref.watch(leagueRepositoryProvider).getUserLeaguePosts(leagueId, userId);
}

@riverpod
Future<List<LeaguePendingEntry>> leaguePending(
  LeaguePendingRef ref,
  String leagueId,
) {
  final link = ref.keepAlive();
  Timer(const Duration(minutes: 3), link.close);
  return ref.watch(leagueRepositoryProvider).getPendingParticipants(leagueId);
}

/// 승인된 참가자(얼굴·이름). 블라인드 탭 참가자 목록용 — 리스트라 5분.
@riverpod
Future<List<LeagueMember>> leagueMembers(
  LeagueMembersRef ref,
  String leagueId,
) {
  final link = ref.keepAlive();
  Timer(const Duration(minutes: 5), link.close);
  return ref.watch(leagueRepositoryProvider).getApprovedMembers(leagueId);
}

@riverpod
Future<League> leagueDetail(LeagueDetailRef ref, String id) {
  final link = ref.keepAlive();
  Timer(const Duration(minutes: 5), link.close);
  return ref.watch(leagueRepositoryProvider).getLeague(id);
}

// 심사 탭용: 리그 전체 조과
@riverpod
Future<List<Post>> leagueCatchesForReview(
  LeagueCatchesForReviewRef ref,
  String leagueId,
) {
  final link = ref.keepAlive();
  Timer(const Duration(minutes: 3), link.close);
  return ref.watch(leagueRepositoryProvider).getLeagueCatchesForReview(leagueId);
}
