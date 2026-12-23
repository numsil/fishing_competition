import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:fishing_competition/core/services/catch_camera_service.dart';
import 'package:fishing_competition/core/watermark/watermark_spec.dart';
import 'package:fishing_competition/features/catch_box/data/catch_box_item.dart';
import 'package:fishing_competition/features/catch_box/data/catch_submit_repository.dart';
import 'package:fishing_competition/features/catch_box/data/gallery_copy.dart';

CatchBoxItem _league({String rule = '최대어', double? length = 48.5, double? weight}) =>
    CatchBoxItem(
      id: 'c1',
      userId: 'u1',
      kind: CatchKind.league,
      leagueId: 'l1',
      leagueTitle: '백곡지 리그',
      leagueRule: rule,
      length: length,
      weight: weight,
      photoFile: 'c1.jpg',
      wallAtCaptureMs: 1,
      status: CatchBoxStatus.uploading,
    );

final _personal = CatchBoxItem(
  id: 'c2',
  userId: 'u1',
  kind: CatchKind.personal,
  length: 30,
  photoFile: 'c2.jpg',
  wallAtCaptureMs: 1,
  status: CatchBoxStatus.uploading,
);

SubmitAccepted _accepted({
  String reviewStatus = 'approved',
  bool verified = true,
}) =>
    SubmitAccepted(
      postId: 'p1',
      reviewStatus: reviewStatus,
      captureVerified: verified,
      capturedAt: DateTime(2026, 12, 14, 6, 32),
      existed: false,
    );

