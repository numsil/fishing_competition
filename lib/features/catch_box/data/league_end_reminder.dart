import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import '../../../core/services/catch_camera_service.dart';
import 'catch_box_item.dart';

/// 리그 하나의 종료 알림: 그 리그에 아직 못 올린 조과가 [count] 건.
@immutable
class LeagueReminder {
  const LeagueReminder({
    required this.leagueId,
    required this.title,
    required this.endTime,
    required this.count,
  });

  final String leagueId;
  final String title;
  final DateTime endTime;
  final int count;

  @override
  bool operator ==(Object other) =>
      other is LeagueReminder &&
      other.leagueId == leagueId &&
      other.title == title &&
      other.endTime.isAtSameMomentAs(endTime) &&
      other.count == count;

  @override
  int get hashCode =>
      Object.hash(leagueId, title, endTime.millisecondsSinceEpoch, count);
}

/// 보관함에서 리그 종료 알림을 뽑는다 (스펙 §4 "리그 종료 시각").
///
/// 리그 항목 가운데 아직 올라가야 하는 것(입력 전 포함, 거절 제외)을 리그별로
/// 센다. 종료 시각이 지났거나 모르는 리그는 뺀다(예약할 수 없다).
List<LeagueReminder> remindersFor(List<CatchBoxItem> items, DateTime now) {
  final byLeague = <String, List<CatchBoxItem>>{};
  for (final i in items) {
    final id = i.leagueId;
    final end = i.leagueEndTime;
    if (i.kind != CatchKind.league || id == null || end == null) continue;
    if (!i.isPending || !end.isAfter(now)) continue;
    byLeague.putIfAbsent(id, () => []).add(i);
  }
  return [
    for (final e in byLeague.entries)
      LeagueReminder(
        leagueId: e.key,
        title: e.value.first.target.label,
        endTime: e.value.first.leagueEndTime!,
        count: e.value.length,
      ),
  ];
}

/// 리그마다 정해진 알림 번호. 앱을 다시 켜도 같아야 지난번 예약을 취소할 수
/// 있다. UUID 의 하이픈을 뺀 앞 7자리를 16진수로 읽는다(0 ~ 0x0FFFFFFF,
/// 32비트 양수). UUID 가 아니면 FNV-1a 로 같은 범위의 값을 만든다
/// (`String.hashCode` 는 실행마다 달라서 쓰지 않는다).
int reminderNotificationId(String leagueId) {
  final hex = leagueId.replaceAll('-', '');
  if (hex.length >= 7) {
    final v = int.tryParse(hex.substring(0, 7), radix: 16);
    if (v != null) return v;
  }
  var h = 0x811c9dc5;
  for (final c in leagueId.codeUnits) {
    h = ((h ^ c) * 0x01000193) & 0xFFFFFFFF;
  }
  return h & 0x0FFFFFFF;
}

/// 알림 본문 (스펙 §4).
///
/// 시각을 적지 않는다 — 이 알림은 끝나는 시각에 울리도록 폰에 미리 예약돼서,
/// 자동 종료 시각(서버가 정함)이 바뀌어도 고칠 수 없다 (2026-12-22).
String reminderBody(int count) =>
    '올리지 못한 조과 $count건이 있어요. 대회가 마감되기 전에 인터넷 되는 곳에서 낚스타를 열어주세요';

/// 리그 종료 시각에 폰 알림을 예약한다. 인터넷이 없어도 울린다.
///
/// 탭 콜백은 넘기지 않는다: 탭하면 앱이 열리고, 앱이 열리면 업로드가 돈다.
/// 플러그인은 push_service.dart 와 같은 싱글턴이지만 그쪽은 로컬 알림을
/// 띄우지 않으므로 여기서 다시 초기화해도 영향이 없다. 권한은 FCM 이 이미
/// 묻는다(iOS 는 여기서 묻지 않는다).
class LeagueEndReminderScheduler {
  LeagueEndReminderScheduler({
    FlutterLocalNotificationsPlugin? plugin,
    DateTime Function()? now,
  })  : _plugin = plugin ?? FlutterLocalNotificationsPlugin(),
        _now = now ?? DateTime.now;

  final FlutterLocalNotificationsPlugin _plugin;
  final DateTime Function() _now;

  static const _idsKey = 'catch_box.reminder_ids';

  static const _details = NotificationDetails(
    android: AndroidNotificationDetails(
      'catch_box_reminder',
      '조과 업로드 알림',
      channelDescription: '리그가 끝날 때 아직 못 올린 조과가 있으면 알려 줘요',
      importance: Importance.high,
      priority: Priority.high,
    ),
    iOS: DarwinNotificationDetails(),
  );

  Future<void>? _ready;
  Future<void> _tail = Future<void>.value();
  List<LeagueReminder>? _last;

  /// [reminders] 대로 예약하고, 지난번에 예약했지만 이번에 없는 알림은
  /// 취소한다. 같은 목록이면 아무것도 하지 않는다. 차례로 실행한다.
  Future<void> sync(List<LeagueReminder> reminders) {
    final next = _tail.then((_) => _sync(reminders));
    _tail = next.then<void>((_) {}, onError: (Object _) {});
    return next;
  }

  Future<void> _sync(List<LeagueReminder> reminders) async {
    if (_last != null && listEquals(_last, reminders)) return;
    try {
      await (_ready ??= _init());
      final prefs = await SharedPreferences.getInstance();
      // 지난번 예약: '알림 번호:종료 시각(ms)'.
      final before = <int, int>{};
      for (final s in prefs.getStringList(_idsKey) ?? const <String>[]) {
        final parts = s.split(':');
        final id = int.tryParse(parts.first);
        final end = parts.length > 1 ? int.tryParse(parts[1]) : null;
        if (id != null && end != null) before[id] = end;
      }
      final now = <int, int>{};
      for (final r in reminders) {
        final id = reminderNotificationId(r.leagueId);
        try {
          await _plugin.zonedSchedule(
            id: id,
            title: r.title,
            body: reminderBody(r.count),
            scheduledDate: tz.TZDateTime.from(r.endTime, tz.UTC),
            notificationDetails: _details,
            androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
          );
          now[id] = r.endTime.millisecondsSinceEpoch;
        } catch (e) {
          debugPrint('[LeagueReminder] 예약 실패 ${r.leagueId}: $e');
        }
      }
      final at = _now().millisecondsSinceEpoch;
      for (final e in before.entries) {
        if (now.containsKey(e.key)) continue;
        // 종료 시각이 지난 알림은 이미 울렸다. 취소하면 알림창에 떠 있는
        // 알림까지 지워지므로 그대로 둔다. 아직 안 울린 것만 취소한다
        // (끝나기 전에 다 올라간 리그).
        if (e.value <= at) continue;
        try {
          await _plugin.cancel(id: e.key);
        } catch (err) {
          debugPrint('[LeagueReminder] 취소 실패 ${e.key}: $err');
        }
      }
      await prefs.setStringList(
          _idsKey, [for (final e in now.entries) '${e.key}:${e.value}']);
      _last = List.of(reminders);
    } catch (e) {
      debugPrint('[LeagueReminder] 알림 동기화 실패: $e');
    }
  }

  Future<void> _init() async {
    tzdata.initializeTimeZones();
    await _plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
        iOS: DarwinInitializationSettings(
          requestAlertPermission: false,
          requestBadgePermission: false,
          requestSoundPermission: false,
        ),
      ),
    );
  }
}
