import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'gemini.dart';
import 'models.dart';
import 'notifications.dart';
import 'screens.dart';
import 'store.dart';

class CheckinScreen extends StatefulWidget {
  const CheckinScreen({super.key});
  @override
  State<CheckinScreen> createState() => _CheckinState();
}

class _CheckinState extends State<CheckinScreen> {
  String? advice;
  bool busy = false;

  List<Task> _pending() {
    final n = DateTime.now();
    final tm = DateTime(n.year, n.month, n.day + 1);
    final l = store.tasks.where((t) => !t.done && (t.due == null || t.due!.isBefore(tm))).toList();
    l.sort((a, b) => b.priority.compareTo(a.priority));
    return l;
  }

  Future<void> _advice() async {
    setState(() => busy = true);
    try {
      final r = await Gemini().advice();
      if (mounted) setState(() => advice = r);
    } catch (e) {
      if (mounted) setState(() => advice = '⚠️ $e');
    }
    if (mounted) setState(() => busy = false);
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: store,
        builder: (context, _) {
          final l = _pending();
          return Scaffold(
            appBar: AppBar(title: const Text('Task check-in')),
            body: ListView(padding: const EdgeInsets.all(16), children: [
              Text(
                l.isEmpty ? 'Shabash! Aaj ke tamam tasks mukammal hain. 🎉' : 'Kya ye tasks mukammal hue? (${l.length})',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 12),
              for (final t in l)
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Row(children: [
                        Icon(Icons.flag, color: priColors[t.priority], size: 18),
                        const SizedBox(width: 6),
                        Expanded(child: Text(t.title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold))),
                      ]),
                      if (t.due != null)
                        Text(fmtDue(t.due!), style: TextStyle(color: t.due!.isBefore(DateTime.now()) ? Colors.red : null)),
                      const SizedBox(height: 8),
                      Wrap(spacing: 8, children: [
                        FilledButton.icon(onPressed: () => store.complete(t), icon: const Icon(Icons.check), label: const Text('Ho gaya')),
                        OutlinedButton(onPressed: () => store.postpone(t), child: const Text('Kal par')),
                        TextButton(
                          onPressed: () {
                            Notif.snooze(t, 60);
                            snack(context, '1 ghanta baad yaad dilaunga.');
                          },
                          child: const Text('1 ghanta baad'),
                        ),
                      ]),
                    ]),
                  ),
                ),
              const SizedBox(height: 8),
              FilledButton.tonalIcon(
                onPressed: busy ? null : _advice,
                icon: const Icon(Icons.auto_awesome),
                label: Text(busy ? 'Soch raha hoon...' : 'Gemini se mashwara lo'),
              ),
              if (advice != null) Card(child: Padding(padding: const EdgeInsets.all(12), child: SelectableText(advice!))),
            ]),
          );
        },
      );
}

class _Msg {
  final bool me, err;
  final String text;
  _Msg(this.me, this.text, [this.err = false]);
}

class AiTab extends StatefulWidget {
  const AiTab({super.key});
  @override
  State<AiTab> createState() => _AiTabState();
}

class _AiTabState extends State<AiTab> {
  final msgs = <_Msg>[];
  final c = TextEditingController();
  final sc = ScrollController();
  bool busy = false;

  Future<void> send(String text) async {
    if (text.trim().isEmpty || busy) return;
    setState(() {
      msgs.add(_Msg(true, text.trim()));
      busy = true;
    });
    c.clear();
    try {
      final r = await Gemini().chat(msgs
          .where((m) => !m.err)
          .map((m) => {'role': m.me ? 'user' : 'model', 'parts': [{'text': m.text}]})
          .toList());
      msgs.add(_Msg(false, r));
    } catch (e) {
      msgs.add(_Msg(false, '⚠️ $e', true));
    }
    if (!mounted) return;
    setState(() => busy = false);
    await Future.delayed(const Duration(milliseconds: 100));
    if (sc.hasClients) sc.animateTo(sc.position.maxScrollExtent, duration: const Duration(milliseconds: 250), curve: Curves.easeOut);
  }

