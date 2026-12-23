import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/timezone.dart' as tz;
import 'package:fishing_competition/core/services/catch_camera_service.dart';
import 'package:fishing_competition/features/catch_box/data/catch_box_item.dart';
import 'package:fishing_competition/features/catch_box/data/league_end_reminder.dart';

final _end = DateTime(2026, 12, 14, 18);
final _now = DateTime(2026, 12, 14, 12);

CatchBoxItem _it(
  String id, {
  CatchKind kind = CatchKind.league,
  String? leagueId = 'l1',
  String? title = '백곡지 리그',
  DateTime? end,
  bool noEnd = false,
  CatchBoxStatus status = CatchBoxStatus.queued,
}) =>
    CatchBoxItem(
      id: id,
      userId: 'u1',
      kind: kind,
      leagueId: kind == CatchKind.league ? leagueId : null,
      leagueTitle: kind == CatchKind.league ? title : null,
      leagueEndTime:
          kind == CatchKind.league && !noEnd ? (end ?? _end) : null,
      photoFile: '$id.jpg',
      wallAtCaptureMs: 1,
      status: status,
    );

/// 예약·취소만 기록하는 가짜 플러그인.
class _Plugin extends Fake implements FlutterLocalNotificationsPlugin {
  int inits = 0;
  final scheduled = <int, ({String? title, String? body, tz.TZDateTime at})>{};
  final cancelled = <int>[];
  int scheduleCalls = 0;

  @override
  Future<bool?> initialize({
    required InitializationSettings settings,
    DidReceiveNotificationResponseCallback? onDidReceiveNotificationResponse,
    DidReceiveBackgroundNotificationResponseCallback?
        onDidReceiveBackgroundNotificationResponse,
  }) async {
    inits++;
    return true;
  }

  @override
  Future<void> zonedSchedule({
    required int id,
    required tz.TZDateTime scheduledDate,
    required NotificationDetails notificationDetails,
    required AndroidScheduleMode androidScheduleMode,
    String? title,
    String? body,
    String? payload,
    DateTimeComponents? matchDateTimeComponents,
  }) async {
    scheduleCalls++;
    expect(androidScheduleMode, AndroidScheduleMode.inexactAllowWhileIdle);
    expect(notificationDetails.android?.channelId, 'catch_box_reminder');
    expect(notificationDetails.android?.channelName, '조과 업로드 알림');
    scheduled[id] = (title: title, body: body, at: scheduledDate);
  }

  @override
  Future<void> cancel({required int id, String? tag}) async {
    cancelled.add(id);
    scheduled.remove(id);
  }
}

