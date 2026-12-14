import 'package:geocoding/geocoding.dart';

/// 좌표에서 받은 주소를 화면 글자로: 시·도 → 시·군·구 → 동 → 길.
/// 연속으로 같은 값(예: 서울특별시 서울특별시)은 한 번만 쓴다.
String? placemarkText(Placemark p) {
  final parts = <String>[];
  for (final part in [
    p.administrativeArea,
    p.locality,
    p.subLocality,
    p.thoroughfare,
  ]) {
    if (part == null || part.isEmpty) continue;
    if (parts.isEmpty || parts.last != part) parts.add(part);
  }
  return parts.isEmpty ? null : parts.join(' ');
}

/// 좌표 → 주소 글자. 인터넷이 없거나 실패하면 null.
Future<String?> reverseGeocodeText(double lat, double lng) async {
  try {
    final list = await placemarkFromCoordinates(lat, lng);
    return list.isEmpty ? null : placemarkText(list.first);
  } catch (_) {
    return null;
  }
}
