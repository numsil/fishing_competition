import 'dart:async';
import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart'
    show AuthChangeEvent, AuthState, PostgrestException, Session, User;
import 'package:fishing_competition/core/services/capture_clock.dart';
import 'package:fishing_competition/features/auth/data/auth_repository.dart';
import 'package:fishing_competition/features/catch_box/data/capture_target.dart';
import 'package:fishing_competition/features/catch_box/data/catch_box_item.dart';
import 'package:fishing_competition/features/catch_box/data/catch_box_providers.dart';
import 'package:fishing_competition/features/catch_box/data/catch_box_store.dart';
import 'package:fishing_competition/features/catch_box/data/catch_box_uploader.dart';

User _user(String id) => User(
      id: id,
      appMetadata: const {},
      userMetadata: const {},
      aud: 'authenticated',
      createdAt: '2026-12-01T00:00:00Z',
    );

AuthState _signedIn(String uid) => AuthState(
      AuthChangeEvent.signedIn,
      Session(accessToken: 'x', tokenType: 'bearer', user: _user(uid)),
    );

class _Uploader extends Fake implements CatchBoxUploader {
  _Uploader(this._run);
  final Future<UploadRunResult> Function() _run;
  final calls = <(String, bool)>[];
  @override
  Future<UploadRunResult> run(String userId, {bool force = false}) {
    calls.add((userId, force));
    return _run();
  }
}

Future<WidgetRef> _widgetRef(WidgetTester tester, List<Override> overrides) async {
  late WidgetRef captured;
  await tester.pumpWidget(ProviderScope(
    overrides: overrides,
    child: Consumer(builder: (_, ref, __) {
      captured = ref;
      return const SizedBox();
    }),
  ));
  return captured;
}

void main() {
  group('catchBoxItems', () {
    late Directory base;
    late CatchBoxStore store;

    setUp(() async {
      base = await Directory.systemTemp.createTemp('catch_box_prov');
      store = CatchBoxStore(baseDir: () async => base);
    });
    tearDown(() async {
      if (await base.exists()) await base.delete(recursive: true);
    });

    Future<CatchBoxItem> add(String user, int wall) async {
      final dir = await Directory('${base.path}/cam').create(recursive: true);
      final f = File('${dir.path}/p$wall.jpg')..writeAsBytesSync([0xFF, 0xD8, 1]);
      return store.add(
        userId: user,
        target: const CaptureTarget.personal(),
        photo: f,
        stamp: CaptureStamp(monoMs: 1, wallMs: wall),
      );
    }

    /// 로그인 상태 스트림은 실제처럼 다시 구독할 수 있게 빌드마다 새로 만든다.
    ProviderContainer container(Stream<AuthState> Function() auth) {
      final c = ProviderContainer(overrides: [
        catchBoxStoreProvider.overrideWithValue(store),
        authStateProvider.overrideWith((ref) => auth()),
      ]);
      addTearDown(c.dispose);
      // 열려 있는 화면처럼 계속 구독해 둔다 (다시 만들어서 새로 읽는 것과 구별).
      c.listen(catchBoxItemsProvider, (_, __) {});
      return c;
    }

    /// 조건을 만족하는 값이 나올 때까지 기다린다 (5초 넘으면 실패).
    Future<List<CatchBoxItem>> until(
        ProviderContainer c, bool Function(List<CatchBoxItem>) ok) {
      final done = Completer<List<CatchBoxItem>>();
      final sub = c.listen<AsyncValue<List<CatchBoxItem>>>(
        catchBoxItemsProvider,
        (_, v) {
          final items = v.valueOrNull;
          if (items != null && ok(items) && !done.isCompleted) {
            done.complete(items);
          }
        },
        fireImmediately: true,
      );
      return done.future
          .timeout(const Duration(seconds: 5))
          .whenComplete(sub.close);
    }

    test('로그인한 계정의 항목만 내보낸다', () async {
      await add('u1', 1);
      await add('u2', 2);
      final c = container(() => Stream.value(_signedIn('u1')));
      final items = await until(c, (l) => l.isNotEmpty);
      expect(items.map((i) => i.userId), ['u1']);
    });

    test('보관함이 바뀌면 다시 내보낸다', () async {
      await add('u1', 1);
      final c = container(() => Stream.value(_signedIn('u1')));
      await until(c, (l) => l.length == 1);
      await add('u1', 2);
      final items = await until(c, (l) => l.length == 2);
      expect(items.map((i) => i.wallAtCaptureMs), [1, 2]);
    });

    test('로그인 전에는 빈 목록', () async {
      await add('u1', 1);
      final c = container(() => const Stream.empty());
      expect(await until(c, (_) => true), isEmpty);
    });
  });

  group('kickCatchBoxUpload', () {
    tearDown(() => AuthRepository.pendingLoginMessage = null);

    testWidgets('userId 를 안 주면 지금 계정으로 보낸다', (tester) async {
      final up = _Uploader(() async => UploadRunResult.empty);
      final ref = await _widgetRef(tester, [
        catchBoxUploaderProvider.overrideWithValue(up),
        currentUserProvider.overrideWith((ref) => _user('u1')),
      ]);
      expect(await kickCatchBoxUpload(ref, force: true), UploadRunResult.empty);
      expect(up.calls, [('u1', true)]);
    });

    testWidgets('로그인 전이면 보내지 않고 null', (tester) async {
      final up = _Uploader(() async => UploadRunResult.empty);
      final ref = await _widgetRef(tester, [
        catchBoxUploaderProvider.overrideWithValue(up),
        currentUserProvider.overrideWith((ref) => null),
      ]);
      expect(await kickCatchBoxUpload(ref), isNull);
      expect(up.calls, isEmpty);
    });

    testWidgets('정지 계정 오류는 밖으로 던지지 않고 로그아웃 안내로 넘긴다',
        (tester) async {
      final up = _Uploader(
          () => Future.error(const PostgrestException(message: 'x', code: '42501')));
      final ref = await _widgetRef(tester, [
        catchBoxUploaderProvider.overrideWithValue(up),
        currentUserProvider.overrideWith((ref) => _user('u1')),
      ]);
      expect(await kickCatchBoxUpload(ref), isNull);
      expect(AuthRepository.pendingLoginMessage, isNotNull);
    });
  });
}
