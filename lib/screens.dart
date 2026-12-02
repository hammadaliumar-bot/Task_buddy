import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:speech_to_text/speech_to_text.dart';
import 'gemini.dart';
import 'models.dart';
import 'screens2.dart';
import 'store.dart';

const priNames = ['Kam', 'Darmiyana', 'Zaroori'];
const priColors = [Colors.green, Colors.orange, Colors.red];
const repNames = {'none': 'Dohrana nahi', 'daily': 'Roz', 'weekly': 'Har hafta', 'monthly': 'Har mahina'};
const quickCats = ['Aam', 'Kaam', 'Ghar', 'Channel', 'Ibadat', 'Sehat', 'Padhai', 'Kharidari'];

String fmtDue(DateTime d) => DateFormat('d MMM, h:mm a').format(d);
void snack(BuildContext c, String m) => ScaffoldMessenger.of(c).showSnackBar(SnackBar(content: Text(m)));

class MicButton extends StatefulWidget {
  final void Function(String) onText;
  const MicButton({super.key, required this.onText});
  @override
  State<MicButton> createState() => _MicState();
}

class _MicState extends State<MicButton> {
  final _stt = SpeechToText();
  bool on = false;

  Future<void> _toggle() async {
    if (on) {
      await _stt.stop();
      setState(() => on = false);
      return;
    }
    final ok = await _stt.initialize(
      onError: (_) {
        if (mounted) setState(() => on = false);
      },
      onStatus: (s) {
        if ((s == 'done' || s == 'notListening') && mounted) setState(() => on = false);
      },
    );
    if (!ok) {
      if (mounted) snack(context, 'Mic ki ijazat ya speech service nahi mili.');
      return;
    }
    setState(() => on = true);
    _stt.listen(localeId: store.voiceLocale, onResult: (r) => widget.onText(r.recognizedWords));
  }

  @override
  Widget build(BuildContext context) => IconButton(
        icon: Icon(on ? Icons.stop_circle : Icons.mic, color: on ? Colors.red : null),
        tooltip: 'Bol kar likhein',
        onPressed: _toggle,
      );
}

Future<void> quickAi(BuildContext context) async {
  final c = TextEditingController();
  await showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    builder: (ctx) {
      var busy = false;
      return StatefulBuilder(
        builder: (ctx, set) => Padding(
          padding: EdgeInsets.fromLTRB(16, 16, 16, MediaQuery.of(ctx).viewInsets.bottom + 16),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('Bol kar ya likh kar batayein', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            const SizedBox(height: 4),
            const Text('Jaise: kal shaam 5 baje ammi ko call karna, zaroori'),
            const SizedBox(height: 12),
            Row(children: [
              Expanded(child: TextField(controller: c, minLines: 1, maxLines: 4, decoration: const InputDecoration(border: OutlineInputBorder()))),
              MicButton(onText: (t) => c.text = t),
            ]),
            const SizedBox(height: 12),
            FilledButton.icon(
              icon: const Icon(Icons.auto_awesome),
              label: Text(busy ? 'Soch raha hoon...' : 'Task banao'),
              onPressed: busy
                  ? null
                  : () async {
                      if (c.text.trim().isEmpty) return;
                      set(() => busy = true);
                      try {
                        final m = await Gemini().parseTask(c.text);
                        final t = taskFromMap(m);
                        if (ctx.mounted) Navigator.pop(ctx);
                        if (context.mounted) {
                          Navigator.push(context, MaterialPageRoute(builder: (_) => AddTaskScreen(task: t)));
                        }
                      } catch (e) {
                        set(() => busy = false);
                        if (ctx.mounted) snack(ctx, '$e');
                      }
                    },
            ),
          ]),
        ),
      );
    },
  );
}

class Home extends StatefulWidget {
  const Home({super.key});
  @override
  State<Home> createState() => _HomeState();
}

