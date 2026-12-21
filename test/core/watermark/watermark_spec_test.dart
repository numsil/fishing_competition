import 'package:flutter_test/flutter_test.dart';
import 'package:fishing_competition/core/watermark/watermark_spec.dart';

final _captured = DateTime(2026, 12, 14, 6, 32);
final _created = DateTime(2026, 12, 14, 9, 5);

void main() {
  test('인증 마크를 넣으라고 하면 넣는다 (리그 조과)', () {
    final s = watermarkSpecFor(
      length: 48.5,
      weightRule: false,
      verified: true,
      capturedAt: _captured,
      createdAt: _created,
      leagueTitle: 'T백곡지',
    );
    expect(s.number, '48.5');
    expect(s.unit, 'cm');
    expect(s.verified, isTrue);
    expect(s.meta, 'T백곡지 · 2026.12.14 06:32');
  });

  test('인증 마크는 기본으로 없다, 일시는 촬영 시각', () {
    final s = watermarkSpecFor(
      length: 30,
      weightRule: false,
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

  // 2026-12-21 사용자 결정: 잡은 사람의 고유 이름을 '@' 와 함께 넣는다.
  // 닉네임은 남과 겹칠 수 있어서 누가 잡았는지 확실히 못 보여 준다.
  test('고유 이름을 주면 "@고유 이름"으로 넣는다', () {
    final s = watermarkSpecFor(
        weightRule: false, createdAt: _created, userKey: '배스왕');
    expect(s.account, '@배스왕');
  });

  test('고유 이름이 없거나 비어 있으면 이름을 넣지 않는다', () {
    expect(watermarkSpecFor(weightRule: false, createdAt: _created).account,
        isNull);
    expect(
        watermarkSpecFor(weightRule: false, createdAt: _created, userKey: '')
            .account,
        isNull);
    expect(
        watermarkSpecFor(weightRule: false, createdAt: _created, userKey: '  ')
            .account,
        isNull);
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

  // 2026-12-15 사용자 결정: 앱에 '인증' 이 떠 있고, 결과가 더는 바뀌지
  // 않을 때만. 이미 앱 밖으로 나간 사진은 고칠 수 없다.
  group('사진 저장의 인증 마크', () {
    test('개인 기록: 심사 승인(앱에 "인증")일 때만', () {
      expect(personalRecordVerifiedMark(reviewStatus: 'approved'), isTrue);
      expect(personalRecordVerifiedMark(reviewStatus: 'pending'), isFalse);
      expect(personalRecordVerifiedMark(reviewStatus: 'rejected'), isFalse);
    });

    test('리그 조과: 승인 + 리그가 끝난 뒤에만', () {
      expect(
          leagueCatchVerifiedMark(
              reviewStatus: 'approved', leagueStatus: 'completed'),
          isTrue);
      // 진행 중에는 호스트가 보류할 수 있다.
      expect(
          leagueCatchVerifiedMark(
              reviewStatus: 'approved', leagueStatus: 'in_progress'),
          isFalse);
      expect(
          leagueCatchVerifiedMark(
              reviewStatus: 'held', leagueStatus: 'completed'),
          isFalse);
      // 취소된 리그는 붙이지 않는다.
      expect(
          leagueCatchVerifiedMark(
              reviewStatus: 'approved', leagueStatus: 'canceled'),
          isFalse);
    });
  });
}
