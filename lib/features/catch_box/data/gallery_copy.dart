import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:gal/gal.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/services/catch_camera_service.dart';
import '../../../core/watermark/catch_watermark.dart';
import '../../../core/watermark/watermark_spec.dart';
import 'catch_box_item.dart';
import 'catch_box_uploader.dart';
import 'catch_submit_repository.dart';

/// "갤러리에 사본 저장" 설정 (스펙 §6-1). 기본은 켜짐.
class GalleryCopySetting {
  const GalleryCopySetting();

  static const _key = 'catch_box.gallery_copy';

  Future<bool> isEnabled() async {
    try {
      return (await SharedPreferences.getInstance()).getBool(_key) ?? true;
    } catch (e) {
      debugPrint('[GalleryCopy] 설정 읽기 실패: $e');
      return true;
    }
  }

  Future<void> setEnabled(bool v) async {
    try {
      await (await SharedPreferences.getInstance()).setBool(_key, v);
    } catch (e) {
      debugPrint('[GalleryCopy] 설정 저장 실패: $e');
    }
  }
}

Future<bool> _galHasAccess() => Gal.hasAccess(toAlbum: false);
Future<bool> _galRequestAccess() => Gal.requestAccess(toAlbum: false);
Future<void> _galPutImage(String path) => Gal.putImage(path);

/// 올라간 조과 사진의 워터마크 사본을 갤러리에 저장한다.
///
/// 설정이 꺼져 있으면 아무것도 하지 않는다. 사진 권한이 없으면 한 번 묻고,
/// 거절하면 설정을 끈다(다음부터 묻지 않는다).
///
/// 인증 마크는 넣지 않는다 (스펙 §6-3). 사본은 올리는 순간 한 번 만들어져
/// 고칠 수 없는데, 개인 기록은 이때 늘 '인증 중'이고 리그 조과는 인증 뒤에도
/// 호스트가 보류할 수 있다.
class WatermarkGalleryCopier implements GalleryCopier {
  const WatermarkGalleryCopier({
    GalleryCopySetting setting = const GalleryCopySetting(),
    Future<bool> Function() hasAccess = _galHasAccess,
    Future<bool> Function() requestAccess = _galRequestAccess,
    Future<void> Function(String path) putImage = _galPutImage,
    Future<Uint8List> Function(Uint8List, WatermarkSpec) render =
        renderCatchWatermark,
    Duration renderTimeout = const Duration(seconds: 20),
  })  : _setting = setting,
        _renderTimeout = renderTimeout,
        _hasAccess = hasAccess,
        _requestAccess = requestAccess,
        _putImage = putImage,
        _render = render;

  final GalleryCopySetting _setting;
  final Future<bool> Function() _hasAccess;
  final Future<bool> Function() _requestAccess;
  final Future<void> Function(String path) _putImage;
  final Future<Uint8List> Function(Uint8List, WatermarkSpec) _render;
  final Duration _renderTimeout;

  @override
  Future<void> saveCopy(
      CatchBoxItem item, File photo, SubmitAccepted accepted) async {
    if (!await _setting.isEnabled()) return;
    if (!await _hasAccess() && !await _requestAccess()) {
      await _setting.setEnabled(false);
      return;
    }
    final target = item.target;
    final spec = watermarkSpecFor(
      length: item.length,
      weight: item.weight,
      weightRule: target.isWeightRule,
      capturedAt: accepted.capturedAt,
      createdAt: accepted.capturedAt,
      leagueTitle: item.kind == CatchKind.league ? target.label : null,
    );
    // 업로드 차례 안에서 그린다. 끝나지 않으면(예: 앱이 뒤로 가 그래픽을
    // 못 쓰는 순간) 기다리지 않는다 — 뒤의 조과가 올라가지 못하게 된다.
    final bytes = await _render(await photo.readAsBytes(), spec)
        .timeout(_renderTimeout);
    final dir = await Directory.systemTemp.createTemp('nakstar_copy');
    try {
      final file = File('${dir.path}/${item.id}.jpg');
      await file.writeAsBytes(bytes, flush: true);
      await _putImage(file.path);
    } finally {
      try {
        await dir.delete(recursive: true);
      } catch (_) {}
    }
  }
}
