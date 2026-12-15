import 'dart:io';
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

Future<void> showUpdateDialog(
  BuildContext context,
  AppVersionInfo info,
  AppUpdateService service,
) {
  return showDialog(
    context: context,
    barrierDismissible: !info.forceUpdate,
    builder: (_) => _UpdateDialog(info: info, service: service),
  );
}

class _UpdateDialog extends StatefulWidget {
  const _UpdateDialog({required this.info, required this.service});
  final AppVersionInfo info;
  final AppUpdateService service;

  @override
  State<_UpdateDialog> createState() => _UpdateDialogState();
}

class _UpdateDialogState extends State<_UpdateDialog> {
  double? _progress;
  bool _downloading = false;
  String? _error;

  Future<void> _startUpdate() async {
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
              const SizedBox(height: 4),
              // 임시 디버그: 빌드 번호 확인용
              Text(
                '현재 build: ${widget.info.currentBuildNumber} → 신규 build: ${widget.info.buildNumber}',
                style: AppTextStyles.bodySm.copyWith(color: sub),
              ),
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