  @override
  Widget build(BuildContext context) {
    const quick = {
      'Aaj ka plan': 'Mere pending tasks ka aaj ka waqt-war plan banayein.',
      'Pehle kya karun?': 'Mujhe batayein pehle kaunsa task karun aur kyun.',
      'Hausla do': 'Mujhe kaam shuru karne ke liye chhota sa hausla dein.',
      'Hafte ka jaiza': 'Mere pending tasks dekh kar is hafte ka mukhtasar jaiza aur mashwara dein.',
      'Bojh kam karo': 'Kaun se tasks kal par ya hata diye jaayein taake bojh kam ho?',
    };
    return Column(children: [
      Padding(
        padding: const EdgeInsets.all(8),
        child: Wrap(spacing: 6, children: [for (final e in quick.entries) ActionChip(label: Text(e.key), onPressed: () => send(e.value))]),
      ),
      Expanded(
        child: msgs.isEmpty
            ? const Center(child: Padding(padding: EdgeInsets.all(24), child: Text('Apne tasks ke baare mein kuch bhi poochein. Gemini aap ke pending tasks dekh sakta hai.', textAlign: TextAlign.center)))
            : ListView.builder(
                controller: sc,
                padding: const EdgeInsets.all(12),
                itemCount: msgs.length + (busy ? 1 : 0),
                itemBuilder: (_, i) {
                  if (i == msgs.length) return const Padding(padding: EdgeInsets.all(8), child: Text('Soch raha hoon...'));
                  final m = msgs[i];
                  return Align(
                    alignment: m.me ? Alignment.centerRight : Alignment.centerLeft,
                    child: Container(
                      margin: const EdgeInsets.symmetric(vertical: 4),
                      padding: const EdgeInsets.all(10),
                      constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.85),
                      decoration: BoxDecoration(
                        color: m.me ? Theme.of(context).colorScheme.primaryContainer : Theme.of(context).colorScheme.surfaceContainerHighest,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: SelectableText(m.text),
                    ),
                  );
                },
              ),
      ),
      SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
          child: Row(children: [
            MicButton(onText: (t) => c.text = t),
            Expanded(child: TextField(controller: c, minLines: 1, maxLines: 4, decoration: const InputDecoration(hintText: 'Poochein...', border: OutlineInputBorder(), isDense: true), onSubmitted: send)),
            IconButton(icon: const Icon(Icons.send), onPressed: () => send(c.text)),
          ]),
        ),
      ),
    ]);
  }
}

class StatsTab extends StatelessWidget {
  const StatsTab({super.key});

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: store,
        builder: (context, _) {
          final now = DateTime.now();
          final days = List.generate(7, (i) => now.subtract(Duration(days: 6 - i)));
          final counts = days.map(store.doneOn).toList();
          final mx = counts.fold<int>(1, (a, b) => b > a ? b : a);
          final pending = store.tasks.where((t) => !t.done).toList();
          final overdue = pending.where((t) => t.due != null && t.due!.isBefore(now)).length;
          final byCat = <String, int>{};
          for (final t in pending) {
            byCat[t.category] = (byCat[t.category] ?? 0) + 1;
          }
          Widget box(String label, String v, IconData i) => Expanded(
                child: Card(child: Padding(padding: const EdgeInsets.all(12), child: Column(children: [Icon(i), const SizedBox(height: 4), Text(v, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold)), Text(label, textAlign: TextAlign.center, style: const TextStyle(fontSize: 12))]))),
              );
          return ListView(padding: const EdgeInsets.all(12), children: [
            Row(children: [
              box('Aaj mukammal', '${counts.last}', Icons.check_circle),
              box('Is hafte', '${counts.fold(0, (a, b) => a + b)}', Icons.calendar_view_week),
              box('Lagatar din', '${store.streak}', Icons.local_fire_department),
            ]),
            Row(children: [
              box('Baqi tasks', '${pending.length}', Icons.pending_actions),
              box('Late', '$overdue', Icons.warning_amber),
              box('Kul log', '${store.log.length}', Icons.emoji_events),
            ]),
            const SizedBox(height: 12),
            const Text('Pichhle 7 din', style: TextStyle(fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            SizedBox(
              height: 130,
              child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                for (var i = 0; i < 7; i++)
                  Expanded(
                    child: Column(mainAxisAlignment: MainAxisAlignment.end, children: [
                      Text('${counts[i]}'),
                      Container(height: 80 * counts[i] / mx + 2, margin: const EdgeInsets.symmetric(horizontal: 6), decoration: BoxDecoration(color: Theme.of(context).colorScheme.primary, borderRadius: BorderRadius.circular(4))),
                      Text(DateFormat('E').format(days[i]), style: const TextStyle(fontSize: 11)),
                    ]),
                  ),
              ]),
            ),
            if (byCat.isNotEmpty) ...[
              const SizedBox(height: 16),
              const Text('Baqi tasks category ke hisaab se', style: TextStyle(fontWeight: FontWeight.bold)),
              for (final e in byCat.entries) ListTile(dense: true, title: Text(e.key), trailing: Text('${e.value}')),
            ],
          ]);
        },
      );
}

Widget _dd<T>(String label, T value, List<T> items, void Function(T) on, [String Function(T)? name]) => ListTile(
      title: Text(label),
      trailing: DropdownButton<T>(
        value: value,
        items: items.map((e) => DropdownMenuItem(value: e, child: Text(name?.call(e) ?? '$e'))).toList(),
        onChanged: (v) {
          if (v != null) on(v);
        },
      ),
    );

class SettingsTab extends StatefulWidget {
  const SettingsTab({super.key});
  @override
  State<SettingsTab> createState() => _SettingsState();
}