class _HomeState extends State<Home> {
  int tab = 0;
  static const titles = ['Mere Tasks', 'AI Mashwara', 'Karkardagi', 'Settings'];

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text(titles[tab]), actions: [
          IconButton(
            icon: const Icon(Icons.fact_check_outlined),
            tooltip: 'Check-in',
            onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const CheckinScreen())),
          ),
        ]),
        body: IndexedStack(index: tab, children: const [TasksTab(), AiTab(), StatsTab(), SettingsTab()]),
        floatingActionButton: tab != 0
            ? null
            : Column(mainAxisSize: MainAxisSize.min, children: [
                FloatingActionButton.small(heroTag: 'ai', onPressed: () => quickAi(context), child: const Icon(Icons.auto_awesome)),
                const SizedBox(height: 12),
                FloatingActionButton.extended(
                  heroTag: 'add',
                  icon: const Icon(Icons.add),
                  label: const Text('Naya task'),
                  onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const AddTaskScreen())),
                ),
              ]),
        bottomNavigationBar: NavigationBar(
          selectedIndex: tab,
          onDestinationSelected: (i) => setState(() => tab = i),
          destinations: const [
            NavigationDestination(icon: Icon(Icons.checklist), label: 'Tasks'),
            NavigationDestination(icon: Icon(Icons.auto_awesome), label: 'AI'),
            NavigationDestination(icon: Icon(Icons.bar_chart), label: 'Stats'),
            NavigationDestination(icon: Icon(Icons.settings), label: 'Settings'),
          ],
        ),
      );
}

class TasksTab extends StatefulWidget {
  const TasksTab({super.key});
  @override
  State<TasksTab> createState() => _TasksTabState();
}

class _TasksTabState extends State<TasksTab> {
  String filter = 'Aaj', q = '', cat = 'Sab';
  static const filters = ['Aaj', 'Aanay wale', 'Sab', 'Mukammal'];

  List<Task> _list() {
    final n = DateTime.now();
    final tomorrow = DateTime(n.year, n.month, n.day + 1);
    final l = store.tasks.where((t) {
      if (cat != 'Sab' && t.category != cat) return false;
      if (q.isNotEmpty && !'${t.title} ${t.notes} ${t.category}'.toLowerCase().contains(q.toLowerCase())) return false;
      switch (filter) {
        case 'Aaj':
          return !t.done && (t.due == null || t.due!.isBefore(tomorrow));
        case 'Aanay wale':
          return !t.done && t.due != null && !t.due!.isBefore(tomorrow);
        case 'Mukammal':
          return t.done;
        default:
          return true;
      }
    }).toList();
    l.sort((a, b) {
      if (a.done != b.done) return a.done ? 1 : -1;
      if (a.due == null && b.due != null) return 1;
      if (a.due != null && b.due == null) return -1;
      final c = (a.due ?? a.created).compareTo(b.due ?? b.created);
      return c != 0 ? c : b.priority.compareTo(a.priority);
    });
    return l;
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: store,
        builder: (context, _) {
          final l = _list();
          final cats = ['Sab', ...{...store.tasks.map((t) => t.category)}];
          return Column(children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
              child: TextField(
                decoration: const InputDecoration(prefixIcon: Icon(Icons.search), hintText: 'Task dhoondein', isDense: true, border: OutlineInputBorder()),
                onChanged: (v) => setState(() => q = v),
              ),
            ),
            SizedBox(
              height: 48,
              child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.symmetric(horizontal: 8), children: [
                for (final f in filters)
                  Padding(
                    padding: const EdgeInsets.all(4),
                    child: ChoiceChip(label: Text(f), selected: filter == f, onSelected: (_) => setState(() => filter = f)),
                  ),
              ]),
            ),
            if (cats.length > 2)
              SizedBox(
                height: 40,
                child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.symmetric(horizontal: 8), children: [
                  for (final c in cats)
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      child: FilterChip(label: Text(c), selected: cat == c, onSelected: (_) => setState(() => cat = c)),
                    ),
                ]),
              ),
            Expanded(
              child: l.isEmpty
                  ? const Center(child: Text('Is filter mein koi task nahi.'))
                  : ListView.builder(
                      padding: const EdgeInsets.only(bottom: 140),
                      itemCount: l.length,
                      itemBuilder: (_, i) => _tile(l[i]),
                    ),
            ),
          ]);
        },
      );

  Widget _tile(Task t) {
    final overdue = !t.done && t.due != null && t.due!.isBefore(DateTime.now());
    final subDone = t.subs.where((s) => s.done).length;
    return Dismissible(
      key: ValueKey(t.id),
      background: Container(color: Colors.red, alignment: Alignment.centerLeft, padding: const EdgeInsets.only(left: 20), child: const Icon(Icons.delete, color: Colors.white)),
      secondaryBackground: Container(color: Colors.red, alignment: Alignment.centerRight, padding: const EdgeInsets.only(right: 20), child: const Icon(Icons.delete, color: Colors.white)),
      onDismissed: (_) {
        store.delete(t);
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text('"${t.title}" hata diya'),
          action: SnackBarAction(label: 'Wapas', onPressed: () => store.upsert(t)),
        ));
      },
      child: ListTile(
        leading: Checkbox(value: t.done, onChanged: (_) => store.toggle(t)),
        title: Text(t.title, style: TextStyle(decoration: t.done ? TextDecoration.lineThrough : null)),
        subtitle: Text(
          [
            t.category,
            if (t.due != null) fmtDue(t.due!),
            if (t.subs.isNotEmpty) '$subDone/${t.subs.length} steps',
          ].join(' · '),
          style: TextStyle(color: overdue ? Colors.red : null),
        ),
        trailing: Row(mainAxisSize: MainAxisSize.min, children: [
          if (t.repeat != 'none') const Icon(Icons.repeat, size: 18),
          const SizedBox(width: 6),
          Icon(Icons.flag, color: priColors[t.priority]),
        ]),
        onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => AddTaskScreen(task: t, existing: true))),
      ),
    );
  }
}

