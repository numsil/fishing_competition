import 'dart:io';
import 'package:android_intent_plus/android_intent.dart';
import 'package:android_intent_plus/flag.dart';
import 'package:dio/dio.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:open_file/open_file.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:path_provider/path_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

part 'app_update_service.g.dart';

class AppVersionInfo {
  final String version;
  final int buildNumber;
  final int currentBuildNumber;
  final String? apkUrl;
  final String? iosUrl;
  final String? releaseNotes;
  final bool forceUpdate;

  /// 스토어(플레이·앱스토어)로 받은 앱인가. 그러면 '업데이트' 는 스토어 화면을 연다.
  final bool storeBuild;

  /// 이 앱의 패키지 이름. 안드로이드 플레이 스토어 주소에 쓴다.
  final String packageName;

  const AppVersionInfo({
    required this.version,
    required this.buildNumber,
    required this.currentBuildNumber,
    this.apkUrl,
    this.iosUrl,
    this.releaseNotes,
    this.forceUpdate = false,
    this.storeBuild = false,
    this.packageName = '',
  });
}

class AppUpdateService {
  final SupabaseClient _supabase;
  final String? _envOverride;
  final Future<Map<String, dynamic>?> Function(String env)? _fetchRowOverride;

  /// 확인 제한 시간. 인터넷이 없거나 느린 낚시터에서 시작이 막히지 않게,
  /// 넘기면 창 없이 지나간다.
  final Duration timeout;

  /// [env]·[fetchRow] 는 시험용. 없으면 .env 의 APP_ENV 와 서버 표를 쓴다.
  AppUpdateService(
    this._supabase, {
    String? env,
    Future<Map<String, dynamic>?> Function(String env)? fetchRow,
    this.timeout = const Duration(seconds: 3),
  })  : _envOverride = env,
        _fetchRowOverride = fetchRow;

  // .env의 APP_ENV 값에 따라 체크할 환경 결정
  // develop → development, staging → staging, main → production
  String get _env => _envOverride ?? dotenv.env['APP_ENV'] ?? 'production';

  Future<Map<String, dynamic>?> _fetchRow(String env) async {
    final override = _fetchRowOverride;
    if (override != null) return override(env);
    return await _supabase
        .from('app_versions')
        .select(
          'version, build_number, apk_url, ios_url, release_notes, force_update',
        )
        .eq('env', env)
        .maybeSingle();
  }

  Future<AppVersionInfo?> checkForUpdate() async {
    // 2026-12-22 스토어용(production)도 확인한다(1.0.9~). 설치는 스토어가 맡고,
    // 창의 '업데이트' 는 스토어 화면만 연다(플레이 정책: 앱이 스스로 설치하지 않음).
    // 시간 초과·통신 오류는 모두 창 없이 넘어간다.
    try {
      return await _check().timeout(timeout);
    } catch (_) {
      return null;
    }
  }

  Future<AppVersionInfo?> _check() async {
    final env = _env;
    final info = await PackageInfo.fromPlatform();
    final currentBuild = int.tryParse(info.buildNumber) ?? 0;

    final row = await _fetchRow(env);
    if (row == null) return null;

    final remoteBuild = (row['build_number'] as num?)?.toInt() ?? 0;
    if (remoteBuild <= currentBuild) return null;

    return AppVersionInfo(
      version: row['version'] as String? ?? '',
      buildNumber: remoteBuild,
      currentBuildNumber: currentBuild,
      apkUrl: row['apk_url'] as String?,
      iosUrl: row['ios_url'] as String?,
      releaseNotes: row['release_notes'] as String?,
      forceUpdate: row['force_update'] as bool? ?? false,
      storeBuild: env == 'production',
      packageName: info.packageName,
    );
  }

  Future<void> downloadAndInstall(
    String apkUrl, {
    void Function(double progress)? onProgress,
  }) async {
    if (Platform.isAndroid) {
      var status = await Permission.requestInstallPackages.status;
      if (!status.isGranted) {
        // 해당 앱의 "출처를 알 수 없는 앱" 설정 페이지로 직접 이동
        final info = await PackageInfo.fromPlatform();
        final intent = AndroidIntent(
          action: 'android.settings.MANAGE_UNKNOWN_APP_SOURCES',
          data: 'package:${info.packageName}',
          flags: <int>[Flag.FLAG_ACTIVITY_NEW_TASK],
        );
        await intent.launch();
        throw Exception('install_permission_denied');
      }
    }

    final dir = await getTemporaryDirectory();
    final savePath = '${dir.path}/nakstar_update.apk';

    await Dio().download(
      apkUrl,
      savePath,
      onReceiveProgress: (received, total) {
        if (total > 0) onProgress?.call(received / total);
      },
    );

    final result = await OpenFile.open(savePath);
    if (result.type != ResultType.done) {
      throw Exception('설치 실패: ${result.message}');
    }
  }
}

@riverpod
AppUpdateService appUpdateService(Ref ref) {
  return AppUpdateService(Supabase.instance.client);
}