void main() {
  group('remindersFor', () {
    test('리그별로 못 올린 것(입력 전 포함)을 센다', () {
      final r = remindersFor([
        _it('a', status: CatchBoxStatus.draft),
        _it('b'),
        _it('c', status: CatchBoxStatus.failed),
        _it('d',
            leagueId: 'l2',
            title: '예당지 리그',
            end: _end.add(const Duration(hours: 1))),
      ], _now);

      expect(r, hasLength(2));
      final a = r.firstWhere((x) => x.leagueId == 'l1');
      expect(a.count, 3);
      expect(a.title, '백곡지 리그');
      expect(a.endTime, _end);
      expect(r.firstWhere((x) => x.leagueId == 'l2').count, 1);
    });

    test('거절된 것·개인 기록·종료 시각이 지난 리그는 뺀다', () {
      final r = remindersFor([
        _it('a', status: CatchBoxStatus.rejected),
        _it('b', kind: CatchKind.personal),
        _it('c', leagueId: 'l3', end: _now.subtract(const Duration(minutes: 1))),
        _it('d', leagueId: 'l4', end: _now),
      ], _now);

      expect(r, isEmpty);
    });

    test('종료 시각을 모르는 리그(되찾은 사진)는 뺀다', () {
      expect(remindersFor([_it('a', noEnd: true)], _now), isEmpty);
    });

    test('리그 이름을 모르면 "리그 조과"', () {
      expect(remindersFor([_it('a', title: null)], _now).single.title, '리그 조과');
    });
  });

  test('reminderNotificationId: 같은 리그면 같은 값, 다른 리그면 다른 값, 양수', () {
    const a = '3f2a1b4c-9d8e-4f00-a1b2-c3d4e5f60718';
    const b = '9a0b1c2d-3e4f-4a5b-8c6d-7e8f90a1b2c3';
    expect(reminderNotificationId(a), reminderNotificationId(a));
    expect(reminderNotificationId(a), isNot(reminderNotificationId(b)));
    expect(reminderNotificationId(a), 0x3f2a1b4);
    expect(reminderNotificationId(b), greaterThan(0));
    // UUID 가 아니어도(테스트 리그 등) 같은 값을 주고 양수다.
    expect(reminderNotificationId('l1'), reminderNotificationId('l1'));
    expect(reminderNotificationId('l1'), greaterThanOrEqualTo(0));
    expect(reminderNotificationId('l1'), isNot(reminderNotificationId('l2')));
  });

  test('reminderBody', () {
    expect(reminderBody(2),
        '올리지 못한 조과 2건이 있어요. 대회가 마감되기 전에 인터넷 되는 곳에서 낚스타를 열어주세요');
  });

  group('LeagueEndReminderScheduler', () {
    const l1 = '3f2a1b4c-9d8e-4f00-a1b2-c3d4e5f60718';
    const l2 = '9a0b1c2d-3e4f-4a5b-8c6d-7e8f90a1b2c3';
    final r1 = LeagueReminder(
        leagueId: l1, title: '백곡지 리그', endTime: _end, count: 2);
    final r2 = LeagueReminder(
        leagueId: l2, title: '예당지 리그', endTime: _end, count: 1);

    setUp(() => SharedPreferences.setMockInitialValues({}));

    test('종료 시각에 리그 이름과 건수로 예약하고, 목록에서 빠진 리그는 취소한다',
        () async {
      final plugin = _Plugin();
      final s = LeagueEndReminderScheduler(plugin: plugin, now: () => _now);

      await s.sync([r1, r2]);
      final id1 = reminderNotificationId(l1);
      final id2 = reminderNotificationId(l2);
      expect(plugin.scheduled.keys, unorderedEquals([id1, id2]));
      expect(plugin.scheduled[id1]!.title, '백곡지 리그');
      expect(plugin.scheduled[id1]!.body, reminderBody(2));
      expect(plugin.scheduled[id1]!.at.isAtSameMomentAs(_end), isTrue);

      await s.sync([r1]);
      expect(plugin.cancelled, [id2]);
      expect(plugin.scheduled.keys, [id1]);
      expect(plugin.inits, 1);
    });

    test('같은 목록이면 다시 예약하지 않는다', () async {
      final plugin = _Plugin();
      final s = LeagueEndReminderScheduler(plugin: plugin, now: () => _now);

      await s.sync([r1]);
      await s.sync([
        LeagueReminder(leagueId: l1, title: '백곡지 리그', endTime: _end, count: 2)
      ]);
      expect(plugin.scheduleCalls, 1);
    });

    test('앱을 다시 켠 뒤에도 지난번 예약을 기억해 취소한다', () async {
      final first = _Plugin();
      await LeagueEndReminderScheduler(plugin: first, now: () => _now).sync([r1, r2]);

      final second = _Plugin();
      await LeagueEndReminderScheduler(plugin: second, now: () => _now).sync(const []);
      expect(second.cancelled,
          unorderedEquals([reminderNotificationId(l1), reminderNotificationId(l2)]));
    });

    test('종료 시각이 지난 알림은 취소하지 않는다(이미 울린 알림을 알림창에서 지우지 않게)',
        () async {
      var clock = _end.subtract(const Duration(hours: 1));
      final plugin = _Plugin();
      final s = LeagueEndReminderScheduler(plugin: plugin, now: () => clock);
      await s.sync([r1, r2]);

      // 리그가 끝나 알림이 울렸다. 그 뒤 보관함이 바뀌어 다시 맞춘다.
      clock = _end.add(const Duration(minutes: 5));
      await s.sync(const []);
      expect(plugin.cancelled, isEmpty);

      // 끝나기 전에 다 올라가 빠진 리그는 취소한다.
      final later = LeagueReminder(
          leagueId: l2,
          title: '예당지 리그',
          endTime: _end.add(const Duration(hours: 2)),
          count: 1);
      await s.sync([later]);
      await s.sync(const []);
      expect(plugin.cancelled, [reminderNotificationId(l2)]);
    });
  });
}
