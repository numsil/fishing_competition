import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';

import '../../../core/services/location_consent_service.dart';

/// 찍은 곳의 좌표. **묻지 않는다**(계획 결정 14).
///
/// 폰에 위치 동의 기록이 있고 위치 권한이 이미 허용일 때만 잡는다. 동의는
/// 서버에 있어서 오프라인에서는 확인할 수 없으므로 폰의 기록을 본다. 지금
/// 위치를 [timeLimit] 안에 못 잡으면 마지막으로 알려진 위치를 쓰고, 그것도
/// 없으면 null.
Future<({double lat, double lng})?> captureLocationIfAllowed({
  required String userId,
  Duration timeLimit = const Duration(seconds: 8),
}) async {
  try {
    if (!await LocationConsentService.hasAgreedOnDevice(userId)) return null;
    final perm = await Geolocator.checkPermission();
    if (perm != LocationPermission.always &&
        perm != LocationPermission.whileInUse) {
      return null;
    }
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
