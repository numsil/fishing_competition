import 'dart:convert';
import 'dart:io' show Platform;
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:sign_in_with_apple/sign_in_with_apple.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/constants/social_auth_config.dart';
import '../../../core/services/location_consent_service.dart';

part 'auth_repository.g.dart';

/// 본인 계정 상태 통합 DTO. users 테이블의 비공개 컬럼(email, status, role 등)은
/// REST 로 직접 조회할 수 없으므로 `get_my_account_status` RPC 응답을 래핑한다.
class MyAccountStatus {
  final String status;
  final bool isDeleted;
  final String? role;
  final bool isVerifier;
  final DateTime? locationAgreedAt;
  final String? email;

  /// 가입 정보(닉네임·생년월일·성별·약관)를 다 받았는지.
  /// 구글·애플로 처음 들어온 사람만 false — 추가 정보 화면으로 보낸다.
  final bool profileCompleted;

  MyAccountStatus({
    required this.status,
    required this.isDeleted,
    required this.role,
    required this.isVerifier,
    required this.locationAgreedAt,
    required this.email,
    this.profileCompleted = true,
  });

  bool get isBanned => status == 'banned';
  bool get isAdmin => role == 'admin';
}

/// 로그인을 막아야 하면 사용자에게 보일 문장, 괜찮으면 null.
///
/// **판단은 여기 한 곳에만 둔다.** 전에는 auth_repository·splash_screen·
/// main.dart 세 곳이 각자 판단했고, 세 곳 모두 [s] 가 null 인 경우를
/// "막을 이유 없음" 으로 통과시켰다. main.dart 는 문구까지 따로 적어 뒀다.
///
/// [s] 가 null 이면 `users` 행이 없다는 뜻이다 — 저장소는 통신 실패 때
/// 예외를 던지므로 null 에 네트워크 오류가 섞이지 않는다. 행이 없는 계정은
/// 로그인만 되고 프로필·피드·리그가 전부 비어서 **못 쓰는 상태로 갇힌다.**
/// 그래서 들여보내지 않고 이유를 말해 준다.
/// 운영자 전용 화면(문의함)을 보일지.
///
/// [resolved] 는 `isAdminUserProvider` 의 값. **아직 없을 수 있다** — 그
/// provider 는 비동기이고, keepAlive 가 10분 뒤 닫히면 다시 로딩부터
/// 시작한다. 그 null 을 "운영자 아님" 으로 읽으면 메뉴가 숨었다 나타난다.
///
/// 그래서 답이 없는 동안에는 [cached] 를 쓴다 — 앱 시작 시
/// `loginBlockReason()` 이 채워 두는 정적 캐시다.
///
/// 둘 다 없으면 **숨긴다.** 늦게 나타나는 편이 일반 사용자에게 잠깐
/// 보이는 것보다 낫다. 이 판단은 보안 경계가 아니다 — 서버 RPC 가
/// 호출자가 운영자인지 따로 본다.
bool isOperatorView(bool? resolved, MyAccountStatus? cached) {
  return resolved ?? (cached?.isAdmin ?? false);
}

String? blockReasonFor(MyAccountStatus? s) {
  if (s == null) {
    return '계정 정보를 찾을 수 없습니다. 고객센터로 문의해주세요. (support@nakstar.app)';
  }
  if (s.isBanned) {
    return '이용이 정지된 계정입니다. 문의: support@nakstar.app';
  }
  if (s.isDeleted) {
    return '탈퇴한 계정입니다.';
  }
  return null;
}

/// 탈퇴 직전 애플 확인 창의 결과.
/// [canceled] 면 사용자가 창을 닫은 것 — 탈퇴를 멈춘다.
/// [code] 는 애플 연결을 끊을 일회용 코드. 애플 쪽이 실패하면 null 이고,
/// 그래도 탈퇴는 계속한다.
typedef AppleWithdrawalCode = ({bool canceled, String? code});

