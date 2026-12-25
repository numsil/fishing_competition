String dedupeAddress(String address) {
  final parts = address.split(' ').where((s) => s.isNotEmpty).toList();
  final result = <String>[];
  for (final part in parts) {
    if (result.isEmpty || result.last != part) result.add(part);
  }
  return result.join(' ');
}

/// 조과를 찍은 곳을 한 줄로. 주소 글자가 있으면 그것을, 없으면 좌표 숫자를
/// 돌려준다. 둘 다 없으면 null.
///
/// 주소 글자는 올릴 때 인터넷으로 만든다. 외진 곳이거나 주소 서버가 안 되면
/// 좌표만 남는데, 그때도 찍은 곳이 보이게 한다 (2026-12-25).
String? catchPlaceText(String? location, double? lat, double? lng) {
  final text = location?.trim();
  if (text != null && text.isNotEmpty) return dedupeAddress(text);
  if (lat == null || lng == null) return null;
  return '${lat.toStringAsFixed(5)}, ${lng.toStringAsFixed(5)}';
}
