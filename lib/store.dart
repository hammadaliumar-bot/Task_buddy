import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'models.dart';
import 'notifications.dart';

final store = Store();

class Store extends ChangeNotifier {
  late SharedPreferences sp;
  List<Task> tasks = [];
  List<String> log = []; // "ISO-date|category" per completion
  String apiKey = '', model = 'gemini-2.5-flash', aiLang = 'Roman Urdu', voiceLocale = 'ur_PK';
  bool checkinOn = true, dark = false;
  List<String> checkinTimes = ['11:00'];
  int remindBefore = 15;

  Future<void> load() async {
    sp = await SharedPreferences.getInstance();
    tasks = (jsonDecode(sp.getString('tasks') ?? '[]') as List).map((e) => Task.fromJson(e)).toList();
    log = sp.getStringList('log') ?? [];
    apiKey = sp.getString('key') ?? '';
    model = sp.getString('model') ?? model;
    aiLang = sp.getString('lang') ?? aiLang;
    voiceLocale = sp.getString('voice') ?? voiceLocale;
    checkinOn = sp.getBool('ckOn') ?? true;
    dark = sp.getBool('dark') ?? false;
    checkinTimes = sp.getStringList('ckTimes') ?? ['11:00'];
    remindBefore = sp.getInt('before') ?? 15;
  }

  Future<void> _save() async {
    await sp.setString('tasks', jsonEncode(tasks.map((e) => e.toJson()).toList()));
    await sp.setStringList('log', log);
  }

  Future<void> saveSettings() async {
    await sp.setString('key', apiKey.trim());
    await sp.setString('model', model.trim());
    await sp.setString('lang', aiLang);
    await sp.setString('voice', voiceLocale);
    await sp.setBool('ckOn', checkinOn);
    await sp.setBool('dark', dark);
    checkinTimes.sort();
    await sp.setStringList('ckTimes', checkinTimes);
    await sp.setInt('before', remindBefore);
    await Notif.scheduleCheckins(this);
    for (final t in tasks) {
      await Notif.scheduleTask(t, remindBefore);
    }
    notifyListeners();
  }

  Future<void> upsert(Task t) async {
    final i = tasks.indexWhere((e) => e.id == t.id);
    if (i >= 0) {
      tasks[i] = t;
    } else {
      tasks.add(t);
    }
    await Notif.scheduleTask(t, remindBefore);
    await _save();
    notifyListeners();
  }

  Future<void> delete(Task t) async {
    tasks.removeWhere((e) => e.id == t.id);
    await Notif.cancelTask(t);
    await _save();
    notifyListeners();
  }

  DateTime _step(DateTime d, String r) {
    if (r == 'weekly') return d.add(const Duration(days: 7));
    if (r == 'monthly') return DateTime(d.year, d.month + 1, d.day, d.hour, d.minute);
    return d.add(const Duration(days: 1));
  }

  Future<void> complete(Task t) async {
    log.add('${DateTime.now().toIso8601String()}|${t.category}');
    if (t.repeat != 'none' && t.due != null) {
      var n = _step(t.due!, t.repeat);
      var guard = 0;
      while (!n.isAfter(DateTime.now()) && guard++ < 1000) {
        n = _step(n, t.repeat);
      }
      t.due = n;
      for (final s in t.subs) {
        s.done = false;
      }
    } else {
      t.done = true;
      t.completedAt = DateTime.now();
    }
    await upsert(t);
  }

  Future<void> uncomplete(Task t) async {
    t.done = false;
    t.completedAt = null;
    await upsert(t);
  }

  Future<void> toggle(Task t) => t.done ? uncomplete(t) : complete(t);

  Future<void> postpone(Task t) async {
    final now = DateTime.now();
    if (t.due == null) {
      t.due = DateTime(now.year, now.month, now.day + 1, 9);
    } else if (t.due!.isBefore(now)) {
      t.due = DateTime(now.year, now.month, now.day + 1, t.due!.hour, t.due!.minute);
    } else {
      t.due = t.due!.add(const Duration(days: 1));
    }
    await upsert(t);
  }

  String _ds(DateTime d) => d.toIso8601String().substring(0, 10);
  int doneOn(DateTime d) => log.where((e) => e.substring(0, 10) == _ds(d)).length;

  int get streak {
    var d = DateTime.now();
    if (doneOn(d) == 0) d = d.subtract(const Duration(days: 1));
    var n = 0;
    while (doneOn(d) > 0 && n < 3650) {
      n++;
      d = d.subtract(const Duration(days: 1));
    }
    return n;
  }

  String summary() {
    final f = DateFormat('d MMM h:mm a');
    const p = ['kam', 'darmiyana', 'zaroori'];
    final l = tasks
        .where((t) => !t.done)
        .map((t) => '- ${t.title} [${p[t.priority]}] [${t.category}]${t.due == null ? '' : ' due ${f.format(t.due!)}'}')
        .join('\n');
    return l.isEmpty ? 'Koi pending task nahi.' : l;
  }

  String exportJson() => jsonEncode({'tasks': tasks.map((e) => e.toJson()).toList(), 'log': log});

  Future<void> importJson(String s) async {
    final m = jsonDecode(s);
    tasks = (m['tasks'] as List).map((e) => Task.fromJson(e)).toList();
    log = (m['log'] as List).map((e) => '$e').toList();
    await _save();
    await saveSettings();
  }
}