/// 애플 확인 창을 띄워 일회용 코드를 받는다 (2026-12-18).
///
/// 애플 심사 기준 5.1.1(v): 애플 로그인을 쓰는 앱은 탈퇴 때 애플 연결을
/// 끊어야 하고, 끊으려면 이 코드가 있어야 한다. 사용자가 닫으면 멈추고,
/// 그 밖의 실패는 코드 없이 탈퇴를 계속한다 — 애플도 끊지 못했다고
/// 탈퇴 요청을 거절하지 말라고 적어 두었다.
Future<AppleWithdrawalCode> requestAppleCodeForWithdrawal(
  Future<AuthorizationCredentialAppleID> Function() getCredential,
) async {
  try {
    final credential = await getCredential();
    return (canceled: false, code: credential.authorizationCode);
  } on SignInWithAppleAuthorizationException catch (e) {
    if (e.code == AuthorizationErrorCode.canceled) {
      return (canceled: true, code: null);
    }
    return (canceled: false, code: null);
  } catch (_) {
    return (canceled: false, code: null);
  }
}

/// 탈퇴 순서: 서버에서 숨김 → (애플 가입자면) 애플 연결 끊기 → 로그아웃.
///
/// 숨김이 먼저다 — 탈퇴가 실패했는데 애플 연결만 끊기면 안 된다.
/// 애플 연결 끊기는 할 수 있는 만큼만 한다. 실패해도 탈퇴는 이미 됐으니
/// 로그아웃까지 마친다.
Future<void> runWithdrawal({
  required Future<void> Function() softDelete,
  required Future<void> Function()? revokeApple,
  required Future<void> Function() signOut,
}) async {
  await softDelete();
  if (revokeApple != null) {
    try {
      await revokeApple();
    } catch (_) {/* 탈퇴는 이미 됐다 — 서버 쪽 실패는 서버 기능 기록에 남는다 */}
  }
  await signOut();
}

/// 애플 로그인이 붙어 있는 계정인지 — 처음 무엇으로 가입했는지와 상관없이 (2026-12-19).
///
/// 구글·이메일로 만든 계정도 같은 이메일의 애플로 로그인하면 수파베이스가
/// 애플을 자동으로 붙인다. 그때 처음 가입 수단(`provider`)은 그대로고,
/// 붙은 목록(`providers`)에만 apple 이 생긴다. 탈퇴 때 애플 연결을 끊을지는
/// 이것으로 정한다 — 처음 가입 수단만 보면 이런 계정을 놓친다.
bool hasAppleProvider(Map<String, dynamic> appMetadata) {
  if (appMetadata['provider'] == 'apple') return true;
  final providers = appMetadata['providers'];
  return providers is List && providers.contains('apple');
}

/// 차단한 사용자 (관리 화면용).
class BlockedUser {
  final String id;
  final String username;
  final String userKey;
  final String? avatarUrl;
  final DateTime blockedAt;

  const BlockedUser({
    required this.id,
    required this.username,
    required this.userKey,
    this.avatarUrl,
    required this.blockedAt,
  });
}

class AuthRepository {
  final SupabaseClient _supabase;

  AuthRepository(this._supabase);

  /// signOut 직후 ProviderScope가 재생성되면서 호출자의 SnackBar가 사라지므로,
  /// 다음에 로그인 화면이 떴을 때 보여줄 안내문을 여기에 보관한다.
  /// 표시 후 login_screen 쪽에서 null로 초기화.
  static String? pendingLoginMessage;

  // 본인 계정 상태 in-memory 캐시 (TTL 5분). main/auth/verification/location_consent
  // 4곳에서 공유. 로그아웃 시 invalidate, 차단 검사 시 forceRefresh.
  static MyAccountStatus? _cachedStatus;
  static DateTime? _cachedStatusAt;
  static const _statusCacheTtl = Duration(minutes: 5);

  Stream<AuthState> get authStateChanges => _supabase.auth.onAuthStateChange;
  User? get currentUser => _supabase.auth.currentUser;

  Future<AuthResponse> signInWithEmail(String email, String password) async {
    final response = await _supabase.auth.signInWithPassword(email: email, password: password);
    if (response.user != null) await _rejectIfBlocked();
    return response;
  }

  /// 로그인 직후 정지·탈퇴 계정이면 내보낸다. 이메일·구글·애플 공통.
  Future<void> _rejectIfBlocked() async {
    final blockReason = await loginBlockReason();
    if (blockReason != null) {
      pendingLoginMessage = blockReason;
      await signOut();
      throw Exception('blocked');
    }
  }

  // ─── 구글·애플 로그인 ──────────────────────────────────
  // 기기 자체 로그인 창에서 받은 ID 토큰을 Supabase 에 넘긴다(signInWithIdToken).
  // 처음 들어온 사람은 handle_new_user 트리거가 users 행을 profile_completed=false
  // 로 만든다 → 호출부가 [needsProfileCompletion] 을 보고 추가 정보 화면에 보낸다.

