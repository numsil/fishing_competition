import 'dart:io';

import 'package:flutter/foundation.dart';

/// 서버로 보내려고 만든 압축본만 지운다.
///
/// 압축에 실패하면 `compressForUpload` 가 원본을 그대로 돌려준다. 그때
/// "압축본"을 지우면 원본이 사라지므로 지우지 않는다.
Future<void> deleteUploadCopy(File copy, File original) async {
  if (copy.path == original.path) return;
  try {
    if (await copy.exists()) await copy.delete();
  } catch (e) {
    debugPrint('[Feed] 압축본 정리 실패: $e');
  }
}

/// 고른 사진 원본(폰 안 사본)을 지운다. 글 저장이 끝난 **뒤에만** 부른다.
///
/// 중간에 실패하면 남겨 둬야 '올리기'를 다시 눌러 같은 사진으로 올릴 수
/// 있다. 카메라로 바로 찍은 사진은 사진첩에도 없어서, 먼저 지우면 영영
/// 사라진다 (2026-12-16).
Future<void> deletePickedFiles(Iterable<File> files) async {
  for (final f in files) {
    try {
      if (await f.exists()) await f.delete();
    } catch (e) {
      debugPrint('[Feed] 고른 사진 정리 실패: $e');
    }
  }
}
