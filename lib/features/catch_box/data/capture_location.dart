import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';

import '../../../core/services/location_consent_service.dart';

/// 찍을 때 좌표를 잡을 수 있는가: 폰에 위치 동의 기록이 있고 위치 사용이
/// 허락돼 있는가. 보기만 하고 묻지 않는다.
///
/// 동의는 서버에 있어서 오프라인에서는 확인할 수 없으므로 폰의 기록을 본다.
Future<bool> captureLocationAllowed(String userId) async {
  try {
    if (!await LocationConsentService.hasAgreedOnDevice(userId)) return false;
    final perm = await Geolocator.checkPermission();
    return perm == LocationPermission.always ||
        perm == LocationPermission.whileInUse;
  } catch (e) {
    debugPrint('[CaptureLocation] 위치 허락을 확인하지 못함: $e');
    return false;
  }
}

/// 찍은 곳의 좌표. 이 함수는 **묻지 않는다**(계획 결정 14) — 허락은 찍은
/// 직후 한 번만 따로 묻는다(askCaptureLocationOnce, 2026-12-25).
///
/// [captureLocationAllowed] 일 때만 잡는다. 지금 위치를 [timeLimit] 안에 못
/// 잡으면 마지막으로 알려진 위치를 쓰고, 그것도 없으면 null.
Future<({double lat, double lng})?> captureLocationIfAllowed({
  required String userId,
  Duration timeLimit = const Duration(seconds: 8),
}) async {
  try {
    if (!await captureLocationAllowed(userId)) return null;
    try {
      final pos = await Geolocator.getCurrentPosition(
        locationSettings: LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: timeLimit,
        ),
      );
      return (lat: pos.latitude, lng: pos.longitude);
    } catch (_) {
      final last = await Geolocator.getLastKnownPosition();
      return last == null ? null : (lat: last.latitude, lng: last.longitude);
    }
  } catch (e) {
    debugPrint('[CaptureLocation] 위치를 잡지 못함: $e');
    return null;
  }
}
