import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:fishing_competition/features/catch_box/presentation/capture_location_prompt.dart';

/// 찍은 직후, 처음 한 번만 위치를 남길 허락을 묻는다(2026-12-25 결정).
///
/// 찍는 흐름은 원래 아무것도 묻지 않았다(12/20 '찍을 때 묻지 않기'). 그래서
/// 폰의 위치 허락은 개인 기록 입력 화면만 요청했고, 리그 조과만 찍는 사람은
/// 요청을 한 번도 못 봐서 찍은 곳이 늘 빠졌다(12/25 아이폰). 사진이 보관함에
/// 들어간 다음에 묻기 때문에 찍는 것은 늦어지지 않는다.
class _Prompts extends CaptureLocationPrompts {
  _Prompts({
    this.asked = false,
    this.agreed = false,
    this.consent = true,
    this.consentFails = false,
    this.perm = LocationPermission.denied,
  });

  bool asked;
  bool agreed;
  final bool consent;
  final bool consentFails;
  LocationPermission perm;
  final calls = <String>[];

  @override
  Future<bool> alreadyAsked(String userId) async => asked;

  @override
  Future<void> markAsked(String userId) async {
    calls.add('적어 둠');
    asked = true;
  }

  @override
  Future<bool> agreedOnDevice(String userId) async => agreed;

  @override
  Future<bool> askConsent(BuildContext context) async {
    calls.add('앱 동의 창');
    if (consentFails) throw Exception('인터넷 없음');
    agreed = consent;
    return consent;
  }

  @override
  Future<LocationPermission> checkPermission() async => perm;

  @override
  Future<LocationPermission> requestPermission() async {
    calls.add('폰 허락 요청');
    return perm = LocationPermission.whileInUse;
  }
}

void main() {
  Future<BuildContext> contextOf(WidgetTester tester) async {
    late BuildContext ctx;
    await tester.pumpWidget(MaterialApp(
      home: Builder(builder: (c) {
        ctx = c;
        return const SizedBox();
      }),
    ));
    return ctx;
  }

  testWidgets('동의도 허락도 없으면 앱 동의 창 다음에 폰 허락을 요청하고, 물었다고 적는다',
      (tester) async {
    final p = _Prompts();
    await askCaptureLocationOnce(await contextOf(tester), 'u1', prompts: p);
    expect(p.calls, ['앱 동의 창', '폰 허락 요청', '적어 둠']);
  });

  testWidgets('앱 동의는 있고 폰 허락만 아직이면 폰 허락만 요청한다', (tester) async {
    // 12/25 아이폰이 이 경우였다.
    final p = _Prompts(agreed: true);
    await askCaptureLocationOnce(await contextOf(tester), 'u1', prompts: p);
    expect(p.calls, ['폰 허락 요청', '적어 둠']);
  });

  testWidgets('한 번 물었으면 다시 묻지 않는다', (tester) async {
    final p = _Prompts(asked: true);
    await askCaptureLocationOnce(await contextOf(tester), 'u1', prompts: p);
    expect(p.calls, isEmpty);
  });

  testWidgets('동의와 허락이 이미 있으면 아무것도 묻지 않는다', (tester) async {
    final p = _Prompts(agreed: true, perm: LocationPermission.whileInUse);
    await askCaptureLocationOnce(await contextOf(tester), 'u1', prompts: p);
    expect(p.calls, isEmpty);
  });

  testWidgets('앱 동의를 거절하면 폰 허락은 요청하지 않고, 다시 묻지 않는다',
      (tester) async {
    final p = _Prompts(consent: false);
    await askCaptureLocationOnce(await contextOf(tester), 'u1', prompts: p);
    expect(p.calls, ['앱 동의 창', '적어 둠']);
  });

  testWidgets('앱 동의를 저장하지 못하면(인터넷 없음) 다음에 다시 묻는다', (tester) async {
    final p = _Prompts(consentFails: true);
    await askCaptureLocationOnce(await contextOf(tester), 'u1', prompts: p);
    expect(p.calls, ['앱 동의 창']);
    expect(p.asked, isFalse);
  });

  testWidgets('폰 허락을 이미 거절해 둔 상태면 요청하지 않는다', (tester) async {
    // 아이폰은 한 번 거절하면 앱이 다시 물을 수 없다. 설정에서만 바꾼다.
    final p = _Prompts(agreed: true, perm: LocationPermission.deniedForever);
    await askCaptureLocationOnce(await contextOf(tester), 'u1', prompts: p);
    expect(p.calls, ['적어 둠']);
  });

  test('물었다는 기록은 계정마다 폰에 남는다', () async {
    SharedPreferences.setMockInitialValues({});
    const p = CaptureLocationPrompts();
    expect(await p.alreadyAsked('u1'), isFalse);
    await p.markAsked('u1');
    expect(await p.alreadyAsked('u1'), isTrue);
    expect(await p.alreadyAsked('u2'), isFalse);
  });
}