void main() {
  late Directory dir;
  late File photo;
  late bool access;
  late bool grant;
  late int hasAccessCalls;
  late int requestCalls;
  late List<String> savedPaths;
  late List<List<int>> savedBytes;
  late List<WatermarkSpec> rendered;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    dir = await Directory.systemTemp.createTemp('gallery_copy_test');
    photo = File('${dir.path}/c1.jpg')..writeAsBytesSync([1, 2, 3]);
    access = true;
    grant = true;
    hasAccessCalls = 0;
    requestCalls = 0;
    savedPaths = [];
    savedBytes = [];
    rendered = [];
  });

  tearDown(() => dir.delete(recursive: true));

  WatermarkGalleryCopier copier() => WatermarkGalleryCopier(
        hasAccess: () async {
          hasAccessCalls++;
          return access;
        },
        requestAccess: () async {
          requestCalls++;
          return grant;
        },
        putImage: (path) async {
          savedPaths.add(path);
          savedBytes.add(await File(path).readAsBytes());
        },
        render: (bytes, spec) async {
          rendered.add(spec);
          return Uint8List.fromList([9, ...bytes]);
        },
      );

  test('설정 기본값은 켜짐', () async {
    expect(await const GalleryCopySetting().isEnabled(), isTrue);
    await const GalleryCopySetting().setEnabled(false);
    expect(await const GalleryCopySetting().isEnabled(), isFalse);
  });

  test('꺼져 있으면 아무것도 하지 않는다', () async {
    await const GalleryCopySetting().setEnabled(false);

    await copier().saveCopy(_league(), photo, _accepted());

    expect(hasAccessCalls, 0);
    expect(rendered, isEmpty);
    expect(savedBytes, isEmpty);
  });

  test('권한을 거절하면 설정이 꺼지고 저장하지 않는다', () async {
    access = false;
    grant = false;

    await copier().saveCopy(_league(), photo, _accepted());

    expect(requestCalls, 1);
    expect(await const GalleryCopySetting().isEnabled(), isFalse);
    expect(rendered, isEmpty);
    expect(savedBytes, isEmpty);
  });

  test('권한이 없으면 한 번 묻고, 허락하면 저장한다', () async {
    access = false;

    await copier().saveCopy(_league(), photo, _accepted());

    expect(requestCalls, 1);
    expect(savedBytes, hasLength(1));
    expect(await const GalleryCopySetting().isEnabled(), isTrue);
  });

  test('켜져 있고 권한이 있으면 워터마크 사본을 한 번 저장한다', () async {
    await copier().saveCopy(_league(), photo, _accepted(verified: false));

    expect(requestCalls, 0);
    final spec = rendered.single;
    expect(spec.verified, isFalse);
    expect(spec.number, '48.5');
    expect(spec.unit, 'cm');
    expect(spec.meta, '백곡지 리그 · 2026.12.14 06:32');
    expect(savedBytes.single, [9, 1, 2, 3]);
    // 갤러리에 넘긴 임시 파일은 남기지 않는다.
    expect(File(savedPaths.single).existsSync(), isFalse);
  });

  // 2026-12-15 사용자 결정: 사본은 올리는 순간 한 번 만들어져서 고칠 수
  // 없다. 리그 조과는 인증 뒤에도 호스트가 보류할 수 있다.
  test('리그에서 바로 인정된 조과도 사본에는 인증 마크를 넣지 않는다', () async {
    await copier().saveCopy(_league(), photo, _accepted());
    expect(rendered.single.verified, isFalse);
  });

  test('개인 기록 사본도 인증 마크가 없다 — 올릴 때는 늘 인증 중', () async {
    await copier()
        .saveCopy(_personal, photo, _accepted(reviewStatus: 'pending'));
    expect(rendered.single.verified, isFalse);
  });

  test('워터마크 그리기가 끝나지 않으면 기다리지 않고 실패한다 — 업로드를 막지 않게',
      () async {
    final stuck = WatermarkGalleryCopier(
      hasAccess: () async => true,
      putImage: (path) async => savedPaths.add(path),
      render: (_, __) => Completer<Uint8List>().future,
      renderTimeout: const Duration(milliseconds: 50),
    );

    await expectLater(stuck.saveCopy(_league(), photo, _accepted()),
        throwsA(isA<TimeoutException>()));
    expect(savedPaths, isEmpty);
  });

  test('무게 리그는 g, 개인 기록은 "개인 기록"', () async {
    await copier().saveCopy(
        _league(rule: '무게', length: null, weight: 1250), photo, _accepted());
    await copier().saveCopy(_personal, photo, _accepted());

    expect(rendered[0].number, '1250');
    expect(rendered[0].unit, 'g');
    expect(rendered[1].meta, '개인 기록 · 2026.12.14 06:32');
  });

  // 2026-12-21 사용자 결정: 사본에도 잡은 사람의 @고유 이름을 넣는다.
  // 이름 때문에 사본을 잃으면 안 된다 — 사본은 폰에 남는 유일한 사진이다.
  group('고유 이름', () {
    late List<String> asked;
    late DateTime clock;
    late Future<String?> Function(String userId) lookup;

    setUp(() {
      asked = [];
      clock = DateTime(2026, 12, 21, 9);
      lookup = (_) async => '배스왕';
    });

    WatermarkGalleryCopier named(
            {Duration timeout = const Duration(seconds: 5)}) =>
        WatermarkGalleryCopier(
          hasAccess: () async => true,
          putImage: (path) async {
            savedPaths.add(path);
            savedBytes.add(await File(path).readAsBytes());
          },
          render: (bytes, spec) async {
            rendered.add(spec);
            return Uint8List.fromList([9, ...bytes]);
          },
          userKeyOf: (uid) {
            asked.add(uid);
            return lookup(uid);
          },
          userKeyTimeout: timeout,
          now: () => clock,
        );

    test('잡은 사람의 고유 이름을 물어 "@고유 이름"으로 넣는다', () async {
      await named().saveCopy(_league(), photo, _accepted());

      expect(asked, ['u1']);
      expect(rendered.single.account, '@배스왕');
    });

    test('고유 이름을 못 받아 와도 사본은 이름 없이 저장한다', () async {
      lookup = (_) async => throw Exception('연결 끊김');

      await named().saveCopy(_league(), photo, _accepted());

      expect(rendered.single.account, isNull);
      expect(savedBytes, hasLength(1));
    });

    test('고유 이름 묻기가 끝나지 않으면 기다리지 않고 이름 없이 저장한다',
        () async {
      lookup = (_) => Completer<String?>().future;

      await named(timeout: const Duration(milliseconds: 50))
          .saveCopy(_league(), photo, _accepted());

      expect(rendered.single.account, isNull);
      expect(savedBytes, hasLength(1));
    });

    test('연달아 올리면 한 번만 묻고, 3분이 지나거나 계정이 바뀌면 다시 묻는다',
        () async {
      final c = named();
      await c.saveCopy(_league(), photo, _accepted());
      clock = clock.add(const Duration(minutes: 2));
      await c.saveCopy(_personal, photo, _accepted());
      expect(asked, ['u1']);

      clock = clock.add(const Duration(minutes: 1, seconds: 1));
      await c.saveCopy(_league(), photo, _accepted());
      expect(asked, ['u1', 'u1']);

      await c.saveCopy(_personal.copyWith(userId: 'u2'), photo, _accepted());
      expect(asked, ['u1', 'u1', 'u2']);
      expect(rendered.map((s) => s.account), everyElement('@배스왕'));
    });

    test('못 받아 온 것은 기억하지 않는다 — 다음 장에서 다시 묻는다', () async {
      var fail = true;
      lookup = (_) async {
        if (fail) throw Exception('연결 끊김');
        return '배스왕';
      };
      final c = named();

      await c.saveCopy(_league(), photo, _accepted());
      fail = false;
      await c.saveCopy(_league(), photo, _accepted());

      expect(asked, ['u1', 'u1']);
      expect(rendered.map((s) => s.account), [null, '@배스왕']);
    });
  });
}
