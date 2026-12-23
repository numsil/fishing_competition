import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:gal/gal.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';

import 'capture_clock.dart';

/// 조과 촬영 + 안드로이드 사진 유실 복구.
///
/// 안드로이드는 카메라 앱이 떠 있는 동안 메모리가 부족하면 낙스타 앱을
/// 종료한다. 촬영 후 돌아오면 앱이 처음부터 켜지고 사진이 사라진다
/// (2026-11-28 백곡지 리그, 이규종). image_picker 는 그 사진을
/// `retrieveLostData()` 로 돌려주지만 "어디서 찍던 사진인지"는 모른다.
/// 그래서 카메라를 띄우기 직전에 촬영 목적을 파일로 적어두고, 앱이
/// 다시 켜지면 둘을 짝지어 원래 등록 화면을 다시 연다.
///
/// 부정행위 방지: `retrieveLostData()` 는 카메라/갤러리를 구분하지 않는다.
/// 남은 기록이 갤러리 사진과 짝지어지지 않도록 앱 시작 시 [recover] 가
/// 다른 어떤 피커보다 먼저, 기록 유무와 상관없이 유실 데이터를 꺼내
/// 비운다. 기록은 [maxAge] 가 지나면 무효다.
///
/// 글쓰기 카메라(2026-12-16): 열기 직전에 따로 표시를 남겨, 그 사이 앱이
/// 꺼져 되찾은 사진·동영상은 사진첩에 저장한다. 보관함에는 넣지 않는다 —
/// 그래서 갤러리 사진이 조과로 둔갑할 길은 여전히 없다.
enum CatchKind { league, personal }

@immutable
class PendingCapture {
  const PendingCapture({required this.kind, this.leagueId, required this.at});

  final CatchKind kind;
  final String? leagueId;
  final DateTime at;

  Map<String, dynamic> toJson() => {
        'kind': kind.name,
        'league_id': leagueId,
        'at': at.toUtc().toIso8601String(),
      };

  static PendingCapture? fromJson(Map<String, dynamic> json) {
    final kind = CatchKind.values.asNameMap()[json['kind']];
    final at = DateTime.tryParse(json['at'] as String? ?? '');
    if (kind == null || at == null) return null;
    final leagueId = json['league_id'] as String?;
    if (kind == CatchKind.league && (leagueId == null || leagueId.isEmpty)) {
      return null;
    }
    return PendingCapture(kind: kind, leagueId: leagueId, at: at);
  }
}

/// 앱이 꺼져 되찾은 사진·동영상 (안드로이드 image_picker 유실 데이터).
@immutable
class LostMedia {
  const LostMedia({required this.file, required this.isVideo});
  final File file;
  final bool isVideo;
}

/// 앱이 꺼졌다 켜질 때 되찾은 것. 조과 카메라 사진([RecoveredCapture])은
/// 보관함으로, 글쓰기 카메라 사진·동영상([RecoveredFeedMedia])은 사진첩으로.
sealed class LostRecovery {
  const LostRecovery();
}

/// 글쓰기 카메라에서 찍던 사진·동영상. 사진첩에 저장한다.
@immutable
class RecoveredFeedMedia extends LostRecovery {
  const RecoveredFeedMedia({required this.file, required this.isVideo});
  final File file;
  final bool isVideo;
}

/// 복구된 사진과 그 촬영 목적.
@immutable
class RecoveredCapture extends LostRecovery {
  const RecoveredCapture({
    required this.capture,
    required this.file,
    required this.stamp,
  });
  final PendingCapture capture;
  final File file;

  /// 복구한 순간의 도장. 실제 촬영보다 늦지만, 늦어지는 쪽이 안전하다.
  final CaptureStamp stamp;
}

/// 카메라로 찍은 사진과, 카메라가 파일을 돌려준 직후의 도장.
@immutable
class CapturedPhoto {
  const CapturedPhoto({required this.file, required this.stamp});
  final File file;
  final CaptureStamp stamp;
}

/// 촬영 기록을 앱 내부 파일 하나에 저장한다.
class PendingCaptureStore {
  PendingCaptureStore({Future<Directory> Function()? directory})
      : _directory = directory ?? getApplicationSupportDirectory;

  final Future<Directory> Function() _directory;

  Future<File> _file() async =>
      File('${(await _directory()).path}/pending_catch_capture.json');

  Future<void> write(PendingCapture capture) async {
    try {
      await (await _file()).writeAsString(jsonEncode(capture.toJson()));
    } catch (e) {
      // 기록 실패는 촬영을 막지 않는다. 복구만 못 할 뿐이다.
      debugPrint('[CatchCamera] 촬영 기록 저장 실패: $e');
    }
  }

  Future<PendingCapture?> read() async {
    try {
      final f = await _file();
      if (!await f.exists()) return null;
      final json = jsonDecode(await f.readAsString());
      if (json is! Map<String, dynamic>) return null;
      return PendingCapture.fromJson(json);
    } catch (e) {
      debugPrint('[CatchCamera] 촬영 기록 읽기 실패: $e');
      return null;
    }
  }

