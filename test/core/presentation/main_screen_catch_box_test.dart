import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show User;
import 'package:fishing_competition/core/presentation/screens/main_screen.dart';
import 'package:fishing_competition/core/router/app_router.dart';
import 'package:fishing_competition/core/services/capture_clock.dart';
import 'package:fishing_competition/core/services/catch_camera_service.dart';
import 'package:fishing_competition/core/theme/app_theme.dart';
import 'package:fishing_competition/features/auth/data/auth_repository.dart';
import 'package:fishing_competition/features/catch_box/data/capture_target.dart';
import 'package:fishing_competition/features/catch_box/data/catch_box_item.dart';
import 'package:fishing_competition/features/catch_box/data/catch_box_providers.dart';
import 'package:fishing_competition/features/catch_box/data/catch_box_store.dart';
import 'package:fishing_competition/features/catch_box/data/catch_box_uploader.dart';
import 'package:fishing_competition/features/catch_box/data/league_end_reminder.dart';
import 'package:fishing_competition/features/league/data/league_live_sync.dart';
import 'package:fishing_competition/features/league/data/league_repository.dart';

class _Uploader extends Fake implements CatchBoxUploader {
  final results$ = StreamController<UploadRunResult>.broadcast();
  int runs = 0;
  final forces = <bool>[];

  @override
  Stream<UploadRunResult> get results => results$.stream;

  @override
  Future<UploadRunResult> run(String userId, {bool force = false}) async {
    runs++;
    forces.add(force);
    return UploadRunResult.empty;
  }

  @override
  Future<Duration?> nextRetryIn(String userId) async => null;
}

/// 복구(CatchCamera.recover)가 도장을 찍을 때 플랫폼 채널 대신 쓰는 시계.
class _Clock implements MonotonicClock {
  const _Clock();

  @override
  Future<int> elapsedMs() async => 1000;
}

/// 촬영 기록 저장소 (파일 입출력 없이 복구가 바로 끝난다). 기본은 기록 없음.
class _Pending extends Fake implements PendingCaptureStore {
  PendingCapture? value;

  @override
  Future<PendingCapture?> read() async => value;

  @override
  Future<void> clear() async => value = null;
}

/// 글쓰기 카메라 표시 (파일 입출력 없이). 기본은 표시 없음.
class _Marker extends Fake implements FeedCameraMarker {
  DateTime? at;

  @override
  Future<DateTime?> read() async => at;

  @override
  Future<void> clear() async => at = null;
}

/// 저장 공간이 꽉 찬 보관함.
class _FullStore extends Fake implements CatchBoxStore {
  @override
  Future<CatchBoxItem> add({
    required String userId,
    required CaptureTarget target,
    required File photo,
    required CaptureStamp stamp,
    double? aspectRatio,
  }) async =>
      throw const FileSystemException(
          'x', 'p', OSError('No space left on device', 28));
}

/// 알림 플러그인 대신 맞춘 목록만 기록한다.
class _Reminders extends Fake implements LeagueEndReminderScheduler {
  final synced = <List<LeagueReminder>>[];

  @override
  Future<void> sync(List<LeagueReminder> reminders) async =>
      synced.add(reminders);
}

final _user = User(
  id: 'u1',
  appMetadata: const {},
  userMetadata: const {},
  aud: 'authenticated',
  createdAt: '2026-12-01T00:00:00Z',
);

MyAccountStatus _status({required bool completed}) => MyAccountStatus(
      status: 'active',
      isDeleted: false,
      role: null,
      isVerifier: false,
      locationAgreedAt: null,
      email: null,
      profileCompleted: completed,
    );