  static bool _googleInitialized = false;

  /// 애플로 가입한 계정인지. 애플 가입자는 실명이 선택이다(앱스토어 심사 —
  /// 애플 로그인 뒤 이름을 다시 요구하면 거절 사유).
  bool get isAppleAccount =>
      _supabase.auth.currentUser?.appMetadata['provider'] == 'apple';

  /// 애플 로그인이 붙어 있는지 — 구글·이메일로 만든 뒤 애플을 붙인 계정도 포함.
  /// 탈퇴 때 애플 연결을 끊을지 이것으로 정한다. [hasAppleProvider] 참고.
  bool get hasAppleLogin =>
      hasAppleProvider(_supabase.auth.currentUser?.appMetadata ?? const {});

  /// 이메일이 아닌 방법(구글·애플)으로 가입한 계정인지. 비밀번호 변경 메뉴를 가린다.
  bool get isSocialAccount {
    final provider = _supabase.auth.currentUser?.appMetadata['provider'];
    return provider != null && provider != 'email';
  }

  /// 구글 로그인. 사용자가 창을 닫으면 false.
  Future<bool> signInWithGoogle() async {
    if (!SocialAuthConfig.isGoogleConfigured) {
      throw Exception('google_not_configured');
    }
    final google = GoogleSignIn.instance;
    if (!_googleInitialized) {
      await google.initialize(
        clientId: Platform.isIOS && SocialAuthConfig.googleIosClientId.isNotEmpty
            ? SocialAuthConfig.googleIosClientId
            : null,
        serverClientId: SocialAuthConfig.googleWebClientId,
      );
      _googleInitialized = true;
    }

    final GoogleSignInAccount account;
    try {
      account = await google.authenticate();
    } on GoogleSignInException catch (e) {
      if (e.code == GoogleSignInExceptionCode.canceled) return false;
      rethrow;
    }

    final idToken = account.authentication.idToken;
    if (idToken == null) throw Exception('google_no_id_token');

    await _supabase.auth.signInWithIdToken(
      provider: OAuthProvider.google,
      idToken: idToken,
    );
    await _rejectIfBlocked();
    return true;
  }

  /// 애플 로그인 (iOS 전용). 사용자가 창을 닫으면 false.
  Future<bool> signInWithApple() async {
    // 애플에는 해시한 nonce 를, Supabase 에는 원본을 넘겨 토큰 재사용을 막는다.
    final rawNonce = _randomNonce();
    final hashedNonce = sha256.convert(utf8.encode(rawNonce)).toString();

    final AuthorizationCredentialAppleID credential;
    try {
      credential = await SignInWithApple.getAppleIDCredential(
        scopes: [AppleIDAuthorizationScopes.email, AppleIDAuthorizationScopes.fullName],
        nonce: hashedNonce,
      );
    } on SignInWithAppleAuthorizationException catch (e) {
      if (e.code == AuthorizationErrorCode.canceled) return false;
      rethrow;
    }

    final idToken = credential.identityToken;
    if (idToken == null) throw Exception('apple_no_id_token');

    await _supabase.auth.signInWithIdToken(
      provider: OAuthProvider.apple,
      idToken: idToken,
      nonce: rawNonce,
    );
    await _rejectIfBlocked();

    // 애플은 이름을 **첫 로그인 때 한 번만** 준다. 추가 정보 화면의 실명 칸을
    // 미리 채우려면 지금 저장해 둬야 한다(앱을 껐다 켜도 남도록 메타데이터에).
    final appleName = _appleFullName(credential.givenName, credential.familyName);
    if (appleName != null) {
      try {
        await _supabase.auth.updateUser(UserAttributes(data: {'full_name': appleName}));
      } catch (_) {/* 미리 채우기용일 뿐 — 실패해도 로그인은 계속 */}
    }
    return true;
  }

  /// 한글 이름은 성+이름을 붙여 쓰고(박상준), 그 밖에는 이름 성 순서(John Smith).
  static String? _appleFullName(String? given, String? family) {
    final g = given?.trim() ?? '';
    final f = family?.trim() ?? '';
    if (g.isEmpty && f.isEmpty) return null;
    final hangul = RegExp(r'[가-힣]');
    if (hangul.hasMatch(g) || hangul.hasMatch(f)) return '$f$g';
    return [g, f].where((e) => e.isNotEmpty).join(' ');
  }

