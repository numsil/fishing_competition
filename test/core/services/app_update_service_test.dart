import 'dart:async';

import 'package:fishing_competition/core/services/app_update_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

// 2026-12-22 스토어용 앱(1.0.9~)도 켤 때 새 버전을 확인한다.
// 서버 줄은 fetchRow 로 넣으므로 없는 주소의 클라이언트는 부르지 않는다.
void main() {
  final client = SupabaseClient('https://x.invalid', 'anon');
  const appStoreUrl =
      'https://apps.apple.com/kr/app/%EB%82%9A%EC%8A%A4%ED%83%80-nakstar/id6770762785';

  setUp(() {
    PackageInfo.setMockInitialValues(
      appName: '낚스타',
      packageName: 'com.glution.nakstar',
      version: '1.0.9',
      buildNumber: '63',
      buildSignature: '',
    );
  });

  Map<String, dynamic> row({
    int build = 64,
    bool force = false,
    String? iosUrl = appStoreUrl,
    String? apkUrl,
  }) =>
      {
        'version': '1.0.10',
        'build_number': build,
        'apk_url': apkUrl,
        'ios_url': iosUrl,
        'release_notes': null,
        'force_update': force,
      };

  test('스토어용도 서버 빌드가 더 크면 안내 정보를 준다', () async {
    String? askedEnv;
    final svc = AppUpdateService(
      client,
      env: 'production',
      fetchRow: (env) async {
        askedEnv = env;
        return row(build: 64, force: true);
      },
    );

    final info = await svc.checkForUpdate();

    expect(askedEnv, 'production');
    expect(info, isNotNull);
    expect(info!.version, '1.0.10');
    expect(info.buildNumber, 64);
    expect(info.currentBuildNumber, 63);
    expect(info.forceUpdate, isTrue);
    expect(info.storeBuild, isTrue);
    expect(info.packageName, 'com.glution.nakstar');
    expect(info.iosUrl, appStoreUrl);
  });

  test('서버 빌드가 같거나 작으면 창을 띄우지 않는다', () async {
    for (final b in [63, 49]) {
      final svc = AppUpdateService(
        client,
        env: 'production',
        fetchRow: (_) async => row(build: b),
      );
      expect(await svc.checkForUpdate(), isNull, reason: '서버 빌드 $b');
    }
  });

  test('서버에 그 환경 줄이 없으면 창을 띄우지 않는다', () async {
    final svc = AppUpdateService(
      client,
      env: 'production',
      fetchRow: (_) async => null,
    );
    expect(await svc.checkForUpdate(), isNull);
  });

  test('기본 제한 시간은 3초', () {
    expect(AppUpdateService(client).timeout, const Duration(seconds: 3));
  });

  test('제한 시간 안에 답이 없으면 창 없이 넘어간다 (인터넷 없는 낚시터)', () async {
    final never = Completer<Map<String, dynamic>?>();
    final svc = AppUpdateService(
      client,
      env: 'production',
      fetchRow: (_) => never.future,
      timeout: const Duration(milliseconds: 50),
    );

    final sw = Stopwatch()..start();
    expect(await svc.checkForUpdate(), isNull);
    expect(sw.elapsed, lessThan(const Duration(seconds: 2)));
  });

  test('서버 오류면 창 없이 넘어간다', () async {
    final svc = AppUpdateService(
      client,
      env: 'production',
      fetchRow: (_) async => throw Exception('network'),
    );
    expect(await svc.checkForUpdate(), isNull);
  });

  test('시험용 앱(staging)은 스토어용이 아니다 — 설치 파일 경로 그대로', () async {
    final svc = AppUpdateService(
      client,
      env: 'staging',
      fetchRow: (_) async => row(apkUrl: 'https://x.invalid/a.apk'),
    );

    final info = await svc.checkForUpdate();

    expect(info, isNotNull);
    expect(info!.storeBuild, isFalse);
    expect(info.apkUrl, 'https://x.invalid/a.apk');
  });
}
