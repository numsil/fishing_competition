import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:fishing_competition/core/services/capture_clock.dart';
import 'package:fishing_competition/core/services/catch_camera_service.dart';
import 'package:fishing_competition/core/services/location_consent_service.dart';
import 'package:fishing_competition/core/theme/app_theme.dart';
import 'package:fishing_competition/core/widgets/app_button.dart';
import 'package:fishing_competition/features/auth/data/auth_repository.dart';
import 'package:fishing_competition/features/catch_box/data/capture_target.dart';
import 'package:fishing_competition/features/catch_box/data/catch_box_item.dart';
import 'package:fishing_competition/features/catch_box/data/catch_box_providers.dart';
import 'package:fishing_competition/features/catch_box/data/catch_box_store.dart';
import 'package:fishing_competition/features/catch_box/presentation/capture_saved_sheet.dart';
import 'package:fishing_competition/features/catch_box/presentation/capture_target_sheet.dart';
import 'package:fishing_competition/features/catch_box/presentation/widgets/catch_box_photo.dart';
import 'package:fishing_competition/features/league/data/league_model.dart';

/// 1×1 PNG.
final _png = base64Decode(
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNkYPhfDwAChwGA60e6kgAAAABJRU5ErkJggg==');

League _league(String id, String title, {String rule = '최대어'}) => League(
      id: id,
      hostId: 'h',
      title: title,
      location: 'x',
      rule: rule,
      startTime: DateTime(2026, 12, 14, 5),
      endTime: DateTime(2026, 12, 14, 18),
      status: 'in_progress',
      createdAt: DateTime(2026, 12, 1),
    );

/// 시트를 띄울 화면을 만들고, 그 화면의 context 를 돌려준다. 저장됨 시트는
/// 방금 찍은 사진을 보관함에서 읽으므로 [store] 를 넘긴다.
Future<BuildContext> _host(WidgetTester tester, {CatchBoxStore? store}) async {
  late BuildContext ctx;
  await tester.pumpWidget(ProviderScope(
    overrides: [
      if (store != null) catchBoxStoreProvider.overrideWithValue(store),
    ],
    child: MaterialApp(
      theme: AppTheme.darkTheme,
      home: Builder(builder: (c) {
        ctx = c;
        return const Scaffold();
      }),
    ),
  ));
  return ctx;
}

void main() {
  group('저장됨 시트', () {
    late Directory base;
    late CatchBoxStore store;

    setUp(() async {
      base = await Directory.systemTemp.createTemp('saved_sheet');
      store = CatchBoxStore(baseDir: () async => base);
    });

    tearDown(() async {
      if (await base.exists()) await base.delete(recursive: true);
    });

    /// 이번 흐름에서 찍어 보관함에 넣은 [n] 장.
    Future<List<CatchBoxItem>> shots(
        WidgetTester tester, CaptureTarget target, int n) async {
      final list = await tester.runAsync(() async {
        final dir = await Directory('${base.path}/cam').create(recursive: true);
        return [
          for (var i = 1; i <= n; i++)
            await store.add(
              userId: 'u1',
              target: target,
              photo: File('${dir.path}/p$i.jpg')..writeAsBytesSync(_png),
              stamp: CaptureStamp(monoMs: 1000 * i, wallMs: i),
              aspectRatio: 1,
            ),
        ];
      });
      return list!;
    }

    testWidgets('대상 이름과 버튼을 보여 주고 누른 것을 돌려준다', (tester) async {
      final target = CaptureTarget.league(_league('l1', 'T백곡지'));
      final shot = await shots(tester, target, 1);
      final ctx = await _host(tester, store: store);
      final result = showCaptureSavedSheet(ctx, target: target, shots: shot);
      await tester.pumpAndSettle();

      expect(find.text('보관함에 저장했어요'), findsOneWidget);
      expect(find.text('T백곡지 · 이번에 1장'), findsOneWidget);
      for (final label in ['바꾸기', '한 장 더 찍기', '길이 입력', '완료']) {
        expect(find.text(label), findsOneWidget, reason: label);
      }
      expect(tester.widget<CatchBoxPhoto>(find.byType(CatchBoxPhoto)).item.id,
          shot.single.id);

      await tester.tap(find.text('한 장 더 찍기'));
      await tester.pumpAndSettle();
      expect(await result, CaptureSheetAction.another);
    });

    testWidgets('바꾸기·길이 입력·완료도 누른 것을 돌려준다', (tester) async {
      final shot = await shots(tester, const CaptureTarget.personal(), 1);
      final ctx = await _host(tester, store: store);
      for (final (label, action) in [
        ('바꾸기', CaptureSheetAction.changeTarget),
        ('길이 입력', CaptureSheetAction.input),
        ('완료', CaptureSheetAction.done),
      ]) {
        final result = showCaptureSavedSheet(ctx,
            target: const CaptureTarget.personal(), shots: shot);
        await tester.pumpAndSettle();
        await tester.tap(find.text(label));
        await tester.pumpAndSettle();
        expect(await result, action, reason: label);
      }
    });

    // 2026-12-20 사용자 요청: "사진 찍고 나서 완료 버튼이 제일 큰게 좋을거같아".
    testWidgets('완료가 맨 아래 제일 큰 주 버튼, 그 위에 한 장 더 찍기·길이 입력이 반씩',
        (tester) async {
      final shot = await shots(tester, const CaptureTarget.personal(), 1);
      final ctx = await _host(tester, store: store);
      showCaptureSavedSheet(ctx,
              target: const CaptureTarget.personal(), shots: shot)
          .ignore();
      await tester.pumpAndSettle();

      Finder button(String label) => find.ancestor(
          of: find.text(label), matching: find.byType(AppButton));
      AppButtonVariant variant(String label) =>
          tester.widget<AppButton>(button(label)).variant;

      expect(variant('완료'), AppButtonVariant.primary);
      expect(variant('한 장 더 찍기'), AppButtonVariant.secondary);
      expect(variant('길이 입력'), AppButtonVariant.secondary);

      final done = tester.getRect(button('완료'));
      final another = tester.getRect(button('한 장 더 찍기'));
      final input = tester.getRect(button('길이 입력'));
      expect(another.top, input.top, reason: '같은 줄');
      expect(another.right, lessThan(input.left), reason: '한 장 더 찍기가 왼쪽');
      expect(another.width, input.width, reason: '반씩');
      expect(done.top, greaterThan(another.bottom), reason: '완료가 그 아래');
      expect((done.left, done.right), (another.left, input.right),
          reason: '완료는 두 버튼을 합친 너비');
      expect(done.height, greaterThanOrEqualTo(another.height));
    });

    testWidgets('무게 리그면 "무게 입력", 아니면 "길이 입력"', (tester) async {
      final weight = CaptureTarget.league(_league('l1', '무게전', rule: '무게'));
      final w = await shots(tester, weight, 1);
      final ctx = await _host(tester, store: store);
      showCaptureSavedSheet(ctx, target: weight, shots: w);
      await tester.pumpAndSettle();
      expect(find.text('무게 입력'), findsOneWidget);
      expect(find.text('길이 입력'), findsNothing);

      await tester.tap(find.text('완료'));
      await tester.pumpAndSettle();
      showCaptureSavedSheet(ctx,
          target: const CaptureTarget.personal(), shots: w);
      await tester.pumpAndSettle();
      expect(find.text('개인 기록 · 이번에 1장'), findsOneWidget);
      expect(find.text('길이 입력'), findsOneWidget);
      expect(find.text('무게 입력'), findsNothing);
      await tester.tap(find.text('완료'));
      await tester.pumpAndSettle();
    });

    testWidgets('여러 장 찍으면 장수를 보여 주고, 사진은 마지막 장', (tester) async {
      final three = await shots(tester, const CaptureTarget.personal(), 3);
      final ctx = await _host(tester, store: store);
      showCaptureSavedSheet(ctx,
          target: const CaptureTarget.personal(), shots: three);
      await tester.pumpAndSettle();
      expect(find.text('개인 기록 · 이번에 3장'), findsOneWidget);
      expect(tester.widget<CatchBoxPhoto>(find.byType(CatchBoxPhoto)).item.id,
          three.last.id);
      await tester.tap(find.text('완료'));
      await tester.pumpAndSettle();
    });

    testWidgets('밖을 눌러 닫으면 null(완료와 같이 끝낸다)', (tester) async {
      final shot = await shots(tester, const CaptureTarget.personal(), 1);
      final ctx = await _host(tester, store: store);
      final result = showCaptureSavedSheet(ctx,
          target: const CaptureTarget.personal(), shots: shot);
      await tester.pumpAndSettle();
      await tester.tapAt(const Offset(10, 10));
      await tester.pumpAndSettle();
      expect(await result, isNull);
    });
  });

  group('대상 시트', () {
    final a = _league('l1', '백곡지 리그');
    final b = _league('l2', '예당지 리그');

    testWidgets('후보 리그와 개인 기록을 보여 주고 고른 것을 돌려준다', (tester) async {
      final ctx = await _host(tester);
      final result = showCaptureTargetSheet(ctx,
          candidates: [a, b], current: CaptureTarget.league(a));
      await tester.pumpAndSettle();

      expect(find.text('백곡지 리그'), findsOneWidget);
      expect(find.text('예당지 리그'), findsOneWidget);
      expect(find.text('개인 기록'), findsOneWidget);

      await tester.tap(find.text('개인 기록'));
      await tester.pumpAndSettle();
      expect((await result)!.kind, CatchKind.personal);
    });

    testWidgets('리그를 고르면 그 리그 정보가 담긴다', (tester) async {
      final ctx = await _host(tester);
      final result = showCaptureTargetSheet(ctx,
          candidates: [a, b], current: const CaptureTarget.personal());
      await tester.pumpAndSettle();
      await tester.tap(find.text('예당지 리그'));
      await tester.pumpAndSettle();

      final picked = (await result)!;
      expect(picked.kind, CatchKind.league);
      expect(picked.leagueId, 'l2');
      expect(picked.leagueTitle, '예당지 리그');
    });

    testWidgets('후보에 없는 시작 리그(extra)도 고를 수 있고, 후보와 겹치면 한 번만 보인다',
        (tester) async {
      // 리그 화면에서 찍기 시작했는데 폰에 저장해 둔 목록에는 그 리그가 없을
      // 때, 개인 기록으로 바꾼 뒤에도 다시 그 리그로 돌아갈 수 있어야 한다.
      const started = CaptureTarget.stored(
          kind: CatchKind.league, leagueId: 'l9', leagueTitle: '금강 리그');
      final ctx = await _host(tester);
      final result = showCaptureTargetSheet(ctx,
          candidates: [a],
          current: const CaptureTarget.personal(),
          extra: [started, CaptureTarget.league(a)]);
      await tester.pumpAndSettle();

      expect(find.text('백곡지 리그'), findsOneWidget);
      await tester.tap(find.text('금강 리그'));
      await tester.pumpAndSettle();
      expect((await result)!.leagueId, 'l9');
    });
  });

  group('폰에 적어 둔 위치 동의', () {
    test('hasAgreedOnDevice: 동의가 기록된 계정만 true', () async {
      SharedPreferences.setMockInitialValues({'location_consent.u1': true});
      expect(await LocationConsentService.hasAgreedOnDevice('u1'), isTrue);
      expect(await LocationConsentService.hasAgreedOnDevice('u2'), isFalse);
    });

    test('rememberOnDevice 뒤에는 그 계정이 true', () async {
      SharedPreferences.setMockInitialValues({});
      await LocationConsentService.rememberOnDevice('u3');
      expect(await LocationConsentService.hasAgreedOnDevice('u3'), isTrue);
      expect(await LocationConsentService.hasAgreedOnDevice('u4'), isFalse);
    });

    // 찍는 순간 좌표를 잡을지는 폰 기록으로 정한다. 그 기록을 개인 기록
    // 화면만 적고 있어서, 서버에는 동의가 있는데 리그 조과만 찍는 사람은
    // 좌표가 늘 빠졌다(2026-12-25 아이폰). 앱을 켤 때·로그인할 때·다시 열
    // 때 받는 계정 정보에 동의가 있으면 폰에도 적는다.
    MyAccountStatus account({DateTime? agreedAt}) => MyAccountStatus(
          status: 'active',
          isDeleted: false,
          role: 'user',
          isVerifier: false,
          locationAgreedAt: agreedAt,
          email: 'a@b.com',
        );

    tearDown(AuthRepository.invalidateAccountStatusCache);

    test('서버에서 받은 계정 정보에 동의가 있으면 폰에도 적는다', () async {
      SharedPreferences.setMockInitialValues({});
      final fetched = account(agreedAt: DateTime.utc(2026, 11, 1));
      await AuthRepository.rememberFetchedStatus('u5', fetched);
      expect(await LocationConsentService.hasAgreedOnDevice('u5'), isTrue);
      expect(AuthRepository.cachedAccountStatus, same(fetched),
          reason: '받아 둔 계정 정보는 시작 화면이 기다리지 않고 쓴다');
    });

    test('서버에 동의가 없으면 폰에 적지 않는다', () async {
      SharedPreferences.setMockInitialValues({});
      await AuthRepository.rememberFetchedStatus('u6', account());
      expect(await LocationConsentService.hasAgreedOnDevice('u6'), isFalse);
    });
  });
}