class AddTaskScreen extends StatefulWidget {
  final Task? task;
  final bool existing;
  const AddTaskScreen({super.key, this.task, this.existing = false});
  @override
  State<AddTaskScreen> createState() => _AddState();
}

class _AddState extends State<AddTaskScreen> {
  late final Task t = widget.task == null ? Task(title: '') : Task.fromJson(widget.task!.toJson());
  late final title = TextEditingController(text: t.title);
  late final notes = TextEditingController(text: t.notes);
  late final cat = TextEditingController(text: t.category);
  final sub = TextEditingController();
  bool busy = false;

  Future<void> _pickDate() async {
    final d = await showDatePicker(
      context: context,
      initialDate: t.due ?? DateTime.now(),
      firstDate: DateTime(2020),
      lastDate: DateTime.now().add(const Duration(days: 3650)),
    );
    if (d == null) return;
    final old = t.due ?? DateTime(d.year, d.month, d.day, 9);
    setState(() => t.due = DateTime(d.year, d.month, d.day, old.hour, old.minute));
  }

  Future<void> _pickTime() async {
    final base = t.due ?? DateTime.now();
    final tm = await showTimePicker(context: context, initialTime: TimeOfDay.fromDateTime(base));
    if (tm == null) return;
    setState(() => t.due = DateTime(base.year, base.month, base.day, tm.hour, tm.minute));
  }

  Future<void> _ai() async {
    if (title.text.trim().isEmpty) {
      snack(context, 'Pehle task ka naam likhein.');
      return;
    }
    setState(() => busy = true);
    try {
      final l = await Gemini().breakdown(title.text, notes.text);
      if (mounted) setState(() => t.subs.addAll(l.map((e) => Sub(e))));
    } catch (e) {
      if (mounted) snack(context, '$e');
    }
    if (mounted) setState(() => busy = false);
  }

