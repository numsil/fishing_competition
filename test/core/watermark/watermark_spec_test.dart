import 'package:flutter_test/flutter_test.dart';
import 'package:fishing_competition/core/watermark/watermark_spec.dart';

final _captured = DateTime(2026, 12, 14, 6, 32);
final _created = DateTime(2026, 12, 14, 9, 5);

void main() {
  test('확인된 리그 조과', () {
    final s = watermarkSpecFor(
      length: 48.5,
      weightRule: false,
      captureVerified: true,
      capturedAt: _captured,
      createdAt: _created,
      leagueTitle: 'T백곡지',
    );
    expect(s.number, '48.5');
    expect(s.unit, 'cm');
    expect(s.verified, isTrue);
    expect(s.meta, 'T백곡지 · 2026.12.14 06:32');
  });

  test('확인 안 됨 → 인증 표시 없음, 촬영 시각은 폰 기록', () {
    final s = watermarkSpecFor(
      length: 30,
      weightRule: false,
      captureVerified: false,
      capturedAt: _captured,
      createdAt: _created,
      leagueTitle: 'T백곡지',
    );
    expect(s.verified, isFalse);
    expect(s.meta, 'T백곡지 · 2026.12.14 06:32');
  });

  test('예전 글 → 인증 표시 없음, 등록 시각', () {
    final s = watermarkSpecFor(
      length: 30,
      weightRule: false,
      createdAt: _created,
      leagueTitle: 'T백곡지',
    );
    expect(s.verified, isFalse);
    expect(s.meta, 'T백곡지 · 2026.12.14 09:05');
  });

  test('무게 리그 → g', () {
    final s = watermarkSpecFor(
      length: 40,
      weight: 1250,
      weightRule: true,
      captureVerified: true,
      capturedAt: _captured,
      createdAt: _created,
      leagueTitle: '무게전',
    );
    expect(s.number, '1250');
    expect(s.unit, 'g');
  });

  test('개인 기록 → "개인 기록 · …", 길이 없으면 숫자 없음', () {
    final s = watermarkSpecFor(
      weightRule: false,
      captureVerified: true,
      capturedAt: _captured,
      createdAt: _created,
    );
    expect(s.number, isNull);
    expect(s.unit, isNull);
    expect(s.meta, '개인 기록 · 2026.12.14 06:32');
  });

  test('48.0 → "48"', () {
    final s = watermarkSpecFor(
        length: 48.0, weightRule: false, createdAt: _created);
    expect(s.number, '48');
  });

  test('UTC 로 받은 시각은 폰 시간대로 쓴다', () {
    final utc = _captured.toUtc();
    final s = watermarkSpecFor(
        weightRule: false, capturedAt: utc, createdAt: _created);
    expect(s.meta, '개인 기록 · 2026.12.14 06:32');
  });

  test('forWidth(1000): numberSize 80, logoWidth 170, padTop 80, padBottom 34',
      () {
    final l = WatermarkLayout.forWidth(1000);
    expect(l.numberSize, closeTo(80, 1e-9));
    expect(l.logoWidth, closeTo(170, 1e-9));
    expect(l.padTop, closeTo(80, 1e-9));
    expect(l.padBottom, closeTo(34, 1e-9));
    expect(l.logoHeight, closeTo(170 * 124.59 / 487.98, 1e-9));
    expect(l.urlGap, closeTo(8, 1e-9));
  });
}