  String _randomNonce([int length = 32]) {
    const chars = '0123456789ABCDEFGHIJKLMNOPQRSTUVXYZabcdefghijklmnopqrstuvwxyz-._';
    final random = Random.secure();
    return List.generate(length, (_) => chars[random.nextInt(chars.length)]).join();
  }

  /// 추가 정보 화면으로 보내야 하는지. 로그인 직후 [_rejectIfBlocked] 가
  /// 방금 받아 둔 계정 상태를 본다(추가 통신 없음).
  static bool get needsProfileCompletion =>
      _cachedStatus != null && !_cachedStatus!.profileCompleted;

  /// 구글·애플 가입자의 추가 정보 저장. 서버가 14세 미만·필수 동의 누락을 다시 검사한다.
  Future<void> completeSocialProfile({
    required String username,
    required String? realName,
    required DateTime birthDate,
    required String gender,
    required bool marketingAgreed,
    required String termsVersion,
    required String privacyVersion,
    required String marketingVersion,
  }) async {
    await _supabase.rpc('complete_social_profile', params: {
      'p_username': username,
      'p_birth_date': _dateStr(birthDate),
      'p_gender': gender,
      'p_marketing_agreed': marketingAgreed,
      'p_terms_version': termsVersion,
      'p_privacy_version': privacyVersion,
      'p_marketing_version': marketingVersion,
      'p_real_name': realName,
    });
    invalidateAccountStatusCache();
  }

