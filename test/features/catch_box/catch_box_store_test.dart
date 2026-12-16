import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:fishing_competition/core/services/capture_clock.dart';
import 'package:fishing_competition/core/services/catch_camera_service.dart';
import 'package:fishing_competition/features/catch_box/data/capture_target.dart';
import 'package:fishing_competition/features/catch_box/data/catch_box_item.dart';
import 'package:fishing_competition/features/catch_box/data/catch_box_store.dart';
import 'package:fishing_competition/features/league/data/league_model.dart';

const w = 1765700000000;

final _league = League(
  id: 'l1',
  hostId: 'h',
  title: '백곡지 리그',
  location: 'x',
  rule: '최대어',
  startTime: DateTime(2026, 12, 14, 5, 0),
  endTime: DateTime(2026, 12, 14, 18, 0),
  createdAt: DateTime(2026, 12, 1),
);

void main() {
  late Directory base;
  late CatchBoxStore store;

  setUp(() async {
    base = await Directory.systemTemp.createTemp('catch_box_test');
    store = CatchBoxStore(baseDir: () async => base);
  });

  tearDown(() async {
    if (await base.exists()) await base.delete(recursive: true);
  });

  Future<File> photo(String name) async {
    final dir = await Directory('${base.path}/camera').create(recursive: true);
    return File('${dir.path}/$name')..writeAsBytesSync([0xFF, 0xD8, 1, 2, 3]);
  }

  Future<CatchBoxItem> addOne(String user, int wall,
          {CaptureTarget target = const CaptureTarget.personal()}) async =>
      store.add(
        userId: user,
        target: target,
        photo: await photo('p$wall.jpg'),
        stamp: CaptureStamp(monoMs: 1000, wallMs: wall),
      );

  test('add: 사진을 보관함 폴더로 옮기고 촬영 정보를 남긴다', () async {
    final original = await photo('cam.jpg');
    final item = await store.add(
      userId: 'u1',
      target: CaptureTarget.league(_league),
      photo: original,
      stamp: const CaptureStamp(monoMs: 86400000, wallMs: w),
      aspectRatio: 0.75,
    );

    expect(File('${base.path}/catch_box/${item.id}.jpg').existsSync(), isTrue);
    expect(original.existsSync(), isFalse);
    expect(item.photoFile, '${item.id}.jpg');
    expect(item.status, CatchBoxStatus.draft);
    expect(item.monoAtCaptureMs, 86400000);
    expect(item.wallAtCaptureMs, w);
    expect(item.kind, CatchKind.league);
    expect(item.leagueId, 'l1');
    expect(item.leagueTitle, '백곡지 리그');
    expect(item.leagueEndTime, DateTime(2026, 12, 14, 18, 0));
    expect(item.aspectRatio, 0.75);
    expect((await store.list('u1')).single, item);
  });

  test('list: 그 계정 것만, 찍은 순서대로', () async {
    await addOne('u1', w + 2);
    await addOne('u2', w + 3);
    await addOne('u1', w + 1);

    final mine = await store.list('u1');
    expect(mine.map((i) => i.wallAtCaptureMs), [w + 1, w + 2]);
    expect(mine.every((i) => i.userId == 'u1'), isTrue);
    expect((await store.list('u2')).single.wallAtCaptureMs, w + 3);
  });

  test('put 은 덮어쓰고 remove 는 json 과 사진을 둘 다 지운다', () async {
    final item = await addOne('u1', w);
    await store.put(item.copyWith(length: 48, status: CatchBoxStatus.queued));

    final saved = (await store.list('u1')).single;
    expect(saved.length, 48);
    expect(saved.status, CatchBoxStatus.queued);

    await store.remove(saved);
    expect(await store.list('u1'), isEmpty);
    expect(File('${base.path}/catch_box/${item.id}.jpg').existsSync(), isFalse);
    expect(File('${base.path}/catch_box/${item.id}.json').existsSync(), isFalse);
  });

  test('깨진 json 은 건너뛴다', () async {
    final good = await addOne('u1', w);
    await File('${base.path}/catch_box/broken.json').writeAsString('{not json');

    expect(await store.list('u1'), [good]);
  });

  test('저장 경로가 바뀌어도 사진을 찾는다', () async {
    // iOS 는 앱 업데이트 때 앱 폴더 경로가 바뀐다. 파일 이름만 저장해야 한다.
    final item = await addOne('u1', w);
    final moved = await Directory.systemTemp.createTemp('catch_box_moved');
    addTearDown(() => moved.delete(recursive: true));
    await Directory('${moved.path}/catch_box').create();
    for (final f in Directory('${base.path}/catch_box').listSync().whereType<File>()) {
      f.copySync('${moved.path}/catch_box/${f.uri.pathSegments.last}');
    }

    final other = CatchBoxStore(baseDir: () async => moved);
    final again = (await other.list('u1')).single;
    expect(again, item);
    expect((await other.photoOf(again)).existsSync(), isTrue);
  });

  test('changes 는 add·put·remove 때 알린다', () async {
    final events = <void>[];
    final sub = store.changes.listen(events.add);
    addTearDown(sub.cancel);

    final item = await addOne('u1', w);
    await store.put(item.copyWith(length: 40));
    await store.remove(item);
    await Future<void>.delayed(Duration.zero);

    expect(events.length, 3);
  });

  test('update: 들고 있던 옛 사본이 아니라 지금 저장된 내용을 바꿔 쓴다', () async {
    final stale = await addOne('u1', w);
    await store.put(stale.copyWith(length: 45, status: CatchBoxStatus.queued));

    final next =
        await store.update(stale, (cur) => cur.copyWith(lat: 36.9, lng: 127.4));

    final saved = (await store.list('u1')).single;
    expect(next, saved);
    expect(saved.length, 45);
    expect(saved.status, CatchBoxStatus.queued);
    expect(saved.lat, 36.9);
  });

  test('update: 그 사이 지워진 항목은 되살리지 않는다', () async {
    final item = await addOne('u1', w);
    await store.remove(item);

    expect(await store.update(item, (cur) => cur.copyWith(lat: 1)), isNull);
    expect(await store.list('u1'), isEmpty);
  });

  test('update 와 put 이 겹쳐도 차례로 쓴다', () async {
    final item = await addOne('u1', w);
    await Future.wait([
      store.put(item.copyWith(length: 45)),
      store.update(item, (cur) => cur.copyWith(caption: '메모')),
    ]);
    final saved = (await store.list('u1')).single;
    expect(saved.length, 45);
    expect(saved.caption, '메모');
  });

  test('removeIf: 지금 저장된 내용이 조건에 맞을 때만 지우고, 지운 항목을 돌려준다',
      () async {
    final a = await addOne('u1', w);
    await store.put(a.copyWith(status: CatchBoxStatus.uploading));

    final refused = await store.removeIf(
        a, (cur) => cur.status != CatchBoxStatus.uploading);
    expect(refused, isNull);
    expect((await store.list('u1')).single.id, a.id);

    // 들고 있던 사본(a)에는 없는, 그 사이 적힌 값을 돌려준다.
    await store.put(a.copyWith(
        status: CatchBoxStatus.failed, uploadedImageUrl: 'https://x/1.jpg'));
    final removed = await store.removeIf(
        a, (cur) => cur.status != CatchBoxStatus.uploading);
    expect(removed!.uploadedImageUrl, 'https://x/1.jpg');
    expect(await store.list('u1'), isEmpty);
    expect(File('${base.path}/catch_box/${a.photoFile}').existsSync(), isFalse);
  });

  test('removeIf: 이미 없는 항목이면 null', () async {
    final a = await addOne('u1', w);
    await store.remove(a);
    expect(await store.removeIf(a, (_) => true), isNull);
  });

  // 2026-12-16: 넣는 찰나에 앱이 꺼지거나 저장 공간이 빠듯해도 사진이
  // 목록에서 사라지지 않게.
  group('넣기 순서', () {
    test('add: 정보를 임시 이름으로 먼저 적고, 사진을 옮긴 뒤 제 이름을 붙인다',
        () async {
      final seen = <String>[];
      final s = CatchBoxStore(
        baseDir: () async => base,
        renamePhoto: (photo, to) async {
          final dir = to.substring(0, to.lastIndexOf('/'));
          final id = to.split('/').last.replaceAll('.jpg', '');
          seen.add('임시=${File('$dir/$id.json.tmp').existsSync()} '
              '정보=${File('$dir/$id.json').existsSync()}');
          return photo.rename(to);
        },
      );

      final item = await s.add(
        userId: 'u1',
        target: const CaptureTarget.personal(),
        photo: await photo('cam.jpg'),
        stamp: const CaptureStamp(monoMs: 1, wallMs: w),
      );

      expect(seen, ['임시=true 정보=false']);
      final box = '${base.path}/catch_box';
      expect(File('$box/${item.id}.json').existsSync(), isTrue);
      expect(File('$box/${item.id}.json.tmp').existsSync(), isFalse);
      expect((await s.list('u1')).single, item);
    });

    test('add: 옮기기가 안 되면 복사해서 넣고 원본은 지운다', () async {
      final s = CatchBoxStore(
        baseDir: () async => base,
        renamePhoto: (photo, to) async => throw FileSystemException(
            '다른 저장소', to, const OSError('Cross-device link', 18)),
      );
      final original = await photo('cam.jpg');

      final item = await s.add(
        userId: 'u1',
        target: const CaptureTarget.personal(),
        photo: original,
        stamp: const CaptureStamp(monoMs: 1, wallMs: w),
      );

      final box = Directory('${base.path}/catch_box');
      expect(File('${box.path}/${item.photoFile}').readAsBytesSync(),
          [0xFF, 0xD8, 1, 2, 3]);
      expect(original.existsSync(), isFalse);
      expect(box.listSync().where((e) => e.path.endsWith('.part')), isEmpty);
      expect((await s.list('u1')).single, item);
    });

    test('add: 사진을 못 넣으면 실패를 알리고 임시 정보도 남기지 않는다', () async {
      final missing = File('${base.path}/camera/none.jpg');

      await expectLater(
        store.add(
          userId: 'u1',
          target: const CaptureTarget.personal(),
          photo: missing,
          stamp: const CaptureStamp(monoMs: 1, wallMs: w),
        ),
        throwsA(isA<FileSystemException>()),
      );

      expect(Directory('${base.path}/catch_box').listSync(), isEmpty);
      expect(await store.list('u1'), isEmpty);
    });
  });

  group('앱을 켤 때 남은 것 정리', () {
    String boxPath() => '${base.path}/catch_box';

    test('사진과 임시 정보만 남은 항목은 마저 끝내 목록에 다시 보인다', () async {
      final item = await addOne('u1', w);
      final box = boxPath();
      File('$box/${item.id}.json').renameSync('$box/${item.id}.json.tmp');

      final reopened = CatchBoxStore(baseDir: () async => base);
      expect((await reopened.list('u1')).single, item);
      expect(File('$box/${item.id}.json').existsSync(), isTrue);
      expect(File('$box/${item.id}.json.tmp').existsSync(), isFalse);
    });

    test('사진을 옮기기 전에 꺼져 남은 임시 정보는 지운다', () async {
      final item = await addOne('u1', w);
      final box = boxPath();
      File('$box/${item.id}.json').renameSync('$box/${item.id}.json.tmp');
      File('$box/${item.photoFile}').deleteSync();

      final reopened = CatchBoxStore(baseDir: () async => base);
      expect(await reopened.list('u1'), isEmpty);
      expect(Directory(box).listSync(), isEmpty);
    });

    test('고쳐 쓰다 남은 임시 정보는 지우고 원래 내용을 둔다', () async {
      final item = await addOne('u1', w);
      final box = boxPath();
      File('$box/${item.id}.json.tmp').writeAsStringSync(
          jsonEncode(item.copyWith(length: 99).toJson()));

      final reopened = CatchBoxStore(baseDir: () async => base);
      expect((await reopened.list('u1')).single.length, isNull);
      expect(File('$box/${item.id}.json.tmp').existsSync(), isFalse);
    });

    test('다 못 만든 복사본(.part)은 지운다', () async {
      final item = await addOne('u1', w);
      final box = boxPath();
      File('$box/half.jpg.part').writeAsBytesSync([1, 2]);

      final reopened = CatchBoxStore(baseDir: () async => base);
      expect((await reopened.list('u1')).single, item);
      expect(File('$box/half.jpg.part').existsSync(), isFalse);
    });
  });

  test('isDiskFull: 저장 공간 부족(오류 번호 28)만 가려낸다', () {
    expect(
        isDiskFull(const FileSystemException(
            'x', 'p', OSError('No space left on device', 28))),
        isTrue);
    expect(
        isDiskFull(const FileSystemException(
            'x', 'p', OSError('Permission denied', 13))),
        isFalse);
    expect(isDiskFull(const FileSystemException('x')), isFalse);
    expect(isDiskFull(Exception('No space left on device')), isFalse);
  });
}
