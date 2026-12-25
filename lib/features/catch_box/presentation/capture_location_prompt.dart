import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/services/location_consent_service.dart';

/// 찍은 직후 위치 허락을 물을 때 쓰는 바깥 일. 시험에서 바꿔 끼운다.
class CaptureLocationPrompts {
  const CaptureLocationPrompts();

  static String _askedKey(String userId) => 'location_capture_asked.$userId';

  /// 이 폰에서 이 계정에 찍은 직후 묻기를 이미 했는가.
  Future<bool> alreadyAsked(String userId) async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_askedKey(userId)) ?? false;
  }

  Future<void> markAsked(String userId) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_askedKey(userId), true);
  }

  Future<bool> agreedOnDevice(String userId) =>
      LocationConsentService.hasAgreedOnDevice(userId);

  /// 앱의 위치 동의(위치정보법). 서버에 이미 있으면 창 없이 true.
  Future<bool> askConsent(BuildContext context) =>
      LocationConsentService.ensureAgreed(context);

  Future<LocationPermission> checkPermission() => Geolocator.checkPermission();

  Future<LocationPermission> requestPermission() =>
      Geolocator.requestPermission();
}

/// 찍은 직후, 이 폰에서 이 계정에 처음 한 번만 위치를 남길 허락을 묻는다
/// (2026-12-25 결정 — 12/20 '찍을 때는 묻지 않기'의 하나뿐인 예외).
///
/// 찍는 흐름은 원래 아무것도 묻지 않아서, 폰의 위치 허락은 개인 기록 입력
/// 화면만 요청했다. 리그 조과만 찍는 사람은 요청을 한 번도 못 봐서 찍은
/// 곳이 늘 빠졌다. 사진이 보관함에 들어간 다음에 묻기 때문에 찍는 것은
/// 늦어지지 않는다.
///
/// 앱 동의가 없으면 그것부터 묻고(법이 정한 순서), 그다음 폰 허락을
/// 요청한다. 한 번 답하면 다시 묻지 않는다. 앱 동의를 저장하지 못했으면
/// (인터넷 없음) 다음에 다시 묻는다. 무슨 일이 있어도 찍는 흐름을 막지
/// 않는다.
Future<void> askCaptureLocationOnce(
  BuildContext context,
  String userId, {
  CaptureLocationPrompts prompts = const CaptureLocationPrompts(),
}) async {
  try {
    if (await prompts.alreadyAsked(userId)) return;
    final agreed = await prompts.agreedOnDevice(userId);
    final perm = await prompts.checkPermission();
    final granted = perm == LocationPermission.always ||
        perm == LocationPermission.whileInUse;
    if (agreed && granted) return;

    if (!agreed) {
      if (!context.mounted) return;
      if (!await prompts.askConsent(context)) {
        await prompts.markAsked(userId);
        return;
      }
    }
    // 아이폰은 아직 묻지 않았을 때만 denied 다. 한 번 거절하면
    // deniedForever 라서 앱이 다시 물을 수 없다(설정에서만 바꾼다).
    if (perm == LocationPermission.denied) {
      await prompts.requestPermission();
    }
    await prompts.markAsked(userId);
  } catch (e) {
    debugPrint('[CaptureLocation] 위치 허락을 묻지 못함: $e');
  }
}