  Future<void> clear() async {
    try {
      final f = await _file();
      if (await f.exists()) await f.delete();
    } catch (e) {
      debugPrint('[CatchCamera] 촬영 기록 삭제 실패: $e');
    }
  }
}

/// 글쓰기 카메라를 연 시각을 앱 내부 파일 하나에 적어 둔다.
class FeedCameraMarker {
  FeedCameraMarker({Future<Directory> Function()? directory})
      : _directory = directory ?? getApplicationSupportDirectory;

  final Future<Directory> Function() _directory;

  Future<File> _file() async =>
      File('${(await _directory()).path}/pending_feed_camera.json');

  Future<void> write(DateTime at) async {
    try {
      await (await _file())
          .writeAsString(jsonEncode({'at': at.toUtc().toIso8601String()}));
    } catch (e) {
      // 표시 실패는 촬영을 막지 않는다. 되찾지만 못 할 뿐이다.
      debugPrint('[CatchCamera] 글쓰기 카메라 표시 저장 실패: $e');
    }
  }

  Future<DateTime?> read() async {
    try {
      final f = await _file();
      if (!await f.exists()) return null;
      final json = jsonDecode(await f.readAsString());
      if (json is! Map<String, dynamic>) return null;
      return DateTime.tryParse(json['at'] as String? ?? '');
    } catch (e) {
      debugPrint('[CatchCamera] 글쓰기 카메라 표시 읽기 실패: $e');
      return null;
    }
  }

  Future<void> clear() async {
    try {
      final f = await _file();
      if (await f.exists()) await f.delete();
    } catch (e) {
      debugPrint('[CatchCamera] 글쓰기 카메라 표시 삭제 실패: $e');
    }
  }
}

/// 되찾은 것이 글쓰기 카메라에서 찍던 것인지 가린다. 표시가 없거나
/// [maxAge] 보다 오래됐거나 미래 시각이면 null — 사진첩에서 고른 것일 수
/// 있다(그건 이미 사진첩에 있다).
RecoveredFeedMedia? matchLostFeedMedia({
  required DateTime? openedAt,
  required LostMedia? lost,
  required DateTime now,
  Duration maxAge = CatchCamera.maxAge,
}) {
  if (openedAt == null || lost == null) return null;
  final age = now.difference(openedAt);
  if (age.isNegative || age > maxAge) return null;
  return RecoveredFeedMedia(file: lost.file, isVideo: lost.isVideo);
}

/// 유실 사진과 촬영 기록을 짝짓는다. 둘 중 하나라도 없거나 기록이
/// [maxAge] 보다 오래됐으면 null.
RecoveredCapture? matchLostCapture({
  required PendingCapture? capture,
  required File? lostFile,
  required DateTime now,
  required CaptureStamp stamp,
  Duration maxAge = CatchCamera.maxAge,
}) {
  if (capture == null || lostFile == null) return null;
  final age = now.difference(capture.at);
  if (age.isNegative || age > maxAge) return null;
  return RecoveredCapture(capture: capture, file: lostFile, stamp: stamp);
}

class CatchCamera {
  CatchCamera._();

  static const Duration maxAge = Duration(minutes: 30);

  /// 촬영 기록 저장소. 테스트에서 바꿀 수 있다(파일 입출력 없이).
  @visibleForTesting
  static PendingCaptureStore store = PendingCaptureStore();

  /// 글쓰기 카메라 표시. 테스트에서 바꿀 수 있다.
  @visibleForTesting
  static FeedCameraMarker feedMarker = FeedCameraMarker();

  /// 유실 데이터 읽기(안드로이드만). 테스트에서 바꿀 수 있다.
  @visibleForTesting
  static Future<LostMedia?> Function() lostMediaReader = _readLostMedia;

  /// 사진첩에 넣기. 테스트에서 바꿀 수 있다.
  @visibleForTesting
  static Future<void> Function(RecoveredFeedMedia media) galleryWriter =
      _writeToGallery;

  static bool _recovered = false;

  /// 테스트용: 앱을 다시 켠 것처럼 [recover] 가 다시 돌게 한다.
  @visibleForTesting
  static void debugReset() => _recovered = false;

  /// 촬영 도장에 쓰는 스톱워치. 테스트에서 바꿀 수 있다.
  static MonotonicClock clock = const PlatformMonotonicClock();

