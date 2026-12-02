import 'package:flutter/material.dart';
import 'models.dart';
import 'notifications.dart';
import 'screens.dart';
import 'screens2.dart';
import 'store.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await store.load();
  await Notif.init();
  await Notif.scheduleCheckins(store);
  for (final t in store.tasks) {
    await Notif.scheduleTask(t, store.remindBefore);
  }
  runApp(const TaskBuddy());
}

class TaskBuddy extends StatefulWidget {
  const TaskBuddy({super.key});
  @override
  State<TaskBuddy> createState() => _TaskBuddyState();
}

class _TaskBuddyState extends State<TaskBuddy> {
  @override
  void initState() {
    super.initState();
    Notif.onTap = _open;
    WidgetsBinding.instance.addPostFrameCallback((_) async => _open(await Notif.launchPayload()));
  }

  void _open(String? p) {
    final nav = Notif.navKey.currentState;
    if (p == null || nav == null) return;
    if (p == 'checkin') {
      nav.push(MaterialPageRoute(builder: (_) => const CheckinScreen()));
    } else if (p.startsWith('task:')) {
      final i = store.tasks.indexWhere((t) => t.id == p.substring(5));
      if (i >= 0) nav.push(MaterialPageRoute(builder: (_) => AddTaskScreen(task: store.tasks[i], existing: true)));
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