  static String _dateStr(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  /// 본인 계정 상태 조회. 5분 캐시. status/role/is_verifier/location_agreed_at/email
  /// 같이 한 번에 받음. 비로그인 / 행 없음 시 null.
  Future<MyAccountStatus?> getMyAccountStatus({bool forceRefresh = false}) async {
    if (!forceRefresh &&
        _cachedStatus != null &&
        _cachedStatusAt != null &&
        DateTime.now().difference(_cachedStatusAt!) < _statusCacheTtl) {
      return _cachedStatus;
    }
    final uid = _supabase.auth.currentUser?.id;
    if (uid == null) return null;
    final res = await _supabase.rpc('get_my_account_status');
    if (res is! List || res.isEmpty) return null;
    final r = res.first as Map<String, dynamic>;
    final fetched = MyAccountStatus(
      status: (r['status'] as String?) ?? 'active',
      isDeleted: (r['is_deleted'] as bool?) ?? false,
      role: r['role'] as String?,
      isVerifier: (r['is_verifier'] as bool?) ?? false,
      locationAgreedAt: r['location_agreed_at'] == null
          ? null
          : DateTime.parse(r['location_agreed_at'] as String).toUtc(),
      email: r['email'] as String?,
      profileCompleted: (r['profile_completed'] as bool?) ?? true,
    );
    await rememberFetchedStatus(uid, fetched);
    return fetched;
  }

  /// 서버에서 막 받은 본인 계정 상태를 받아 둔다. 캐시에 넣고, 위치 동의가
  /// 있으면 폰에도 적는다.
  ///
  /// 찍는 순간 좌표를 잡을지는 폰 기록으로 정한다(인터넷 없는 낚시터).
  /// 그 기록을 개인 기록 화면만 적고 있어서, 서버에는 동의가 있는데 리그
  /// 조과만 찍는 사람은 좌표가 늘 빠졌다(2026-12-25). 앱을 켤 때·로그인할
  /// 때·다시 열 때 모두 여기를 지난다.
  static Future<void> rememberFetchedStatus(
      String userId, MyAccountStatus fetched) async {
    _cachedStatus = fetched;
    _cachedStatusAt = DateTime.now();
    if (fetched.locationAgreedAt != null) {
      await LocationConsentService.rememberOnDevice(userId);
    }
  }

  /// 마지막으로 받아 둔 계정 상태. 화면이 **기다리지 않고** 쓸 값이다
  /// (TTL 을 보지 않는다 — 비동기 답이 오면 그쪽이 이긴다).
  static MyAccountStatus? get cachedAccountStatus => _cachedStatus;

  /// 캐시 무효화 (로그아웃 / 위치 동의 갱신 등에서 호출).
  static void invalidateAccountStatusCache() {
    _cachedStatus = null;
    _cachedStatusAt = null;
  }

  // ─── 사용자 차단 (Play Store UGC 정책) ──────────────────
  // 차단한 user_id 목록 in-memory 캐시 5분. 피드 필터에서 사용.
  static List<String>? _cachedBlockedIds;
  static DateTime? _cachedBlockedIdsAt;
  static const _blockCacheTtl = Duration(minutes: 5);

  /// 본인이 차단한 user_id 목록. 캐시 5분.
  /// 비로그인 시 빈 리스트.
  Future<List<String>> getBlockedUserIds({bool forceRefresh = false}) async {
    if (!forceRefresh &&
        _cachedBlockedIds != null &&
        _cachedBlockedIdsAt != null &&
        DateTime.now().difference(_cachedBlockedIdsAt!) < _blockCacheTtl) {
      return _cachedBlockedIds!;
    }
    if (_supabase.auth.currentUser == null) return const [];
    final res = await _supabase
        .from('blocks')
        .select('blocked_id')
        .eq('blocker_id', _supabase.auth.currentUser!.id);
    final ids = (res as List<dynamic>)
        .map((r) => (r as Map<String, dynamic>)['blocked_id'] as String)
        .toList();
    _cachedBlockedIds = ids;
    _cachedBlockedIdsAt = DateTime.now();
    return ids;
  }

  /// 차단. RPC 사용 (자기 자신 차단·중복 차단 자동 차단).
  Future<void> blockUser(String blockedUserId) async {
    await _supabase.rpc('block_user', params: {'p_blocked_id': blockedUserId});
    invalidateBlockedIdsCache();
  }

  /// 차단 해제.
  Future<void> unblockUser(String blockedUserId) async {
    await _supabase.rpc('unblock_user', params: {'p_blocked_id': blockedUserId});
    invalidateBlockedIdsCache();
  }

  /// 차단 관리 화면용 (username/avatar 포함).
  Future<List<BlockedUser>> getMyBlockedUsers() async {
    final res = await _supabase.rpc('get_my_blocked_users');
    if (res is! List) return const [];
    return res.map((row) {
      final r = row as Map<String, dynamic>;
      return BlockedUser(
        id: r['blocked_id'] as String,
        username: (r['username'] as String?) ?? '',
        userKey: (r['user_key'] as String?) ?? '',
        avatarUrl: r['avatar_url'] as String?,
        blockedAt: DateTime.parse(r['blocked_at'] as String).toLocal(),
      );
    }).toList();
  }

  static void invalidateBlockedIdsCache() {
    _cachedBlockedIds = null;
    _cachedBlockedIdsAt = null;
  }

  /// 들여보내선 안 되는 계정이면 사용자에게 보일 메시지, 괜찮으면 null.
  ///
  /// 판단은 [blockReasonFor] 한 곳에 있다 — 정지·탈퇴뿐 아니라 `users` 행이
  /// 없는 경우도 막는다. 비로그인 상태는 막을 대상이 아니므로 먼저 빠진다.
  Future<String?> loginBlockReason() async {
    if (_supabase.auth.currentUser == null) return null;
    return blockReasonFor(await getMyAccountStatus(forceRefresh: true));
  }

  /// (deprecated alias for legacy callers)
  Future<bool> isCurrentUserBanned() async {
    return (await loginBlockReason()) != null;
  }

  /// 탈퇴 직전 애플 확인 (애플 가입자만). iOS 가 아니면 애플 창을 띄울 수
  /// 없으니 코드 없이 탈퇴를 계속한다 — 애플 로그인 버튼은 iOS 에만 있다.
  Future<AppleWithdrawalCode> appleCodeForWithdrawal() {
    if (!Platform.isIOS) {
      return Future.value((canceled: false, code: null));
    }
    // 이름·이메일은 필요 없다 — 연결을 끊을 일회용 코드만 받는다.
    return requestAppleCodeForWithdrawal(
      () => SignInWithApple.getAppleIDCredential(scopes: const []),
    );
  }

  /// 회원 탈퇴 (soft-delete). RPC가 users + posts 를 한 트랜잭션으로 처리.
  /// auth.users 의 hard-delete 는 service_role 필요하므로 여기서는 미수행
  /// (30일 뒤 서버 정기 작업 cleanup_users 가 지운다).
  ///
  /// [appleAuthorizationCode] 가 있으면 서버 기능 `revoke-apple-token` 으로
  /// 애플 연결도 끊는다 (2026-12-18, 애플 심사 기준 5.1.1(v)). 오래 걸리면
  /// 기다리지 않는다 — 로그아웃이 늦어지면 안 된다.
  Future<void> withdraw({String? appleAuthorizationCode}) async {
    final user = _supabase.auth.currentUser;
    if (user == null) throw Exception('Not logged in');
    final code = appleAuthorizationCode;
    await runWithdrawal(
      softDelete: () async {
        await _supabase.rpc('withdraw_user');
      },
      revokeApple: code == null
          ? null
          : () async {
              await _supabase.functions
                  .invoke('revoke-apple-token', body: {'code': code})
                  .timeout(const Duration(seconds: 10));
            },
      signOut: () async {
        invalidateAccountStatusCache();
        invalidateBlockedIdsCache();
        await _supabase.auth.signOut();
      },
    );
  }

  /// 가입. raw_user_meta_data 에 모든 정보 담아 보내면 DB 트리거 handle_new_user 가
  /// public.users 행을 자동 생성한다 (Email Confirm ON 환경에서도 작동).
  Future<AuthResponse> signUpWithEmail(
    String email,
    String password,
    String username, {
    required String realName,
    required DateTime birthDate,
    required String gender, // 'M' or 'F'
    required bool marketingAgreed,
    required String termsVersion,
    required String privacyVersion,
    required String marketingVersion,
  }) async {
    final birthStr = _dateStr(birthDate);
    return await _supabase.auth.signUp(
      email: email,
      password: password,
      data: {
        'username': username,
        'real_name': realName,
        'birth_date': birthStr,
        'gender': gender,
        'marketing_agreed': marketingAgreed,
        'terms_version': termsVersion,
        'privacy_version': privacyVersion,
        'marketing_version': marketingVersion,
      },
    );
  }

  Future<void> signOut() async {
    invalidateAccountStatusCache();
    invalidateBlockedIdsCache();
    // 구글 계정 선택 상태도 지워야 다음에 다른 계정을 고를 수 있다
    if (_googleInitialized) {
      try {
        await GoogleSignIn.instance.signOut();
      } catch (_) {/* 구글 쪽 정리 실패는 로그아웃을 막지 않는다 */}
    }
    await _supabase.auth.signOut();
  }

  // ─────────────────────────────────────────
  // 비밀번호 변경 (이메일 OTP 방식)
  // ─────────────────────────────────────────

  /// 1단계: 이메일로 6자리 OTP 발송.
  /// Supabase 기본은 magic link + token 둘 다 보내지만 우리는 token만 사용.
  /// 이메일 존재 여부는 응답에 노출되지 않음 (privacy).
  Future<void> requestPasswordOtp(String email) async {
    await _supabase.auth.resetPasswordForEmail(email);
  }

  /// 2-A 단계: OTP 검증만.
  /// 성공하면 recovery 세션이 만들어져서 이후 updateUser 호출 가능.
  /// 이 단계에서 banned/탈퇴 검사도 같이 수행.
  Future<void> verifyPasswordOtp({
    required String email,
    required String token,
  }) async {
    final res = await _supabase.auth.verifyOTP(
      type: OtpType.recovery,
      email: email,
      token: token,
    );
    if (res.user == null) {
      throw Exception('OTP 검증에 실패했습니다');
    }
    // 정지·탈퇴 계정이면 비번 변경 자체를 막고 강제 로그아웃
    final blockReason = await loginBlockReason();
    if (blockReason != null) {
      pendingLoginMessage = blockReason;
      await _supabase.auth.signOut();
      throw Exception('blocked');
    }
  }

  /// 2-B 단계: 현재 세션(recovery)으로 비번만 업데이트.
  /// 같은 비번이면 Supabase 가 422 same_password 에러를 던짐 → 호출부에서 분기.
  Future<void> changePasswordWithSession(String newPassword) async {
    await _supabase.auth.updateUser(
      UserAttributes(password: newPassword),
    );
  }
}

@riverpod
AuthRepository authRepository(AuthRepositoryRef ref) {
  return AuthRepository(Supabase.instance.client);
}

@riverpod
Stream<AuthState> authState(AuthStateRef ref) {
  return ref.watch(authRepositoryProvider).authStateChanges;
}

@riverpod
User? currentUser(CurrentUserRef ref) {
  return ref.watch(authRepositoryProvider).currentUser;
}
