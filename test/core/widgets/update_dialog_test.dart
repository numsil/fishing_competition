import 'package:fishing_competition/core/services/app_update_service.dart';
import 'package:fishing_competition/core/theme/app_theme.dart';
import 'package:fishing_competition/core/widgets/update_dialog.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

// 2026-12-22 스토어용 앱(1.0.9~)의 업데이트 창.
// 스토어용 '업데이트' 는 스토어 화면만 연다(설치는 스토어가 한다).
void main() {
  // 스토어용 경로는 서비스를 부르지 않는다(시험용 설치 파일 경로만 부름).
  final service = AppUpdateService(SupabaseClient('https://x.invalid', 'anon'));
  const appStoreUrl =
      'https://apps.apple.com/kr/app/%EB%82%9A%EC%8A%A4%ED%83%80-nakstar/id6770762785';
  const playUrl =
      'https://play.google.com/store/apps/details?id=com.glution.nakstar';
  const forcedLine = '계속 쓰려면 업데이트가 필요해요.';
  const title = '새 버전 출시 🎉';

  AppVersionInfo info({
    bool force = false,
    bool store = true,
    String? iosUrl = appStoreUrl,
    String? apkUrl,
  }) =>
      AppVersionInfo(
        version: '1.0.10',
        buildNumber: 64,
        currentBuildNumber: 63,
        iosUrl: iosUrl,
        apkUrl: apkUrl,
        forceUpdate: force,
        storeBuild: store,
        packageName: 'com.glution.nakstar',
      );

  // '열기' 를 누르면 창이 뜨는 화면. 창이 연 주소를 돌려준다.
  Future<List<Uri>> showIt(
    WidgetTester tester,
    AppVersionInfo i, {
    bool launchOk = true,
  }) async {
    final opened = <Uri>[];
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.darkTheme,
      home: Builder(
        builder: (context) => Scaffold(
          body: Center(
            child: GestureDetector(
              onTap: () => showUpdateDialog(
                context,
                i,
                service,
                launcher: (uri) async {
                  opened.add(uri);
                  return launchOk;
                },
              ),
              child: const Text('열기'),
            ),
          ),
        ),
      ),
    ));
    await tester.tap(find.text('열기'));
    await tester.pumpAndSettle();
    return opened;
  }

  group('storeUpdateUrl — 스토어용 업데이트 주소', () {
    test('안드로이드는 패키지 이름으로 플레이 스토어 주소', () {
      expect(
        storeUpdateUrl(
            isAndroid: true,
            packageName: 'com.glution.nakstar',
            iosUrl: appStoreUrl),
        playUrl,
      );
    });

    test('아이폰은 서버 표의 ios_url', () {
      expect(
        storeUpdateUrl(
            isAndroid: false,
            packageName: 'com.glution.nakstar',
            iosUrl: appStoreUrl),
        appStoreUrl,
      );
    });

    test('아이폰 주소가 없거나 비면 null', () {
      for (final u in [null, '', '  ']) {
        expect(
          storeUpdateUrl(
              isAndroid: false, packageName: 'com.glution.nakstar', iosUrl: u),
          isNull,
          reason: '$u',
        );
      }
    });

    test('안드로이드 패키지 이름이 비면 null', () {
      expect(storeUpdateUrl(isAndroid: true, packageName: ''), isNull);
    });
  });

  group('업데이트 창', () {
    testWidgets('강제 창: 안내 줄이 있고 나중에가 없으며 바깥을 눌러도 안 닫힌다',
        (tester) async {
      await showIt(tester, info(force: true));

      expect(find.text(forcedLine), findsOneWidget);
      expect(find.text('나중에'), findsNothing);

      await tester.tapAt(const Offset(4, 4));
      await tester.pumpAndSettle();
      expect(find.text(title), findsOneWidget);
    });

    testWidgets('안내 창: 나중에가 있고 강제 줄은 없다', (tester) async {
      await showIt(tester, info());

      expect(find.text('나중에'), findsOneWidget);
      expect(find.text(forcedLine), findsNothing);
    });

    testWidgets('스토어용 아이폰: 업데이트를 누르면 앱스토어 주소를 열고 안내 창은 닫힌다',
        (tester) async {
      final opened = await showIt(tester, info());

      await tester.tap(find.text('업데이트'));
      await tester.pumpAndSettle();

      expect(opened, [Uri.parse(appStoreUrl)]);
      expect(find.text(title), findsNothing);
    }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

    testWidgets('스토어용 아이폰: 주소가 없으면 앱스토어 안내를 보인다', (tester) async {
      final opened = await showIt(tester, info(iosUrl: null));

      await tester.tap(find.text('업데이트'));
      await tester.pumpAndSettle();

      expect(opened, isEmpty);
      expect(find.text('앱스토어에서 낚스타를 업데이트해 주세요.'), findsOneWidget);
      expect(find.text(title), findsOneWidget);
    }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

    testWidgets('스토어용 안드로이드: 설치 파일 주소가 있어도 플레이 스토어를 연다',
        (tester) async {
      final opened =
          await showIt(tester, info(apkUrl: 'https://x.invalid/a.apk'));

      await tester.tap(find.text('업데이트'));
      await tester.pumpAndSettle();

      expect(opened, [Uri.parse(playUrl)]);
    }, variant: TargetPlatformVariant.only(TargetPlatform.android));

    testWidgets('강제 창은 스토어를 연 뒤에도 남는다', (tester) async {
      final opened = await showIt(tester, info(force: true));

      await tester.tap(find.text('업데이트'));
      await tester.pumpAndSettle();

      expect(opened, [Uri.parse(playUrl)]);
      expect(find.text(title), findsOneWidget);
    }, variant: TargetPlatformVariant.only(TargetPlatform.android));

    testWidgets('스토어를 못 열면 플레이 스토어 안내를 보인다', (tester) async {
      await showIt(tester, info(), launchOk: false);

      await tester.tap(find.text('업데이트'));
      await tester.pumpAndSettle();

      expect(find.text('플레이 스토어에서 낚스타를 업데이트해 주세요.'), findsOneWidget);
      expect(find.text(title), findsOneWidget);
    }, variant: TargetPlatformVariant.only(TargetPlatform.android));
  });
}
