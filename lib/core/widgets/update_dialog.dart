import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';
import '../services/app_update_service.dart';
import '../theme/app_colors.dart';
import '../theme/app_radius.dart';
import '../theme/app_text_styles.dart';
import '../extensions/theme_extensions.dart';
import 'app_button.dart';
import 'app_svg.dart';
import '../utils/load_error_text.dart';

/// 스토어용 앱의 '업데이트' 가 열 주소. 없으면 null — 창이 스토어 안내 문구를 보인다.
/// 안드로이드는 패키지 이름으로 플레이 스토어 주소, 아이폰은 서버 표의 ios_url.
String? storeUpdateUrl({
  required bool isAndroid,
  required String packageName,
  String? iosUrl,
}) {
  if (isAndroid) {
    if (packageName.isEmpty) return null;
    return 'https://play.google.com/store/apps/details?id=$packageName';
  }
  final url = iosUrl?.trim();
  return (url == null || url.isEmpty) ? null : url;
}

Future<bool> _openExternal(Uri uri) =>
    launchUrl(uri, mode: LaunchMode.externalApplication);

/// [launcher] 는 시험용. 없으면 바깥 앱(스토어)으로 연다.
Future<void> showUpdateDialog(
  BuildContext context,
  AppVersionInfo info,
  AppUpdateService service, {
  Future<bool> Function(Uri uri)? launcher,
}) {
  return showDialog(
    context: context,
    barrierDismissible: !info.forceUpdate,
    builder: (_) => _UpdateDialog(
      info: info,
      service: service,
      launcher: launcher ?? _openExternal,
    ),
  );
}

class _UpdateDialog extends StatefulWidget {
  const _UpdateDialog({
    required this.info,
    required this.service,
    required this.launcher,
  });
  final AppVersionInfo info;
  final AppUpdateService service;
  final Future<bool> Function(Uri uri) launcher;

  @override
  State<_UpdateDialog> createState() => _UpdateDialogState();
}

class _UpdateDialogState extends State<_UpdateDialog> {
  double? _progress;
  bool _downloading = false;
  String? _error;

  // 2026-12-22 스토어용(1.0.9~): 설치는 스토어가 한다. 스토어 화면만 연다.
  // 안내 창은 연 뒤 닫혀 하던 일로 돌아가고, 강제 창은 업데이트 전까지 남는다.
  Future<void> _openStore() async {
    final isAndroid = defaultTargetPlatform == TargetPlatform.android;
    final url = storeUpdateUrl(
      isAndroid: isAndroid,
      packageName: widget.info.packageName,
      iosUrl: widget.info.iosUrl,
    );
    setState(() => _error = null);
    var opened = false;
    if (url != null) {
      try {
        opened = await widget.launcher(Uri.parse(url));
      } catch (_) {
        opened = false;
      }
    }
    if (!mounted) return;
    if (!opened) {
      setState(() => _error = isAndroid
          ? '플레이 스토어에서 낚스타를 업데이트해 주세요.'
          : '앱스토어에서 낚스타를 업데이트해 주세요.');
      return;
    }
    if (!widget.info.forceUpdate) Navigator.of(context).pop();
  }

  Future<void> _startUpdate() async {
    if (widget.info.storeBuild) return _openStore();
    if (Platform.isAndroid) {
      final url = widget.info.apkUrl;
      if (url == null) {
        setState(() => _error = 'APK 다운로드 URL이 없습니다.');
        return;
      }
      setState(() {
        _downloading = true;
        _error = null;
        _progress = 0;
      });
      try {
        await widget.service.downloadAndInstall(
          url,
          onProgress: (p) {
            if (mounted) setState(() => _progress = p);
          },
        );
        // 설치 시작 후 기존 앱 종료 → 설치 완료 후 새 버전으로 재시작됨
        SystemNavigator.pop();
      } catch (e) {
        if (mounted) {
          setState(() {
            _downloading = false;
            _error = e.toString().contains('install_permission_denied')
                ? '앱 설정 → "출처를 알 수 없는 앱" → 허용 후 다시 시도해 주세요.'
                : actionErrorText(e, failed: '업데이트를 내려받지 못했어요.');
          });
        }
      }
    } else {
      final url = widget.info.iosUrl;
      if (url == null) {
        setState(() => _error = 'iOS 업데이트 URL이 없습니다. 관리자에게 문의해 주세요.');
        return;
      }
      final uri = Uri.parse(url);
      if (await canLaunchUrl(uri)) {
        await launchUrl(uri, mode: LaunchMode.externalApplication);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = context.isDark;
    final bg = isDark ? AppColors.surface1 : Colors.white;
    final sub = isDark ? AppColors.textSecondary : AppColors.lightTextSub;
    final divider = isDark ? AppColors.surface3 : AppColors.lightDivider;
    const accent = AppColors.accent;

    return PopScope(
      canPop: !widget.info.forceUpdate && !_downloading,
      child: Dialog(
        backgroundColor: bg,
        shape: const RoundedRectangleBorder(borderRadius: AppRadius.brXl),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 28, 24, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 64,
                height: 64,
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.12),
                  borderRadius: AppRadius.brLg,
                ),
                padding: const EdgeInsets.all(12),
                child: AppSvg(
                  'assets/images/nak_logo.svg',
                  color: accent,
                ),
              ),
              const SizedBox(height: 16),
              Text(
                '새 버전 출시 🎉',
                // w800 은 토큰 상한(w700) 밖이다.
                style: AppTextStyles.h3.copyWith(fontWeight: FontWeight.w700),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 6),
              Text(
                'v${widget.info.version}',
                style: AppTextStyles.bodySm.copyWith(
                  color: accent,
                  fontWeight: FontWeight.w600,
                ),
              ),
              if (widget.info.forceUpdate) ...[
                const SizedBox(height: 10),
                Text(
                  '계속 쓰려면 업데이트가 필요해요.',
                  style: AppTextStyles.bodySm.copyWith(color: sub),
                  textAlign: TextAlign.center,
                ),
              ],
              if (_downloading) ...[
                const SizedBox(height: 16),
                ClipRRect(
                  // 바 높이가 6 이라 반경은 3 으로 깎여 보인다.
                  borderRadius: AppRadius.brXs,
                  child: LinearProgressIndicator(
                    value: _progress,
                    backgroundColor: divider,
                    valueColor:
                        const AlwaysStoppedAnimation<Color>(accent),
                    minHeight: 6,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  _progress != null
                      ? '다운로드 중... ${(_progress! * 100).toStringAsFixed(0)}%'
                      : '준비 중...',
                  style: AppTextStyles.bodySm.copyWith(color: sub),
                ),
              ],
              if (_error != null) ...[
                const SizedBox(height: 10),
                Text(
                  _error!,
                  style: AppTextStyles.bodySm
                      .copyWith(color: AppColors.danger),
                  textAlign: TextAlign.center,
                ),
              ],
              const SizedBox(height: 20),
              SizedBox(height: 1, child: ColoredBox(color: divider)),
              const SizedBox(height: 12),
              Row(
                children: [
                  if (!widget.info.forceUpdate && !_downloading) ...[
                    Expanded(
                      child: AppButton(
                        label: '나중에',
                        variant: AppButtonVariant.secondary,
                        size: AppButtonSize.md,
                        fullWidth: true,
                        onPressed: () => Navigator.of(context).pop(),
                      ),
                    ),
                    const SizedBox(width: 10),
                  ],
                  if (!_downloading)
                    Expanded(
                      child: AppButton(
                        label: '업데이트',
                        size: AppButtonSize.md,
                        fullWidth: true,
                        onPressed: _startUpdate,
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
