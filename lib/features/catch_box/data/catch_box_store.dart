import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

import '../../../core/services/capture_clock.dart';
import 'capture_target.dart';
import 'catch_box_item.dart';

/// 보관함 = 앱 전용 폴더(`<application support>/catch_box/`).
///
/// 갤러리·파일 앱에 보이지 않고 사용자가 다른 사진을 넣을 수 없어서,
/// 여기 있는 사진은 낚스타 카메라로 찍은 사진이다. 항목마다 사진
/// `{id}.jpg` 와 정보 `{id}.json` 을 따로 둔다. 하나가 깨져도 나머지는
/// 남는다.
class CatchBoxStore {
  CatchBoxStore({Future<Directory> Function()? baseDir})
      : _baseDir = baseDir ?? getApplicationSupportDirectory;

  final Future<Directory> Function() _baseDir;
  final StreamController<void> _changes = StreamController<void>.broadcast();

  /// add·put·remove 뒤에 알린다.
  Stream<void> get changes => _changes.stream;

  Future<Directory> _box() async {
    final dir = Directory('${(await _baseDir()).path}/catch_box');
    if (!await dir.exists()) await dir.create(recursive: true);
    return dir;
  }

  /// 찍은 사진을 보관함으로 옮기고 입력 전(draft) 항목을 만든다.
  ///
  /// 사진은 **복사한 뒤 원본을 지운다.** 이름 바꾸기는 저장소가 다르면
  /// 실패할 수 있다.
  Future<CatchBoxItem> add({
    required String userId,
    required CaptureTarget target,
    required File photo,
    required CaptureStamp stamp,
    double? aspectRatio,
  }) async {
    final box = await _box();
    final id = newCaptureId();
    final name = '$id.jpg';
    await photo.copy('${box.path}/$name');

    final item = CatchBoxItem(
      id: id,
      userId: userId,
      kind: target.kind,
      photoFile: name,
      aspectRatio: aspectRatio,
      monoAtCaptureMs: stamp.monoMs,
      wallAtCaptureMs: stamp.wallMs,
    ).retarget(target);
    await _write(box, item);

    try {
      await photo.delete();
    } catch (e) {
      // 사진은 이미 보관함에 있다. 원본은 카메라 임시 파일이라 남아도 된다.
      debugPrint('[CatchBox] 원본 삭제 실패: $e');
    }
    _changes.add(null);
    return item;
  }

  /// 그 계정의 항목만, 찍은 순서대로. 읽을 수 없는 항목은 건너뛴다.
  Future<List<CatchBoxItem>> list(String userId) async {
    final box = await _box();
    final items = <CatchBoxItem>[];
    await for (final entity in box.list()) {
      if (entity is! File || !entity.path.endsWith('.json')) continue;
      try {
        final json = jsonDecode(await entity.readAsString());
        final item = CatchBoxItem.fromJson(json as Map<String, dynamic>);
        if (item.userId == userId) items.add(item);
      } catch (e) {
        // 그 항목의 사진은 지우지 않는다.
        debugPrint('[CatchBox] 읽을 수 없는 항목 건너뜀 ${entity.path}: $e');
      }
    }
    items.sort((a, b) => a.wallAtCaptureMs.compareTo(b.wallAtCaptureMs));
    return items;
  }

  Future<File> photoOf(CatchBoxItem item) async =>
      File('${(await _box()).path}/${item.photoFile}');

  Future<void> put(CatchBoxItem item) => _serial(() async {
        await _write(await _box(), item);
        _changes.add(null);
      });

  /// 지금 저장된 내용을 읽어 [change] 로 바꿔 쓴다. 그 사이 항목이
  /// 지워졌으면(이미 올라가 빠졌으면) 아무것도 하지 않고 null.
  ///
  /// 기다리지 않고 나중에 쓰는 일(찍은 위치 붙이기, 대상 바꾸기)은 이것을
  /// 쓴다. 들고 있던 옛 사본을 [put] 하면 지워진 항목이 되살아나거나 그
  /// 사이 바뀐 값(입력·상태)을 덮는다.
  Future<CatchBoxItem?> update(
    CatchBoxItem item,
    CatchBoxItem Function(CatchBoxItem current) change,
  ) =>
      _serial(() async {
        final box = await _box();
        final file = File('${box.path}/${item.id}.json');
        if (!await file.exists()) return null;
        final current = CatchBoxItem.fromJson(
            jsonDecode(await file.readAsString()) as Map<String, dynamic>);
        final next = change(current);
        await _write(box, next);
        _changes.add(null);
        return next;
      });

  Future<void> remove(CatchBoxItem item) => _serial(() async {
        await _delete(await _box(), item);
        _changes.add(null);
      });

  /// 지금 저장된 내용이 [test] 를 통과할 때만 지운다. 지운 항목(지금 저장된
  /// 내용)을 돌려주고, 통과하지 못했거나 이미 없으면 null.
  ///
  /// 확인과 지우기 사이에 다른 쓰기가 끼지 않는다. 보관함 화면은 이것으로
  /// 올리는 중인 항목을 지우지 않는다.
  Future<CatchBoxItem?> removeIf(
    CatchBoxItem item,
    bool Function(CatchBoxItem current) test,
  ) =>
      _serial(() async {
        final box = await _box();
        final file = File('${box.path}/${item.id}.json');
        if (!await file.exists()) return null;
        final current = CatchBoxItem.fromJson(
            jsonDecode(await file.readAsString()) as Map<String, dynamic>);
        if (!test(current)) return null;
        await _delete(box, current);
        _changes.add(null);
        return current;
      });

  Future<void> _delete(Directory box, CatchBoxItem item) async {
    for (final f in [
      File('${box.path}/${item.id}.json'),
      File('${box.path}/${item.photoFile}'),
    ]) {
      if (await f.exists()) await f.delete();
    }
  }

  /// 쓰기(put·update·remove)를 하나씩 차례로 한다. [update] 의 읽고 바꿔
  /// 쓰기 사이에 다른 쓰기가 끼지 않고, 같은 임시 파일을 동시에 쓰지 않는다.
  Future<void> _tail = Future<void>.value();

  Future<T> _serial<T>(Future<T> Function() write) {
    final next = _tail.then((_) => write());
    _tail = next.then<void>((_) {}, onError: (Object _) {});
    return next;
  }

  /// 임시 파일에 다 쓴 뒤 이름을 바꾼다. 쓰다가 꺼져도 예전 내용이 남는다.
  Future<void> _write(Directory box, CatchBoxItem item) async {
    final tmp = File('${box.path}/${item.id}.json.tmp');
    await tmp.writeAsString(jsonEncode(item.toJson()), flush: true);
    await tmp.rename('${box.path}/${item.id}.json');
  }
}
