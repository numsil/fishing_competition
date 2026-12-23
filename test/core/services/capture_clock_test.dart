import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fishing_competition/core/services/capture_clock.dart';

class _BrokenClock implements MonotonicClock {
  @override
  Future<int> elapsedMs() async =>
      throw PlatformException(code: 'unavailable', message: 'channel down');
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('PlatformMonotonicClock 은 채널 값(ms)을 돌려준다', () async {
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(PlatformMonotonicClock.channel,
        (call) async => call.method == 'elapsedRealtimeMs' ? 123456 : null);
    addTearDown(() => messenger.setMockMethodCallHandler(
        PlatformMonotonicClock.channel, null));

    expect(await const PlatformMonotonicClock().elapsedMs(), 123456);
  });

  test('CaptureStamp.take 는 스톱워치를 못 읽어도 폰 시각으로 도장을 찍는다', () async {
    final stamp = await CaptureStamp.take(
      _BrokenClock(),
      wall: () => DateTime.fromMillisecondsSinceEpoch(1765700000000),
    );
    expect(stamp.monoMs, isNull);
    expect(stamp.wallMs, 1765700000000);
  });

  const w = 1765700000000;

  test('elapsedSince: 10분 뒤', () {
    expect(
      elapsedSince(const CaptureStamp(monoMs: 1000, wallMs: w),
          const CaptureStamp(monoMs: 601000, wallMs: w + 600000)),
      (monoMs: 600000, wallMs: 600000),
    );
  });

  test('elapsedSince: 재부팅으로 스톱워치가 줄어도 음수를 그대로 보낸다', () {
    // 서버가 음수를 '확인 안 됨'으로 판단한다. 앱이 고치면 안 된다.
    expect(
      elapsedSince(const CaptureStamp(monoMs: 900000, wallMs: w),
          const CaptureStamp(monoMs: 5000, wallMs: w + 60000)),
      (monoMs: -895000, wallMs: 60000),
    );
  });

  test('elapsedSince: 한쪽이 null 이면 monoMs null', () {
    expect(
      elapsedSince(const CaptureStamp(monoMs: null, wallMs: w),
          const CaptureStamp(monoMs: 5000, wallMs: w + 60000)),
      (monoMs: null, wallMs: 60000),
    );
    expect(
      elapsedSince(const CaptureStamp(monoMs: 5000, wallMs: w),
          const CaptureStamp(monoMs: null, wallMs: w + 60000)),
      (monoMs: null, wallMs: 60000),
    );
  });
}
