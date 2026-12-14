import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../features/auth/data/auth_repository.dart';
import '../extensions/theme_extensions.dart';

/// 위치정보법 §15 — 위치정보 수집 별도 동의.
/// 시스템 권한 다이얼로그와 별개로, 앱이 정확 좌표를 서버에 저장하기 전에
/// 1회 이상 명시적 동의를 받아야 한다.
class LocationConsentService {
  LocationConsentService._();

  static bool? _cached;

  /// 동의했는지 여부. DB의 users.location_agreed_at 으로 판정.
  /// (직접 SELECT 대신 get_my_account_status RPC 통해 조회 — anon SELECT 금지 컬럼)
  static Future<bool> hasAgreed() async {
    if (_cached != null) return _cached!;
    final supabase = Supabase.instance.client;
    final me = supabase.auth.currentUser;
    if (me == null) return false;
    final s = await AuthRepository(supabase).getMyAccountStatus();
    final agreed = s?.locationAgreedAt != null;
    _cached = agreed;
    if (agreed) await rememberOnDevice(me.id);
    return agreed;
  }

  static String _deviceKey(String userId) => 'location_consent.$userId';

  /// 이 폰에 동의 기록이 있는가. 오프라인에서도 볼 수 있다(계획 결정 14).
  /// 찍는 순간 좌표를 잡을지 이것으로 정한다.
  static Future<bool> hasAgreedOnDevice(String userId) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getBool(_deviceKey(userId)) ?? false;
    } catch (e) {
      debugPrint('[LocationConsent] 폰의 동의 기록을 읽지 못함: $e');
      return false;
    }
  }

  /// 서버에서 동의가 확인되거나 새로 동의하면 폰에도 적는다.
  static Future<void> rememberOnDevice(String userId) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_deviceKey(userId), true);
    } catch (e) {
      debugPrint('[LocationConsent] 폰에 동의 기록을 남기지 못함: $e');
    }
  }

  /// 미동의 시 다이얼로그를 띄우고 동의 받으면 DB에 시점 기록.
  /// 반환값: 최종 동의 여부 (이미 동의했으면 true).
  static Future<bool> ensureAgreed(BuildContext context) async {
    if (await hasAgreed()) return true;
    if (!context.mounted) return false;
    final ok = await _showConsentDialog(context);
    if (!ok) return false;

    final supabase = Supabase.instance.client;
    final me = supabase.auth.currentUser?.id;
    if (me == null) return false;
    await supabase.from('users').update({
      'location_agreed_at': DateTime.now().toUtc().toIso8601String(),
    }).eq('id', me);
    _cached = true;
    await rememberOnDevice(me);
    // 다음번 getMyAccountStatus 호출이 신선한 값을 받도록 캐시 무효화
    AuthRepository.invalidateAccountStatusCache();
    return true;
  }

  /// 로그아웃 등 캐시 초기화 시 호출.
  static void resetCache() {
    _cached = null;
  }

  static Future<bool> _showConsentDialog(BuildContext context) async {
    return await showDialog<bool>(
          context: context,
          barrierDismissible: false,
          builder: (ctx) => AlertDialog(
            title: const Text('위치정보 이용 동의'),
            content: SingleChildScrollView(
              child: Text(
                '''조과 기록 시 정확한 위치를 함께 저장합니다.

• 수집 항목: GPS 좌표(위도/경도), 주소
• 이용 목적: 조과 위치 표시, 게시물에 위치 정보 표시
• 보유 기간: 게시물 삭제 또는 회원 탈퇴 시까지
• 거부 시: 위치 없이 수동으로 장소를 입력할 수 있습니다

위치정보를 수집·이용하는 데 동의하십니까?''',
                style: TextStyle(
                  fontSize: 13,
                  height: 1.5,
                  color: context.isDark ? Colors.white70 : Colors.black87,
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('동의하지 않음'),
              ),
              TextButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('동의'),
              ),
            ],
          ),
        ) ??
        false;
  }
}
