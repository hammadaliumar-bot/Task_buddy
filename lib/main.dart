import 'dart:async';
import 'package:flutter/material.dart';
import 'models.dart';
import 'notifications.dart';
import 'screens.dart';
import 'screens2.dart';
import 'store.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    await store.load().timeout(const Duration(seconds: 5));
  } catch (_) {}
  runApp(const TaskBuddy());
}

class TaskBuddy extends StatefulWidget {
  const TaskBuddy({super.key});
  @override
  State<TaskBuddy> createState() => _TaskBuddyState();
}

class _TaskBuddyState extends State<TaskBuddy> {
  bool _notifReady = false;

  @override
  void initState() {
    super.initState();
    Notif.onTap = _open;
    WidgetsBinding.instance.addPostFrameCallback((_) => _initAfterFirstFrame());
  }

  Future<void> _initAfterFirstFrame() async {
    try {
      await Notif.init().timeout(const Duration(seconds: 6));
      _notifReady = true;
      await Notif.scheduleCheckins(store).timeout(const Duration(seconds: 5));
      final tasksSnapshot = List<Task>.from(store.tasks);
      for (final t in tasksSnapshot) {
        await Notif.scheduleTask(t, store.remindBefore).timeout(const Duration(seconds: 3));
      }
    } catch (_) {}

    if (!_notifReady || !mounted) return;
    try {
      final payload = await Notif.launchPayload().timeout(const Duration(seconds: 3));
      if (mounted) _open(payload);
    } catch (_) {}
  }

  void _open(String? p) {
    final nav = Notif.navKey.currentState;
    if (p == null || nav == null) return;
    if (p == 'checkin') {
      nav.push(MaterialPageRoute(builder: (_) => const CheckinScreen()));
    } else if (p.startsWith('task:')) {
      final i = store.tasks.indexWhere((t) => t.id == p.substring(5));
      if (i >= 0) {
        nav.push(MaterialPageRoute(builder: (_) => AddTaskScreen(task: store.tasks[i], existing: true)));
      }
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: store,
        builder: (context, _) => MaterialApp(
          title: 'Task Buddy',
          navigatorKey: Notif.navKey,
          debugShowCheckedModeBanner: false,
          themeMode: store.dark ? ThemeMode.dark : ThemeMode.light,
          theme: ThemeData(colorSchemeSeed: Colors.teal, useMaterial3: true),
          darkTheme: ThemeData(colorSchemeSeed: Colors.teal, useMaterial3: true, brightness: Brightness.dark),
          home: const Home(),
        ),
      );
}
