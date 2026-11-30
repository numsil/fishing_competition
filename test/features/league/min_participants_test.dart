import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:fishing_competition/features/league/data/league_repository.dart';

/// 혼자 하는 리그는 없다.
///
/// 개설할 때의 정원 하한이자, 대회를 시작할 수 있는 참가자 수 하한이다.
/// 앱과 서버가 **같은 숫자**를 봐야 한다 — 한쪽만 바꾸면 앱은 막는데
/// 서버는 통과시키거나(또는 그 반대) 눌러 놓고 오류를 보게 된다.
void main() {
  test('최소 인원은 2명', () {
    expect(kMinLeagueParticipants, 2);
  });

  test('서버 트리거도 같은 숫자를 쓴다', () {
    final sql = File(
      'supabase/migrations/20261201030000_min_participants_to_start.sql',
    ).readAsStringSync();

    final m = RegExp(r'min_required\s+CONSTANT\s+int\s*:=\s*(\d+)').firstMatch(sql);
    expect(m, isNotNull, reason: '트리거에서 하한 값을 찾지 못했다 — 이름이 바뀌었나?');
    expect(int.parse(m!.group(1)!), kMinLeagueParticipants);
  });

  test('트리거는 시작(in_progress)으로 넘어갈 때만 본다', () {
    final sql = File(
      'supabase/migrations/20261201030000_min_participants_to_start.sql',
    ).readAsStringSync();

    // 종료·취소, 자동 종료 cron 까지 막으면 리그를 끝낼 수 없게 된다.
    expect(sql.contains("NEW.status = 'in_progress'"), isTrue);
    expect(sql.contains("OLD.status IS DISTINCT FROM 'in_progress'"), isTrue);
  });

  test('승인된 참가자만 센다 — 신청만 한 사람은 빼고', () {
    final sql = File(
      'supabase/migrations/20261201030000_min_participants_to_start.sql',
    ).readAsStringSync();
    expect(sql.contains("status = 'approved'"), isTrue);
  });
}
