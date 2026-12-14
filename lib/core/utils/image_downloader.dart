import 'dart:io';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:gal/gal.dart';

import '../watermark/catch_watermark.dart';
import '../watermark/watermark_spec.dart';

/// 조과 사진을 워터마크를 붙여 갤러리에 저장한다 (스펙 §6-1).
///
/// 사진이 앱 밖으로 나가는 "사진 저장" 버튼은 모두 여기를 지난다.
Future<void> downloadImageToGallery(
  String imageUrl, {
  required WatermarkSpec watermark,
}) async {
  final hasAccess = await Gal.hasAccess(toAlbum: false);
  if (!hasAccess) {
    final granted = await Gal.requestAccess(toAlbum: false);
    if (!granted) throw Exception('갤러리 접근 권한이 필요합니다');
  }

  final res = await Dio().get<List<int>>(
    imageUrl,
    options: Options(responseType: ResponseType.bytes),
  );
  final data = res.data;
  if (data == null || data.isEmpty) throw Exception('사진을 받지 못했어요');
  final marked = await renderCatchWatermark(Uint8List.fromList(data), watermark);

  final tempFile = File(
    '${Directory.systemTemp.path}/${DateTime.now().millisecondsSinceEpoch}.jpg',
  );
  try {
    await tempFile.writeAsBytes(marked, flush: true);
    await Gal.putImage(tempFile.path);
  } finally {
    if (await tempFile.exists()) await tempFile.delete();
  }
}
