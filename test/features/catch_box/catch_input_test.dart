import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fishing_competition/core/services/capture_clock.dart';
import 'package:fishing_competition/core/theme/app_theme.dart';
import 'package:fishing_competition/core/widgets/app_button.dart';
import 'package:fishing_competition/core/widgets/app_icon_button.dart';
import 'package:fishing_competition/features/catch_box/data/capture_target.dart';
import 'package:fishing_competition/features/catch_box/data/catch_box_item.dart';
import 'package:fishing_competition/features/catch_box/data/catch_box_providers.dart';
import 'package:fishing_competition/features/catch_box/data/catch_box_store.dart';
import 'package:fishing_competition/features/catch_box/data/catch_box_uploader.dart';
import 'package:fishing_competition/features/catch_box/presentation/capture_flow.dart'
    show attachCaptureLocation;
import 'package:fishing_competition/features/catch_box/presentation/widgets/catch_box_photo.dart';
import 'package:fishing_competition/features/catch_box/presentation/widgets/catch_photo_zoom.dart';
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

  /// 좌표가 아직 없는 리그 사진. [wallMs] 는 찍은 시각(1970 년부터 ms).
  Future<CatchBoxItem> leagueShot(WidgetTester tester, {int wallMs = 1}) async {
    final item = await tester.runAsync(() async {
      final dir = await Directory('${base.path}/cam').create(recursive: true);
      final f = File('${dir.path}/l$wallMs.jpg')..writeAsBytesSync(_png);
      return store.add(
        userId: 'u1',
        target: CaptureTarget.league(_league()),
        photo: f,
        stamp: CaptureStamp(monoMs: 1000, wallMs: wallMs),
        aspectRatio: 1,
      );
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

  /// 화면을 띄우거나 닫은 뒤 두 장면을 넘긴다. 새 화면은 띄운 첫 장면에
  /// 숨겨져 있고(영웅 전환이 크기를 잰다), 닫힐 때도 둘째 장면에야 빠진다.
  Future<void> step(WidgetTester tester) async {
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
  }

  /// 안내 배너의 1.8초 타이머를 흘려 보낸다.
  Future<void> finish(WidgetTester tester) =>
      tester.pump(const Duration(seconds: 3));

  testWidgets('리그: 길이를 넣고 등록하면 그 값으로 대기 상태가 된다', (tester) async {
    final item = await draft(tester, CaptureTarget.league(_league()));
    await open(tester, LeagueCatchScreen(item: item));

    await tester.enterText(find.byType(TextField).first, '48.5');
    await tester.tap(find.text('등록하기'));
    await settleQueued(tester, [item.id]);

    final saved = await reload(tester, item.id);
    expect(saved.status, CatchBoxStatus.queued);
    expect(saved.length, 48.5);
    expect(saved.weight, isNull);
    expect(uploader.runs, 1);
    expect(find.byType(LeagueCatchScreen), findsNothing);
    await finish(tester);
  });

  testWidgets('리그: 입력하는 사이 도착한 찍은 곳 좌표를 등록할 때 지우지 않는다',
      (tester) async {
    // 좌표는 몇 초 늦게 온다. 화면이 열릴 때 받은 사본에는 좌표가 없다 —
    // 그 사본을 통째로 다시 쓰면 그 사이 도착한 좌표가 지워진다.
    final item = await leagueShot(tester);
    expect(item.lat, isNull);
    await open(tester, LeagueCatchScreen(item: item));

    // 화면이 열린 뒤에 좌표가 도착한다.
    await tester.runAsync(() => attachCaptureLocation(
        store, item, () async => (lat: 36.9, lng: 127.4)));

    await tester.enterText(find.byType(TextField).first, '48.5');
    await tester.tap(find.text('등록하기'));
    await settleQueued(tester, [item.id]);

    final saved = await reload(tester, item.id);
    expect(saved.status, CatchBoxStatus.queued);
    expect(saved.length, 48.5);
    expect(saved.lat, 36.9);
    expect(saved.lng, 127.4);
    await finish(tester);
  });

  testWidgets('리그: 입력하는 사이 보관함에서 지워진 사진은 등록할 때 되살리지 않는다',
      (tester) async {
    final item = await draft(tester, CaptureTarget.league(_league()));
    await open(tester, LeagueCatchScreen(item: item));

    await tester.runAsync(() => store.remove(item));

    await tester.enterText(find.byType(TextField).first, '48.5');
    await tester.tap(find.text('등록하기'));
    await settle(tester);

    final left = await tester.runAsync(() => store.list('u1'));
    expect(left!.where((i) => i.id == item.id), isEmpty);
    expect(uploader.runs, 0);
    expect(find.text('보관함에서 지워진 사진이라 등록하지 못했어요.'), findsOneWidget);
    expect(find.byType(LeagueCatchScreen), findsNothing);
    await finish(tester);
  });

  testWidgets('무게 리그는 "무게" 칸과 g 단위로 받아 weight 에 넣는다', (tester) async {
    final item =
        await draft(tester, CaptureTarget.league(_league(rule: '무게')));
    await open(tester, LeagueCatchScreen(item: item));
    expect(find.text('무게'), findsOneWidget);
    expect(find.text('g'), findsOneWidget);
    expect(find.text('cm'), findsNothing);

    await tester.enterText(find.byType(TextField).first, '1250');
    await tester.tap(find.text('등록하기'));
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

    await tester.tap(find.text('등록하기'));
    await settle(tester);

    expect((await reload(tester, item.id)).status, CatchBoxStatus.draft);
    expect(uploader.runs, 0);
    expect(find.byType(LeagueCatchScreen), findsOneWidget);
    await finish(tester);
  });

  // 2026-12-15 화면 정리: 같은 등록 버튼이 위·아래 두 개였다. 아래 하나만.
  testWidgets('리그: 위쪽 등록 버튼이 없고, 제목 아래 리그 이름', (tester) async {
    final item = await draft(tester, CaptureTarget.league(_league()));
    await open(tester, LeagueCatchScreen(item: item));

    expect(find.text('등록'), findsNothing);
    expect(find.text('등록하기'), findsOneWidget);
    expect(find.text('조과 등록'), findsOneWidget);
    expect(find.text('백곡지 리그'), findsOneWidget);
    expect(find.text('cm'), findsOneWidget, reason: '단위는 칸 안에 한 번만');
    expect(find.text('50cm 이상이면 런커 배지를 받아요'), findsOneWidget);
  });

  testWidgets('개인 기록: 길이 없이도 등록되고, 갤러리 선택 메뉴가 없다', (tester) async {
    final item = await draft(tester, const CaptureTarget.personal());
    await open(tester, PersonalCatchScreen(item: item));

    // 사진을 누르면 메뉴가 아니라 크게 보는 화면이 열린다. 닫고 등록한다.
    await tester.tap(find.byKey(const Key('catch-photo')));
    await step(tester);
    expect(find.byType(CatchPhotoZoomScreen), findsOneWidget);
    expect(find.text('갤러리에서 선택'), findsNothing);
    await tester.tap(find.descendant(
        of: find.byType(CatchPhotoZoomScreen),
        matching: find.byWidgetPredicate(
            (w) => w is AppIconButton && w.semanticLabel == '닫기')));
    await step(tester);
    expect(find.byType(CatchPhotoZoomScreen), findsNothing);

    await tester.tap(find.text('등록하기'));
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

  // 리그 조과도 찍은 곳을 남긴다(12/25). 리그 입력 화면의 장소 칸은 찍은
  // 곳을 보여 주기만 한다 — 대회에서는 찍은 곳이 증거라 고칠 수 없다(12/25
  // 결정). 비어 있으면 왜 비었는지 알려 준다.
  testWidgets('리그: 장소 칸에 찍은 곳 주소를 보여 주고, 고칠 수 없다', (tester) async {
    final item = await draft(tester, CaptureTarget.league(_league()));
    await open(
        tester,
        LeagueCatchScreen(
            item: item, geocode: (lat, lng) async => '충북 진천군 백곡면'));

    expect(find.text('장소'), findsOneWidget);
    expect(fieldShowing('충북 진천군 백곡면'), findsOneWidget);
    expect(tester.widget<TextField>(fieldShowing('충북 진천군 백곡면')).readOnly,
        isTrue);
    await finish(tester);
  });

  testWidgets('리그: 입력하는 사이 좌표가 오면 장소 칸이 채워진다', (tester) async {
    final item = await leagueShot(tester,
        wallMs: DateTime.now().millisecondsSinceEpoch);
    await open(
        tester,
        LeagueCatchScreen(
          item: item,
          geocode: (lat, lng) async => '충북 진천군 백곡면',
          locationAllowed: (_) async => true,
        ));
    expect(find.text('찍은 곳을 찾는 중이에요'), findsOneWidget);

    await tester.runAsync(() => attachCaptureLocation(
        store, item, () async => (lat: 36.9, lng: 127.4)));
    await settle(tester);

    expect(fieldShowing('충북 진천군 백곡면'), findsOneWidget);
    await finish(tester);
  });

  testWidgets('리그: 위치 허락이 없으면 장소 칸이 그렇다고 알려 준다', (tester) async {
    final item = await leagueShot(tester,
        wallMs: DateTime.now().millisecondsSinceEpoch);
    await open(tester,
        LeagueCatchScreen(item: item, locationAllowed: (_) async => false));

    expect(find.text('위치 허락이 없어요'), findsOneWidget);
    await finish(tester);
  });

  testWidgets('리그: 찍은 지 오래됐는데 좌표가 없으면 못 잡았다고 알려 준다', (tester) async {
    final item = await leagueShot(tester);
    await open(tester,
        LeagueCatchScreen(item: item, locationAllowed: (_) async => true));

    expect(find.text('찍은 곳을 잡지 못했어요'), findsOneWidget);
    await finish(tester);
  });

  testWidgets('리그: 주소를 못 찾으면(인터넷 없음) 올릴 때 찾는다고 알려 준다', (tester) async {
    final item = await draft(tester, CaptureTarget.league(_league()));
    await open(
        tester, LeagueCatchScreen(item: item, geocode: (lat, lng) async => null));

    expect(find.text('주소는 올릴 때 찾아요'), findsOneWidget);
    await finish(tester);
  });

  testWidgets('개인 기록: 찍은 곳 주소를 채워 보여 주고, 지우고 등록하면 주소 없이 올린다',
      (tester) async {
    final item = await draft(tester, const CaptureTarget.personal());
    await open(tester,
        PersonalCatchScreen(item: item, geocode: (lat, lng) async => '충북 진천군'));

    expect(fieldShowing('충북 진천군'), findsOneWidget);
    await tester.enterText(fieldShowing('충북 진천군'), '');
    await tester.tap(find.text('등록하기'));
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

    await tester.tap(find.text('등록하기'));
    await settleQueued(tester, [item.id]);

    expect((await reload(tester, item.id)).location, isNull);
    await finish(tester);
  });

  // 2026-12-15 화면 정리: 위쪽에 좌표 숫자(36.90000, 127.40000)가 보였다.
  testWidgets('개인 기록: 좌표 숫자가 보이지 않고 장소·메모에 선택 표시', (tester) async {
    final item = await draft(tester, const CaptureTarget.personal());
    await open(tester,
        PersonalCatchScreen(item: item, geocode: (lat, lng) async => null));

    expect(find.textContaining('36.9'), findsNothing);
    expect(find.text('장소'), findsOneWidget);
    expect(find.text('메모'), findsOneWidget);
    expect(find.text('선택'), findsNWidgets(2));
    expect(find.text('등록'), findsNothing);
    expect(find.text('등록하기'), findsOneWidget);
    expect(find.text('조과 등록'), findsOneWidget);
    expect(find.text('개인 기록'), findsOneWidget);
    expect(
        find.byWidgetPredicate(
            (w) => w is AppIconButton && w.semanticLabel == '현재 위치'),
        findsNothing,
        reason: '찍을 때 잡은 좌표가 있으면 그 자리를 쓴다(지금까지와 같은 조건)');
  });

  testWidgets('개인 기록: 확대 화면에서 적은 길이로 등록된다', (tester) async {
    final item = await draft(tester, const CaptureTarget.personal());
    await open(tester,
        PersonalCatchScreen(item: item, geocode: (lat, lng) async => null));

    await tester.tap(find.byKey(const Key('catch-photo')));
    await step(tester);
    await tester.enterText(
        find.descendant(
            of: find.byType(CatchPhotoZoomScreen),
            matching: find.byType(TextField)),
        '44.5');
    await tester.tap(find.text('확인'));
    await step(tester);
    expect(find.byType(CatchPhotoZoomScreen), findsNothing);
    expect(fieldShowing('44.5'), findsOneWidget,
        reason: '확대 화면 칸과 입력 화면 칸은 같은 값');

    await tester.tap(find.text('등록하기'));
    await settleQueued(tester, [item.id]);

    expect((await reload(tester, item.id)).length, 44.5);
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
    await tester.tap(find.text('1장 등록하기'));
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
    await tester.tap(find.text('2장 등록하기'));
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

  testWidgets('일괄: 아무것도 안 적으면 "길이를 입력해 주세요"로 꺼져 있다', (tester) async {
    final a = await draft(tester, const CaptureTarget.personal(),
        wall: 1, lat: 36.1);
    final b = await draft(tester, const CaptureTarget.personal(),
        wall: 2, lat: 36.2);
    await open(
        tester,
        PersonalCatchBatchScreen(
            items: [a, b], geocode: (lat, lng) async => null));

    expect(find.text('조과 2장 등록'), findsOneWidget);
    expect(find.text('개인 기록'), findsOneWidget);
    final off = tester.widget<AppButton>(find.ancestor(
        of: find.text('길이를 입력해 주세요'), matching: find.byType(AppButton)));
    expect(off.onPressed, isNull);

    await tester.enterText(find.byType(TextField).first, '40');
    await tester.pump();
    expect(find.text('1장 등록하기'), findsOneWidget);
  });

  // 2026-12-15 화면 정리: 줄마다 X 가 있어 지우기로 오해했다(사진은 그대로 남는다).
  testWidgets('일괄: 목록에서 빼는 X 가 없다', (tester) async {
    final a = await draft(tester, const CaptureTarget.personal(),
        wall: 1, lat: 36.1);
    final b = await draft(tester, const CaptureTarget.personal(),
        wall: 2, lat: 36.2);
    await open(
        tester,
        PersonalCatchBatchScreen(
            items: [a, b], geocode: (lat, lng) async => null));

    expect(find.byTooltip('목록에서 제외'), findsNothing);
    expect(
        find.text('사진을 누르면 크게 보여요. 길이를 안 적은 사진은 보관함에 남아요.'),
        findsOneWidget);
    expect(find.text('선택 · 모든 사진에 같이 들어가요'), findsNWidgets(2));
    expect(
        find.byWidgetPredicate(
            (w) => w is AppIconButton && w.semanticLabel == '현재 위치'),
        findsOneWidget,
        reason: '여러 장은 지금처럼 늘 보인다(좌표 없는 사진에만 쓰여 덮어쓰지 않음)');
  });

  testWidgets('일괄: 두 번째 사진을 눌러 확대 화면에서 적으면 그 칸에 들어가고 장수가 바뀐다',
      (tester) async {
    final a = await draft(tester, const CaptureTarget.personal(),
        wall: 1, lat: 36.1);
    final b = await draft(tester, const CaptureTarget.personal(),
        wall: 2, lat: 36.2);
    final c = await draft(tester, const CaptureTarget.personal(),
        wall: 3, lat: 36.3);
    await open(
        tester,
        PersonalCatchBatchScreen(
            items: [a, b, c], geocode: (lat, lng) async => null));

    await tester.tap(find.byType(CatchBoxPhoto).at(1));
    await step(tester);
    expect(find.text('2/3'), findsOneWidget);
    await tester.enterText(
        find.descendant(
            of: find.byType(CatchPhotoZoomScreen),
            matching: find.byType(TextField)),
        '41');
    await tester.tap(find.text('다음'));
    await step(tester);
    expect(find.text('3/3'), findsOneWidget);
    await tester.tap(find.text('확인'));
    await step(tester);

    expect(find.byType(CatchPhotoZoomScreen), findsNothing);
    final fields = find.byType(TextField);
    expect(
        [for (var i = 0; i < 3; i++) tester.widget<TextField>(fields.at(i)).controller!.text],
        ['', '41', '']);
    expect(find.text('1장 등록하기'), findsOneWidget);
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