class _SettingsState extends State<SettingsTab> {
  late final key = TextEditingController(text: store.apiKey);
  late final model = TextEditingController(text: store.model);
  bool hide = true;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: store,
        builder: (context, _) => ListView(padding: const EdgeInsets.only(bottom: 40), children: [
          const _Head('Check-in (app kab poochay)'),
          SwitchListTile(
            title: const Text('Roz check-in sawal'),
            subtitle: const Text('"Kya aap ne tasks mukammal kiye?"'),
            value: store.checkinOn,
            onChanged: (v) {
              store.checkinOn = v;
              store.saveSettings();
            },
          ),
          for (final t in store.checkinTimes)
            ListTile(
              leading: const Icon(Icons.alarm),
              title: Text(DateFormat('h:mm a').format(DateTime(2000, 1, 1, int.parse(t.split(':')[0]), int.parse(t.split(':')[1])))),
              trailing: IconButton(
                icon: const Icon(Icons.delete_outline),
                onPressed: () {
                  store.checkinTimes.remove(t);
                  store.saveSettings();
                },
              ),
            ),
          ListTile(
            leading: const Icon(Icons.add_alarm),
            title: const Text('Check-in ka waqt shamil karein'),
            onTap: () async {
              final tm = await showTimePicker(context: context, initialTime: const TimeOfDay(hour: 11, minute: 0));
              if (tm == null) return;
              final s = '${tm.hour.toString().padLeft(2, '0')}:${tm.minute.toString().padLeft(2, '0')}';
              if (!store.checkinTimes.contains(s) && store.checkinTimes.length < 10) {
                store.checkinTimes.add(s);
                store.saveSettings();
              }
            },
          ),
          _dd<int>('Task se pehle yaad dahani', store.remindBefore, [0, 5, 10, 15, 30, 60], (v) {
            store.remindBefore = v;
            store.saveSettings();
          }, (v) => v == 0 ? 'Band' : '$v minute'),
          const _Head('Gemini AI'),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
            child: TextField(
              controller: key,
              obscureText: hide,
              decoration: InputDecoration(labelText: 'Gemini API key', border: const OutlineInputBorder(), suffixIcon: IconButton(icon: Icon(hide ? Icons.visibility : Icons.visibility_off), onPressed: () => setState(() => hide = !hide))),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
            child: TextField(controller: model, decoration: const InputDecoration(labelText: 'Model (jaise gemini-2.5-flash)', border: OutlineInputBorder())),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(children: [
              FilledButton(
                onPressed: () async {
                  store.apiKey = key.text;
                  store.model = model.text;
                  await store.saveSettings();
                  if (context.mounted) snack(context, 'Mehfooz ho gaya.');
                },
                child: const Text('Mehfooz karein'),
              ),
              const SizedBox(width: 8),
              OutlinedButton(
                onPressed: () async {
                  store.apiKey = key.text;
                  store.model = model.text;
                  try {
                    final r = await Gemini().ask('Sirf ek jumle mein salaam karein.');
                    if (context.mounted) snack(context, '✅ $r');
                  } catch (e) {
                    if (context.mounted) snack(context, '$e');
                  }
                },
                child: const Text('Test'),
              ),
            ]),
          ),
          _dd<String>('AI ki zubaan', store.aiLang, ['Roman Urdu', 'Urdu', 'English'], (v) {
            store.aiLang = v;
            store.saveSettings();
          }),
          _dd<String>('Bolne ki zubaan (mic)', store.voiceLocale, ['ur_PK', 'en_US', 'en_GB', 'ar_SA'], (v) {
            store.voiceLocale = v;
            store.saveSettings();
          }),
          const _Head('Aam'),
          SwitchListTile(
            title: const Text('Dark mode'),
            value: store.dark,
            onChanged: (v) {
              store.dark = v;
              store.saveSettings();
            },
          ),
          ListTile(leading: const Icon(Icons.notifications_active), title: const Text('Test notification bhejein'), onTap: Notif.showNow),
          ListTile(
            leading: const Icon(Icons.upload),
            title: const Text('Backup copy karein (clipboard)'),
            onTap: () async {
              await Clipboard.setData(ClipboardData(text: store.exportJson()));
              if (context.mounted) snack(context, 'Backup clipboard mein copy ho gaya. Kisi note mein paste kar lein.');
            },
          ),
          ListTile(
            leading: const Icon(Icons.download),
            title: const Text('Backup wapas laayein (paste)'),
            onTap: () async {
              final c = TextEditingController();
              final ok = await showDialog<bool>(
                context: context,
                builder: (ctx) => AlertDialog(
                  title: const Text('Backup paste karein'),
                  content: TextField(controller: c, maxLines: 5),
                  actions: [TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')), FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Wapas laayein'))],
                ),
              );
              if (ok == true) {
                try {
                  await store.importJson(c.text);
                  if (context.mounted) snack(context, 'Backup wapas aa gaya.');
                } catch (_) {
                  if (context.mounted) snack(context, 'Backup durust nahi lagta.');
                }
              }
            },
          ),
          const Padding(
            padding: EdgeInsets.all(16),
            child: Text(
              'Tip: Reminders waqt par aane ke liye phone Settings > Apps > Task Buddy > Battery mein "Unrestricted" chunein aur Alarms & reminders ki ijazat dein.',
              style: TextStyle(fontSize: 12),
            ),
          ),
        ]),
      );
}

class _Head extends StatelessWidget {
  final String t;
  const _Head(this.t);
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 20, 16, 4),
        child: Text(t, style: TextStyle(fontWeight: FontWeight.bold, color: Theme.of(context).colorScheme.primary)),
      );
}
