import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:fishing_competition/features/feed/data/picked_file_cleanup.dart';

/// 일반 글을 올리다 실패해도 고른 사진 원본이 남아, '올리기'를 다시 누르면
/// 같은 사진으로 올라가야 한다 (2026-12-16 사진 유실 막기).
void main() {
  late Directory dir;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('picked_cleanup');
  });

  tearDown(() async {
    if (await dir.exists()) await dir.delete(recursive: true);
  });

  File file(String name) =>
      File('${dir.path}/$name')..writeAsBytesSync([1, 2, 3]);

  test('deleteUploadCopy: 압축본만 지우고 원본은 둔다', () async {
    final original = file('cam.jpg');
    final copy = file('cam_compressed.jpg');

    await deleteUploadCopy(copy, original);

    expect(copy.existsSync(), isFalse);
    expect(original.existsSync(), isTrue);
  });

  test('deleteUploadCopy: 압축에 실패해 원본을 그대로 받았으면 지우지 않는다', () async {
    final original = file('cam.jpg');

    await deleteUploadCopy(File(original.path), original);

    expect(original.existsSync(), isTrue);
  });

  test('deletePickedFiles: 있는 것은 지우고 없는 것은 넘어간다', () async {
    final a = file('a.jpg');
    final gone = File('${dir.path}/gone.jpg');

    await deletePickedFiles([a, gone]);

    expect(a.existsSync(), isFalse);
  });

  // 일반 글 저장은 서버를 흉내 낼 장치가 없어서, 지우는 순서를 파일 내용으로
  // 지킨다.
  group('feed_repository: 글 저장이 끝나기 전에는 고른 사진 원본을 지우지 않는다', () {
    final src =
        File('lib/features/feed/data/feed_repository.dart').readAsStringSync();

    String body(String signature) {
      final start = src.indexOf(signature);
      expect(start, isNot(-1), reason: signature);
      final next = src.indexOf('\n  Future<', start + signature.length);
      return src.substring(start, next == -1 ? src.length : next);
    }

    test('사진을 올리는 중에 원본을 바로 지우지 않는다', () {
      for (final call in [
        'm.file.delete()',
        'imageFiles[i].delete()',
        'imageFile.delete()',
        'newImageFiles[i].delete()',
      ]) {
        expect(src.contains(call), isFalse, reason: call);
      }
    });

    test('새 글: 글 저장 뒤에 원본을 지운다', () {
      final b = body('Future<void> createPost(');
      final saved = b.indexOf(".from('posts').insert(");
      expect(saved, isNot(-1));
      expect(b.indexOf('deletePickedFiles('), greaterThan(saved));
    });

    test('글 수정: 글 저장 뒤에 원본을 지운다', () {
      final b = body('Future<void> updatePost(');
      final saved = b.indexOf(".from('posts').update(updates)");
      expect(saved, isNot(-1));
      expect(b.indexOf('deletePickedFiles('), greaterThan(saved));
    });
  });
}