  /// 조과 사진을 카메라로 찍는다. 취소하면 null.
  ///
  /// 업로드 때 어차피 1280 으로 줄이므로 처음부터 작게 받는다. 카메라에서
  /// 돌아온 뒤 처리할 메모리가 줄어 앱이 종료될 확률도 낮아진다.
  ///
  /// 카메라가 파일을 돌려준 **직후** 도장을 찍는다 (촬영 시각, 스펙 §5-2).
  static Future<CapturedPhoto?> takePhoto({
    required CatchKind kind,
    String? leagueId,
  }) async {
    assert(kind != CatchKind.league || leagueId != null);
    final picker = ImagePicker();
    // 이전에 남은 유실 데이터(다른 화면의 갤러리 선택일 수 있음)를 먼저
    // 비운다. 아래 대체 경로가 그걸 이번 촬영 사진으로 착각하면 안 된다.
    try {
      await _takeLostFile(picker);
    } catch (e) {
      debugPrint('[CatchCamera] 이전 유실 데이터 비우기 실패: $e');
    }
    await store.write(
      PendingCapture(kind: kind, leagueId: leagueId, at: DateTime.now()),
    );
    try {
      final picked = await picker.pickImage(
        source: ImageSource.camera,
        imageQuality: 85,
        maxWidth: 1280,
      );
      if (picked != null) {
        return CapturedPhoto(
          file: File(picked.path),
          stamp: await CaptureStamp.take(clock),
        );
      }
      // 앱은 살아 있지만 화면이 재생성되며 결과가 유실된 경우.
      // image_picker 가 결과를 보관해 뒀으면 여기서 꺼낸다.
      final lost = await _takeLostFile(picker);
      if (lost == null) return null;
      return CapturedPhoto(file: lost, stamp: await CaptureStamp.take(clock));
    } finally {
      await store.clear();
    }
  }

  /// 글쓰기 카메라(사진·동영상)를 연다. 열기 직전에 표시를 남기고, 돌아오면
  /// 지운다 — 그 사이 앱이 꺼지면 다음에 켤 때 [recover] 가 찍던 것을
  /// 사진첩에 저장한다 (안드로이드).
  static Future<T> openFeedCamera<T>(Future<T> Function() open) async {
    await feedMarker.write(DateTime.now());
    try {
      return await open();
    } finally {
      await feedMarker.clear();
    }
  }

  /// 되찾은 글쓰기 사진·동영상을 사진첩에 넣는다. 권한이 없으면 던진다.
  static Future<void> saveToGallery(RecoveredFeedMedia media) =>
      galleryWriter(media);

  /// 앱 시작 후 한 번만 호출한다. 다른 어떤 이미지 피커보다 먼저.
  ///
  /// 기록 유무와 상관없이 유실 데이터를 꺼내 비우고 기록·표시도 지운다.
  /// 조과 촬영 기록과 짝지어진 사진 → [RecoveredCapture](보관함),
  /// 글쓰기 카메라 표시가 있으면 → [RecoveredFeedMedia](사진첩),
  /// 둘 다 아니면 null(사진첩에서 고른 것 — 이미 사진첩에 있다).
  static Future<LostRecovery?> recover() async {
    if (_recovered) return null;
    _recovered = true;

    LostMedia? lost;
    try {
      lost = await lostMediaReader();
    } catch (e) {
      debugPrint('[CatchCamera] 유실 사진 복구 실패: $e');
    }
    final capture = await store.read();
    await store.clear();
    final feedOpenedAt = await feedMarker.read();
    await feedMarker.clear();
    final now = DateTime.now();
    final caught = matchLostCapture(
      capture: capture,
      // 조과는 사진만. 동영상은 조과로 쓰지 않는다.
      lostFile: lost != null && !lost.isVideo ? lost.file : null,
      now: now,
      // 복구한 순간을 촬영 순간으로 친다.
      stamp: await CaptureStamp.take(clock),
    );
    return caught ??
        matchLostFeedMedia(openedAt: feedOpenedAt, lost: lost, now: now);
  }

  static Future<LostMedia?> _readLostMedia() async {
    if (kIsWeb || !Platform.isAndroid) return null;
    final lost = await ImagePicker().retrieveLostData();
    if (lost.isEmpty) return null;
    if (lost.exception != null) {
      debugPrint('[CatchCamera] 유실 데이터 오류: ${lost.exception}');
    }
    final file = lost.file;
    if (file == null) return null;
    return LostMedia(
      file: File(file.path),
      isVideo: lost.type == RetrieveType.video,
    );
  }

  static Future<void> _writeToGallery(RecoveredFeedMedia media) async {
    if (!await Gal.hasAccess(toAlbum: false) &&
        !await Gal.requestAccess(toAlbum: false)) {
      throw StateError('사진첩 권한이 없어요');
    }
    if (media.isVideo) {
      await Gal.putVideo(media.file.path);
    } else {
      await Gal.putImage(media.file.path);
    }
  }

  static Future<File?> _takeLostFile(ImagePicker picker) async {
    if (kIsWeb || !Platform.isAndroid) return null;
    final lost = await picker.retrieveLostData();
    if (lost.isEmpty) return null;
    if (lost.exception != null) {
      debugPrint('[CatchCamera] 유실 데이터 오류: ${lost.exception}');
    }
    final file = lost.file;
    return file == null ? null : File(file.path);
  }
}
