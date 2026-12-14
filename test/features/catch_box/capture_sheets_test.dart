import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:fishing_competition/core/services/catch_camera_service.dart';
import 'package:fishing_competition/core/services/location_consent_service.dart';
import 'package:fishing_competition/core/theme/app_theme.dart';
import 'package:fishing_competition/features/catch_box/data/capture_target.dart';
import 'package:fishing_competition/features/catch_box/presentation/capture_saved_sheet.dart';
import 'package:fishing_competition/features/catch_box/presentation/capture_target_sheet.dart';
import 'package:fishing_competition/features/league/data/league_model.dart';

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

/// 시트를 띄울 화면을 만들고, 그 화면의 context 를 돌려준다.
Future<BuildContext> _host(WidgetTester tester) async {
  late BuildContext ctx;
  await tester.pumpWidget(MaterialApp(
    theme: AppTheme.darkTheme,
    home: Builder(builder: (c) {
      ctx = c;
      return const Scaffold();
    }),
  ));
  return ctx;
}

void main() {
  group('저장됨 시트', () {
    testWidgets('대상 이름과 버튼을 보여 주고 누른 것을 돌려준다', (tester) async {
      final ctx = await _host(tester);
      final result = showCaptureSavedSheet(ctx,
          target: CaptureTarget.league(_league('l1', 'T백곡지')), count: 1);
      await tester.pumpAndSettle();

      expect(find.text('📷 T백곡지 보관함에 저장됨'), findsOneWidget);
      for (final label in ['바꾸기', '한 장 더', '길이 입력', '완료']) {
        expect(find.text(label), findsOneWidget, reason: label);
      }

      await tester.tap(find.text('한 장 더'));
      await tester.pumpAndSettle();
      expect(await result, CaptureSheetAction.another);
    });

    testWidgets('바꾸기·길이 입력·완료도 누른 것을 돌려준다', (tester) async {
      final ctx = await _host(tester);
      for (final (label, action) in [
        ('바꾸기', CaptureSheetAction.changeTarget),
        ('길이 입력', CaptureSheetAction.input),
        ('완료', CaptureSheetAction.done),
      ]) {
        final result = showCaptureSavedSheet(ctx,
            target: const CaptureTarget.personal(), count: 1);
        await tester.pumpAndSettle();
        await tester.tap(find.text(label));
        await tester.pumpAndSettle();
        expect(await result, action, reason: label);
      }
    });

    testWidgets('무게 리그면 "무게 입력", 아니면 "길이 입력"', (tester) async {
      final ctx = await _host(tester);
      showCaptureSavedSheet(ctx,
          target: CaptureTarget.league(_league('l1', '무게전', rule: '무게')),
          count: 1);
      await tester.pumpAndSettle();
      expect(find.text('무게 입력'), findsOneWidget);
      expect(find.text('길이 입력'), findsNothing);

      await tester.tap(find.text('완료'));
      await tester.pumpAndSettle();
      showCaptureSavedSheet(ctx,
          target: const CaptureTarget.personal(), count: 1);
      await tester.pumpAndSettle();
      expect(find.text('📷 개인 기록 보관함에 저장됨'), findsOneWidget);
      expect(find.text('길이 입력'), findsOneWidget);
      expect(find.text('무게 입력'), findsNothing);
      await tester.tap(find.text('완료'));
      await tester.pumpAndSettle();
    });

    testWidgets('여러 장 찍으면 장수를 보여 준다', (tester) async {
      final ctx = await _host(tester);
      showCaptureSavedSheet(ctx,
          target: const CaptureTarget.personal(), count: 3);
      await tester.pumpAndSettle();
      expect(find.textContaining('3장'), findsOneWidget);
      await tester.tap(find.text('완료'));
      await tester.pumpAndSettle();
    });

    testWidgets('밖을 눌러 닫으면 null(완료와 같이 끝낸다)', (tester) async {
      final ctx = await _host(tester);
      final result = showCaptureSavedSheet(ctx,
          target: const CaptureTarget.personal(), count: 1);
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
  });
}