void main() {
  late _Uploader uploader;
  late _Reminders reminders;
  late StreamController<List<CatchBoxItem>> items$;
  late _Pending pending;
  late _Marker marker;
  late List<RecoveredFeedMedia> savedToGallery;
  final defaultReader = CatchCamera.lostMediaReader;
  final defaultGalleryWriter = CatchCamera.galleryWriter;

  setUp(() {
    SharedPreferences.setMockInitialValues(
        {'catch_box.long_press_hint_seen': true});
    uploader = _Uploader();
    reminders = _Reminders();
    items$ = StreamController<List<CatchBoxItem>>.broadcast();
    CatchCamera.clock = const _Clock();
    CatchCamera.store = pending = _Pending();
    CatchCamera.feedMarker = marker = _Marker();
    CatchCamera.lostMediaReader = () async => null;
    savedToGallery = [];
    CatchCamera.galleryWriter = (m) async => savedToGallery.add(m);
    CatchCamera.debugReset();
  });

  tearDown(() {
    CatchCamera.clock = const PlatformMonotonicClock();
    CatchCamera.store = PendingCaptureStore();
    CatchCamera.feedMarker = FeedCameraMarker();
    CatchCamera.lostMediaReader = defaultReader;
    CatchCamera.galleryWriter = defaultGalleryWriter;
    items$.close();
  });

  Future<void> pump(WidgetTester tester, {CatchBoxStore? store}) async {
    final router = GoRouter(
      initialLocation: AppRoutes.feed,
      routes: [
        ShellRoute(
          builder: (_, __, child) => MainScreen(child: child),
          routes: [
            GoRoute(
              path: AppRoutes.feed,
              builder: (_, __) => const Center(child: Text('피드')),
            ),
            GoRoute(
              path: AppRoutes.myLeague,
              builder: (_, __) => const Center(child: Text('내 기록')),
            ),
          ],
        ),
      ],
    );
    await tester.pumpWidget(ProviderScope(
      overrides: [
        leagueLiveSyncProvider.overrideWith((ref) {}),
        myJoinedLeaguesProvider.overrideWith((ref) async => const []),
        currentUserProvider.overrideWith((ref) => _user),
        catchBoxUploaderProvider.overrideWithValue(uploader),
        catchBoxItemsProvider.overrideWith((ref) => items$.stream),
        leagueEndReminderSchedulerProvider.overrideWithValue(reminders),
        if (store != null) catchBoxStoreProvider.overrideWithValue(store),
      ],
      child: MaterialApp.router(
        theme: AppTheme.darkTheme,
        routerConfig: router,
      ),
    ));
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  testWidgets('처음 열리면(복구 뒤) 한 번, 앱으로 돌아올 때마다 업로드를 돌린다',
      (tester) async {
    await pump(tester);
    expect(uploader.runs, 1);

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump(const Duration(milliseconds: 100));
    expect(uploader.runs, 2);
  });

  testWidgets('올린 결과를 알린다', (tester) async {
    await pump(tester);

    uploader.results$.add(const UploadRunResult(
        uploaded: 2, leagueIds: {'l1'}, personal: false, rejected: 0, failed: 0));
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.text('조과 2건을 올렸어요 🎣'), findsOneWidget);
    await tester.pump(const Duration(seconds: 3));
  });

  testWidgets('거절이 있으면 보관함을 보라고 알린다 — 올린 것도 있으면 한 번에',
      (tester) async {
    await pump(tester);

    uploader.results$.add(const UploadRunResult(
        uploaded: 0, leagueIds: {}, personal: false, rejected: 1, failed: 0));
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('올리지 못한 조과가 있어요. 보관함을 확인해 주세요'), findsOneWidget);
    await tester.pump(const Duration(seconds: 3));

    uploader.results$.add(const UploadRunResult(
        uploaded: 1, leagueIds: {}, personal: true, rejected: 1, failed: 0));
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('조과 1건을 올렸어요. 올리지 못한 조과는 보관함을 확인해 주세요'),
        findsOneWidget);
    await tester.pump(const Duration(seconds: 3));
  });

  testWidgets('보류로 올라간 조과가 있으면 호스트 확인 뒤 순위에 든다고 알린다',
      (tester) async {
    await pump(tester);

    uploader.results$.add(const UploadRunResult(
        uploaded: 2,
        leagueIds: {'l1'},
        personal: false,
        rejected: 0,
        failed: 0,
        held: 1));
    await tester.pump(const Duration(milliseconds: 100));

    expect(
        find.text('조과 2건을 올렸어요. 촬영 시각을 확인하지 못한 1건은 호스트가 확인한 뒤 순위에 들어가요'),
        findsOneWidget);
    expect(find.text('조과 2건을 올렸어요 🎣'), findsNothing);
    await tester.pump(const Duration(seconds: 3));
  });

  testWidgets('보관함이 바뀌면 리그 종료 알림을 맞춘다', (tester) async {
    await pump(tester);
    final end = DateTime.now().add(const Duration(hours: 3));

    items$.add([
      CatchBoxItem(
        id: 'a',
        userId: 'u1',
        kind: CatchKind.league,
        leagueId: 'l1',
        leagueTitle: '백곡지 리그',
        leagueEndTime: end,
        photoFile: 'a.jpg',
        wallAtCaptureMs: 1,
        status: CatchBoxStatus.queued,
      ),
    ]);
    await tester.pump(const Duration(milliseconds: 100));

    expect(reminders.synced.last, [
      LeagueReminder(leagueId: 'l1', title: '백곡지 리그', endTime: end, count: 1),
    ]);
  });

  testWidgets('처음이면 가운데 버튼 위에 안내를 띄우고, 가운데 버튼을 누르면 닫는다',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    await pump(tester);
    expect(find.text('길게 누르면 바로 촬영'), findsOneWidget);

    await tester.tap(find.byKey(const Key('bottom-nav-center')));
    // 눌림 효과 뒤 라우트 전환까지 기다린다.
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('길게 누르면 바로 촬영'), findsNothing);
    expect(find.text('내 기록'), findsOneWidget);
  });

  testWidgets('이미 안내를 봤으면 띄우지 않는다', (tester) async {
    await pump(tester);
    expect(find.text('길게 누르면 바로 촬영'), findsNothing);
  });

  test('canQuickCapture: 로그인했고 추가 정보 입력을 마쳤을 때만', () {
    expect(canQuickCapture(signedIn: false, status: null), isFalse);
    expect(canQuickCapture(signedIn: true, status: null), isTrue);
    expect(canQuickCapture(signedIn: true, status: _status(completed: true)),
        isTrue);
    expect(canQuickCapture(signedIn: true, status: _status(completed: false)),
        isFalse);
  });

  // 2026-12-16: 카메라 사이 앱이 꺼져 되찾은 것을 말없이 버리지 않는다.
  group('앱이 꺼져 되찾은 것', () {
    testWidgets('글쓰기 카메라에서 되찾은 동영상은 사진첩에 저장하고 알린다',
        (tester) async {
      marker.at = DateTime.now();
      CatchCamera.lostMediaReader = () async =>
          LostMedia(file: File('/tmp/lost.mp4'), isVideo: true);

      await pump(tester);

      expect(savedToGallery.single.file.path, '/tmp/lost.mp4');
      expect(find.text('올리던 동영상을 사진첩에 저장해 뒀어요'), findsOneWidget);
      await tester.pump(const Duration(seconds: 5));
    });

    testWidgets('사진첩에 넣지 못하면 실패를 알린다', (tester) async {
      marker.at = DateTime.now();
      CatchCamera.lostMediaReader = () async =>
          LostMedia(file: File('/tmp/lost.jpg'), isVideo: false);
      CatchCamera.galleryWriter = (_) async => throw StateError('권한 없음');

      await pump(tester);

      expect(find.text('올리던 사진을 사진첩에 저장하지 못했어요'), findsOneWidget);
      await tester.pump(const Duration(seconds: 5));
    });

    testWidgets('되찾은 조과 사진을 저장 공간이 없어 못 넣으면 이유를 알린다',
        (tester) async {
      pending.value =
          PendingCapture(kind: CatchKind.personal, at: DateTime.now());
      CatchCamera.lostMediaReader = () async =>
          LostMedia(file: File('/tmp/lost.jpg'), isVideo: false);

      await pump(tester, store: _FullStore());

      expect(savedToGallery, isEmpty);
      expect(find.text('저장 공간이 부족해서 사진을 넣지 못했어요. 폰 저장 공간을 비워 주세요.'),
          findsOneWidget);
      await tester.pump(const Duration(seconds: 5));
    });
  });

  // 2026-12-16: 기다리던 간격이 남아 있어도 앱을 켜거나 다시 열면 바로 보낸다.
  testWidgets('켤 때와 다시 열 때는 기다리지 않고 바로 보낸다', (tester) async {
    await pump(tester);
    expect(uploader.forces, [true]);

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump(const Duration(milliseconds: 100));
    expect(uploader.forces, [true, true]);
  });
}
