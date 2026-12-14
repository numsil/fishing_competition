import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fishing_competition/core/services/capture_clock.dart';
import 'package:fishing_competition/core/theme/app_theme.dart';
import 'package:fishing_competition/features/catch_box/data/capture_target.dart';
import 'package:fishing_competition/features/catch_box/data/catch_box_item.dart';
import 'package:fishing_competition/features/catch_box/data/catch_box_providers.dart';
import 'package:fishing_competition/features/catch_box/data/catch_box_store.dart';
import 'package:fishing_competition/features/catch_box/data/catch_box_uploader.dart';
import 'package:fishing_competition/features/feed/data/post_model.dart';
import 'package:fishing_competition/features/league/data/league_model.dart';
import 'package:fishing_competition/features/league/data/league_repository.dart';
import 'package:fishing_competition/features/league/presentation/screens/league_catch_screen.dart';
import 'package:fishing_competition/features/my_league/presentation/screens/album_bundle_share_screen.dart';
import 'package:fishing_competition/features/my_league/presentation/screens/personal_catch_batch_screen.dart';
import 'package:fishing_competition/features/my_league/presentation/screens/personal_catch_screen.dart';

/// 1×1 PNG. 보관함 사진은 실제로 그릴 수 있는 이미지여야 한다.
final _png = base64Decode(
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNkYPhfDwAChwGA60e6kgAAAABJRU5ErkJggg==');

/// 업로드는 이 테스트의 관심이 아니다. 불렸는지만 센다.
class _Uploader extends Fake implements CatchBoxUploader {
  int runs = 0;
  @override
  Future<UploadRunResult> run(String userId, {bool force = false}) async {
    runs++;
    return UploadRunResult.empty;
  }
}

League _league({String rule = '최대어'}) => League(
      id: 'l1',
      hostId: 'h',
      title: '백곡지 리그',
      location: 'x',
      rule: rule,
      startTime: DateTime(2026, 12, 14, 5),
      endTime: DateTime(2026, 12, 14, 18),
      status: 'in_progress',
      createdAt: DateTime(2026, 12, 1),
    );

void main() {
  late Directory base;
  late CatchBoxStore store;
  late _Uploader uploader;

  setUp(() async {
    base = await Directory.systemTemp.createTemp('catch_input');
    store = CatchBoxStore(baseDir: () async => base);
    uploader = _Uploader();
  });

  tearDown(() async {
    if (await base.exists()) await base.delete(recursive: true);
  });

  /// 찍어서 보관함에 넣은 입력 전 항목. 좌표가 있으므로 화면이 위치 동의를
  /// 묻지 않는다.
  Future<CatchBoxItem> draft(WidgetTester tester, CaptureTarget target,
      {int wall = 1, double lat = 36.9}) async {
    final item = await tester.runAsync(() async {
      final dir = await Directory('${base.path}/cam').create(recursive: true);
      final f = File('${dir.path}/p$wall.jpg')..writeAsBytesSync(_png);
      final added = await store.add(
        userId: 'u1',
        target: target,
        photo: f,
        stamp: CaptureStamp(monoMs: 1000, wallMs: wall),
        aspectRatio: 1,
      );
      final withGps = added.copyWith(lat: lat, lng: 127.4);
      await store.put(withGps);
      return withGps;
    });
    return item!;
  }

  /// 화면이 보관함 파일을 읽고 쓰는 동안(실제 입출력) 기다린다. 입출력
  /// 한 단계마다 가짜 시계도 돌려야 다음 단계로 넘어가고, 화면 전환
  /// 애니메이션도 끝난다.
  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 20; i++) {
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pump(const Duration(milliseconds: 50));
    }
  }

  /// [ids] 가 모두 대기(queued)가 될 때까지 기다린 뒤 [settle] 한다. 테스트를
  /// 한꺼번에 돌리면 입출력이 느려져 정해진 횟수만으로는 모자란다(실제로
  /// 전체 실행에서만 실패했다). 끝내 안 되면 그냥 돌아가 아래 expect 가
  /// 무엇이 틀렸는지 보여 준다.
  Future<void> settleQueued(WidgetTester tester, List<String> ids) async {
    for (var i = 0; i < 250; i++) {
      final done = await tester.runAsync(() async {
        await Future<void>.delayed(const Duration(milliseconds: 20));
        final byId = {for (final it in await store.list('u1')) it.id: it};
        return ids.every((id) => byId[id]?.status == CatchBoxStatus.queued);
      });
      await tester.pump(const Duration(milliseconds: 50));
      if (done == true) break;
    }
    await settle(tester);
  }

  /// [io] 가 false 면 실제 입출력을 돌리지 않는다. 네트워크 이미지 캐시가
  /// 테스트에 없는 플러그인(path_provider)을 부르기 때문이다.
  Future<void> open(WidgetTester tester, Widget screen,
      {List<Override> extra = const [], bool io = true}) async {
    await tester.binding.setSurfaceSize(const Size(420, 1400));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final nav = GlobalKey<NavigatorState>();
    await tester.pumpWidget(ProviderScope(
      overrides: [
        catchBoxStoreProvider.overrideWithValue(store),
        catchBoxUploaderProvider.overrideWithValue(uploader),
        ...extra,
      ],
      child: MaterialApp(
        theme: AppTheme.darkTheme,
        navigatorKey: nav,
        home: const Scaffold(),
      ),
    ));
    nav.currentState!.push(MaterialPageRoute<bool>(builder: (_) => screen));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    if (io) await settle(tester);
  }

  Future<CatchBoxItem> reload(WidgetTester tester, String id) async =>
      (await tester.runAsync(() => store.list('u1')))!
          .firstWhere((i) => i.id == id);

  /// 안내 배너의 1.8초 타이머를 흘려 보낸다.
  Future<void> finish(WidgetTester tester) =>
      tester.pump(const Duration(seconds: 3));

  testWidgets('리그: 길이를 넣고 등록하면 그 값으로 대기 상태가 된다', (tester) async {
    final item = await draft(tester, CaptureTarget.league(_league()));
    await open(tester, LeagueCatchScreen(item: item));

    await tester.enterText(find.byType(TextField).first, '48.5');
    await tester.tap(find.text('조과 등록하기'));
    await settleQueued(tester, [item.id]);

    final saved = await reload(tester, item.id);
    expect(saved.status, CatchBoxStatus.queued);
    expect(saved.length, 48.5);
    expect(saved.weight, isNull);
    expect(uploader.runs, 1);
    expect(find.byType(LeagueCatchScreen), findsNothing);
    await finish(tester);
  });

  testWidgets('무게 리그는 "무게 (g)" 로 받아 weight 에 넣는다', (tester) async {
    final item =
        await draft(tester, CaptureTarget.league(_league(rule: '무게')));
    await open(tester, LeagueCatchScreen(item: item));
    expect(find.text('무게 (g)'), findsOneWidget);

    await tester.enterText(find.byType(TextField).first, '1250');
    await tester.tap(find.text('조과 등록하기'));
    await settleQueued(tester, [item.id]);

    final saved = await reload(tester, item.id);
    expect(saved.status, CatchBoxStatus.queued);
    expect(saved.weight, 1250);
    expect(saved.length, isNull);
    await finish(tester);
  });

  testWidgets('리그: 측정값이 없으면 등록되지 않는다', (tester) async {
    final item = await draft(tester, CaptureTarget.league(_league()));
    await open(tester, LeagueCatchScreen(item: item));

    await tester.tap(find.text('조과 등록하기'));
    await settle(tester);

    expect((await reload(tester, item.id)).status, CatchBoxStatus.draft);
    expect(uploader.runs, 0);
    expect(find.byType(LeagueCatchScreen), findsOneWidget);
    await finish(tester);
  });

  testWidgets('개인 기록: 길이 없이도 등록되고, 갤러리 선택 메뉴가 없다', (tester) async {
    final item = await draft(tester, const CaptureTarget.personal());
    await open(tester, PersonalCatchScreen(item: item));

    await tester.tap(find.byKey(const Key('catch-photo')), warnIfMissed: false);
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('갤러리에서 선택'), findsNothing);

    await tester.tap(find.text('조과 기록하기'));
    await settleQueued(tester, [item.id]);

    final saved = await reload(tester, item.id);
    expect(saved.status, CatchBoxStatus.queued);
    expect(saved.length, isNull);
    expect(saved.lat, 36.9, reason: '찍을 때 잡은 좌표를 그대로 둔다');
    expect(uploader.runs, 1);
    await finish(tester);
  });

  Finder fieldShowing(String text) =>
      find.ancestor(of: find.text(text), matching: find.byType(TextField));

  testWidgets('개인 기록: 찍은 곳 주소를 채워 보여 주고, 지우고 등록하면 주소 없이 올린다',
      (tester) async {
    final item = await draft(tester, const CaptureTarget.personal());
    await open(tester,
        PersonalCatchScreen(item: item, geocode: (lat, lng) async => '충북 진천군'));

    expect(fieldShowing('충북 진천군'), findsOneWidget);
    await tester.enterText(fieldShowing('충북 진천군'), '');
    await tester.tap(find.text('조과 기록하기'));
    await settleQueued(tester, [item.id]);

    expect((await reload(tester, item.id)).location, '',
        reason: '빈 값 = 주소를 넣지 말라는 뜻(업로더가 다시 채우지 않는다)');
    await finish(tester);
  });

  testWidgets('개인 기록: 주소를 못 찾으면(인터넷 없음) 비워 두고, 올릴 때 채우게 null 로 둔다',
      (tester) async {
    final item = await draft(tester, const CaptureTarget.personal());
    await open(
        tester, PersonalCatchScreen(item: item, geocode: (lat, lng) async => null));

    await tester.tap(find.text('조과 기록하기'));
    await settleQueued(tester, [item.id]);

    expect((await reload(tester, item.id)).location, isNull);
    await finish(tester);
  });

  testWidgets('일괄: 채워 보여 준 주소를 지우고 등록하면 주소 없이 올린다', (tester) async {
    final a = await draft(tester, const CaptureTarget.personal(),
        wall: 1, lat: 36.1);
    await open(
        tester,
        PersonalCatchBatchScreen(
            items: [a], geocode: (lat, lng) async => '충북 진천군'));

    await tester.enterText(find.byType(TextField).first, '40');
    await tester.enterText(fieldShowing('충북 진천군'), '');
    await tester.pump();
    await tester.tap(find.text('1건 등록하기'));
    await settleQueued(tester, [a.id]);

    expect((await reload(tester, a.id)).location, '');
    await finish(tester);
  });

  testWidgets('일괄: 길이를 적은 것만 대기로 바뀌고 공통 메모가 붙는다', (tester) async {
    final a = await draft(tester, const CaptureTarget.personal(),
        wall: 1, lat: 36.1);
    final b = await draft(tester, const CaptureTarget.personal(),
        wall: 2, lat: 36.2);
    final c = await draft(tester, const CaptureTarget.personal(),
        wall: 3, lat: 36.3);
    await open(tester, PersonalCatchBatchScreen(items: [a, b, c]));

    final fields = find.byType(TextField);
    await tester.enterText(fields.at(0), '40');
    await tester.enterText(fields.at(1), '41.5');
    await tester.enterText(fields.last, '새벽 탑워터');
    await tester.pump();
    await tester.tap(find.text('2건 등록하기'));
    await settleQueued(tester, [a.id, b.id]);

    final sa = await reload(tester, a.id);
    final sb = await reload(tester, b.id);
    final sc = await reload(tester, c.id);
    expect([sa.status, sb.status, sc.status],
        [CatchBoxStatus.queued, CatchBoxStatus.queued, CatchBoxStatus.draft]);
    expect([sa.length, sb.length], [40, 41.5]);
    expect([sa.caption, sb.caption], ['새벽 탑워터', '새벽 탑워터']);
    expect([sa.lat, sb.lat], [36.1, 36.2], reason: '좌표는 항목마다 그대로');
    expect(sc.caption, isNull);
    await finish(tester);
  });

  testWidgets('묶음 공유 화면에 리그 태그가 없다', (tester) async {
    final post = Post(
      id: 'p1',
      userId: 'u1',
      imageUrl: '',
      length: 45,
      createdAt: DateTime(2026, 12, 1),
    );
    await open(tester, AlbumBundleShareScreen(posts: [post]), io: false, extra: [
      myJoinedLeaguesProvider.overrideWith((ref) async => [_league()]),
    ]);

    expect(find.text('리그 태그'), findsNothing);
    expect(find.text('백곡지 리그'), findsNothing);
  });
}