  Future<void> _save() async {
    if (title.text.trim().isEmpty) {
      snack(context, 'Task ka naam zaroori hai.');
      return;
    }
    t.title = title.text.trim();
    t.notes = notes.text.trim();
    t.category = cat.text.trim().isEmpty ? 'Aam' : cat.text.trim();
    await store.upsert(t);
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          title: Text(widget.existing ? 'Task tabdeel karein' : 'Naya task'),
          actions: [
            if (widget.existing)
              IconButton(
                icon: const Icon(Icons.delete_outline),
                onPressed: () async {
                  await store.delete(widget.task!);
                  if (context.mounted) Navigator.pop(context);
                },
              ),
            TextButton(onPressed: _save, child: const Text('Mehfooz karein')),
          ],
        ),
        body: ListView(padding: const EdgeInsets.all(16), children: [
          Row(children: [
            Expanded(child: TextField(controller: title, decoration: const InputDecoration(labelText: 'Task', border: OutlineInputBorder()))),
            MicButton(onText: (s) => title.text = s),
          ]),
          const SizedBox(height: 12),
          TextField(controller: notes, minLines: 2, maxLines: 5, decoration: const InputDecoration(labelText: 'Tafseel (optional)', border: OutlineInputBorder())),
          const SizedBox(height: 16),
          const Text('Ahmiyat'),
          const SizedBox(height: 6),
          SegmentedButton<int>(
            segments: [for (var i = 0; i < 3; i++) ButtonSegment(value: i, label: Text(priNames[i]), icon: Icon(Icons.flag, color: priColors[i]))],
            selected: {t.priority},
            onSelectionChanged: (s) => setState(() => t.priority = s.first),
          ),
          const SizedBox(height: 16),
          TextField(controller: cat, decoration: const InputDecoration(labelText: 'Category', border: OutlineInputBorder())),
          Wrap(spacing: 6, children: [for (final c in quickCats) ActionChip(label: Text(c), onPressed: () => setState(() => cat.text = c))]),
          const SizedBox(height: 12),
          Card(
            child: Column(children: [
              ListTile(
                leading: const Icon(Icons.event),
                title: Text(t.due == null ? 'Tareekh chunein' : DateFormat('EEE, d MMM y').format(t.due!)),
                trailing: t.due == null ? null : IconButton(icon: const Icon(Icons.clear), onPressed: () => setState(() => t.due = null)),
                onTap: _pickDate,
              ),
              ListTile(
                leading: const Icon(Icons.access_time),
                title: Text(t.due == null ? 'Waqt (pehle tareekh chunein)' : DateFormat('h:mm a').format(t.due!)),
                onTap: t.due == null ? null : _pickTime,
              ),
              ListTile(
                leading: const Icon(Icons.repeat),
                title: const Text('Dohrana'),
                trailing: DropdownButton<String>(
                  value: t.repeat,
                  items: repNames.entries.map((e) => DropdownMenuItem(value: e.key, child: Text(e.value))).toList(),
                  onChanged: (v) => setState(() => t.repeat = v ?? 'none'),
                ),
              ),
            ]),
          ),
          const SizedBox(height: 12),
          Row(children: [
            const Expanded(child: Text('Chhote steps', style: TextStyle(fontWeight: FontWeight.bold))),
            TextButton.icon(onPressed: busy ? null : _ai, icon: const Icon(Icons.auto_awesome), label: Text(busy ? 'Soch raha hoon...' : 'AI se steps')),
          ]),
          for (var i = 0; i < t.subs.length; i++)
            ListTile(
              dense: true,
              leading: Checkbox(value: t.subs[i].done, onChanged: (v) => setState(() => t.subs[i].done = v ?? false)),
              title: Text(t.subs[i].text),
              trailing: IconButton(icon: const Icon(Icons.close), onPressed: () => setState(() => t.subs.removeAt(i))),
            ),
          Row(children: [
            Expanded(child: TextField(controller: sub, decoration: const InputDecoration(hintText: 'Naya step', isDense: true))),
            IconButton(
              icon: const Icon(Icons.add),
              onPressed: () {
                if (sub.text.trim().isEmpty) return;
                setState(() => t.subs.add(Sub(sub.text.trim())));
                sub.clear();
              },
            ),
          ]),
          const SizedBox(height: 80),
        ]),
      );
}
