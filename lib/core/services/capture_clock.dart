import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// 폰 시계를 바꿔도 영향을 받지 않는 "켜진 뒤 흐른 시간" 스톱워치.
///
/// 화면이 꺼져 잠든 동안에도 흐르고, 재부팅하면 0 부터 다시 시작한다.
/// 촬영 순간과 업로드 순간의 차이만 서버에 보내면, 서버가 자기 시계에서
/// 그만큼 빼서 촬영 시각을 정한다 (스펙 §5-2).
abstract interface class MonotonicClock {
  Future<int> elapsedMs();
}

/// Android `SystemClock.elapsedRealtime()`,
/// iOS `clock_gettime_nsec_np(CLOCK_MONOTONIC)` (MainActivity.kt, AppDelegate.swift).
class PlatformMonotonicClock implements MonotonicClock {
  const PlatformMonotonicClock();

  static const channel = MethodChannel('nakstar/monotonic_clock');

  @override
  Future<int> elapsedMs() async {
    final ms = await channel.invokeMethod<int>('elapsedRealtimeMs');
    if (ms == null) throw StateError('elapsedRealtimeMs returned null');
    return ms;
  }
}

/// 한 순간의 도장: 스톱워치 값과 폰 시계 값.
@immutable
class CaptureStamp {
  const CaptureStamp({required this.monoMs, required this.wallMs});

  /// 스톱워치(ms). 읽지 못했으면 null 이고, 서버가 '확인 안 됨'으로 처리한다.
  final int? monoMs;

  /// 폰 시계 (epoch ms).
  final int wallMs;

  DateTime get deviceTime => DateTime.fromMillisecondsSinceEpoch(wallMs);

  /// 지금 도장을 찍는다. 스톱워치를 못 읽어도 예외를 내지 않는다 —
  /// 사진은 그대로 보관함에 들어가야 한다.
  static Future<CaptureStamp> take(
    MonotonicClock clock, {
    DateTime Function() wall = DateTime.now,
  }) async {
    int? mono;
    try {
      mono = await clock.elapsedMs();
    } catch (e) {
      debugPrint('[CaptureClock] 스톱워치 읽기 실패: $e');
    }
    return CaptureStamp(monoMs: mono, wallMs: wall().millisecondsSinceEpoch);
  }
}

/// [at] 에서 [now] 까지 흐른 시간. 재부팅으로 음수가 나와도 그대로 둔다
/// (서버가 판단한다). 한쪽 스톱워치라도 없으면 monoMs 는 null.
({int? monoMs, int wallMs}) elapsedSince(CaptureStamp at, CaptureStamp now) {
  final from = at.monoMs;
  final to = now.monoMs;
  return (
    monoMs: (from == null || to == null) ? null : to - from,
    wallMs: now.wallMs - at.wallMs,
  );
}
