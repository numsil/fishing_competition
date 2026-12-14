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
}
