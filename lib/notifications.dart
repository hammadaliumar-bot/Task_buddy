import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;
import 'models.dart';
import 'store.dart';

class Notif {
  static final _p = FlutterLocalNotificationsPlugin();
  static final navKey = GlobalKey<NavigatorState>();
  static void Function(String?)? onTap;

  static Future<void> init() async {
    tzdata.initializeTimeZones();
    try {
      tz.setLocalLocation(tz.getLocation(await FlutterTimezone.getLocalTimezone()));
    } catch (_) {
      tz.setLocalLocation(tz.getLocation('Asia/Karachi'));
    }
    await _p.initialize(
      const InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
      ),
      onDidReceiveNotificationResponse: (r) => onTap?.call(r.payload),
    );
    final a = _p.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
    await a?.requestNotificationsPermission();
  }

  static Future<bool> requestExactAlarmManually() async {
    final a = _p.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
    if (a == null) return false;
    final granted = await a.requestExactAlarmsPermission();
    return granted ?? false;
  }

  static Future<String?> launchPayload() async {
    final d = await _p.getNotificationAppLaunchDetails();
    return d?.didNotificationLaunchApp == true ? d!.notificationResponse?.payload : null;
  }

  static NotificationDetails _d(String ch, String name) => NotificationDetails(
        android: AndroidNotificationDetails(
          ch,
          name,
          importance: Importance.max,
          priority: Priority.high,
        ),
      );

  static Future<void> _zs(
    int id,
    String title,
    String body,
    tz.TZDateTime when,
    NotificationDetails d, {
    DateTimeComponents? match,
    String? payload,
  }) async {
    try {
      await _p.zonedSchedule(
        id,
        title,
        body,
        when,
        d,
        androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
        uiLocalNotificationDateInterpretation: UILocalNotificationDateInterpretation.absoluteTime,
        matchDateTimeComponents: match,
        payload: payload,
      );
    } catch (_) {
      try {
        await _p.zonedSchedule(
          id,
          title,
          body,
          when,
          d,
          androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
          uiLocalNotificationDateInterpretation: UILocalNotificationDateInterpretation.absoluteTime,
          matchDateTimeComponents: match,
          payload: payload,
        );
      } catch (_) {}
    }
  }

  static tz.TZDateTime _nextFuture(tz.TZDateTime d, String rep) {
    final now = tz.TZDateTime.now(tz.local);
    var n = d;
    var g = 0;
    while (!n.isAfter(now) && g++ < 1000) {
      if (rep == 'weekly') {
        n = n.add(const Duration(days: 7));
      } else if (rep == 'monthly') {
        n = tz.TZDateTime(tz.local, n.year, n.month + 1, n.day, n.hour, n.minute);
      } else {
        n = n.add(const Duration(days: 1));
      }
    }
    return n;
  }

  static Future<void> cancelTask(Task t) async {
    for (var i = 0; i < 3; i++) {
      await _p.cancel(t.nid * 3 + i);
    }
  }

  static Future<void> scheduleTask(Task t, int before) async {
    await cancelTask(t);
    if (t.done || t.due == null) return;
    final now = tz.TZDateTime.now(tz.local);
    var due = tz.TZDateTime.from(t.due!, tz.local);
    final match = {
      'daily': DateTimeComponents.time,
      'weekly': DateTimeComponents.dayOfWeekAndTime,
      'monthly': DateTimeComponents.dayOfMonthAndTime,
    }[t.repeat];
    if (match != null) due = _nextFuture(due, t.repeat);
    final d = _d('tasks', 'Task reminders');
    if (due.isAfter(now)) {
      await _zs(
        t.nid * 3,
        '⏰ ${t.title}',
        t.notes.isEmpty ? 'Ab is task ka waqt ho gaya hai.' : t.notes,
        due,
        d,
        match: match,
        payload: 'task:${t.id}',
      );
    }
    if (before > 0) {
      final pre = due.subtract(Duration(minutes: before));
      if (pre.isAfter(now)) {
        await _zs(
          t.nid * 3 + 1,
          'Jald: ${t.title}',
          '$before minute baad',
          pre,
          d,
          match: match,
          payload: 'task:${t.id}',
        );
      }
    }
  }

  static Future<void> snooze(Task t, int minutes) async {
    final when = tz.TZDateTime.now(tz.local).add(Duration(minutes: minutes));
    await _zs(
      t.nid * 3 + 2,
      '⏰ ${t.title}',
      'Yaad dahani (snooze)',
      when,
      _d('tasks', 'Task reminders'),
      payload: 'task:${t.id}',
    );
  }

  static Future<void> scheduleCheckins(Store s) async {
    for (var i = 10; i < 20; i++) {
      await _p.cancel(i);
    }
    if (!s.checkinOn) return;
    final now = tz.TZDateTime.now(tz.local);
    for (var i = 0; i < s.checkinTimes.length && i < 10; i++) {
      final parts = s.checkinTimes[i].split(':');
      var when = tz.TZDateTime(
        tz.local,
        now.year,
        now.month,
        now.day,
        int.parse(parts[0]),
        int.parse(parts[1]),
      );
      if (!when.isAfter(now)) when = when.add(const Duration(days: 1));
      await _zs(
        10 + i,
        'Task check-in',
        'Kya aap ne aaj ke tasks mukammal kiye? Tap karke batayein.',
        when,
        _d('checkin', 'Daily check-in'),
        match: DateTimeComponents.time,
        payload: 'checkin',
      );
    }
  }

  static Future<void> showNow() => _p.show(
        999,
        'Test notification',
        'Notifications theek kaam kar rahi hain.',
        _d('tasks', 'Task reminders'),
      );
}
