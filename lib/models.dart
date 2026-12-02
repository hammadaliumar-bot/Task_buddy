class Sub {
  String text;
  bool done;
  Sub(this.text, [this.done = false]);
  Map<String, dynamic> toJson() => {'t': text, 'd': done};
  factory Sub.fromJson(Map j) => Sub('${j['t']}', j['d'] == true);
}

class Task {
  String id, title, notes, category, repeat;
  int priority, nid;
  DateTime? due, completedAt;
  DateTime created;
  bool done;
  List<Sub> subs;

  Task({
    String? id,
    required this.title,
    this.notes = '',
    this.category = 'Aam',
    this.priority = 1,
    this.due,
    this.repeat = 'none',
    this.done = false,
    DateTime? created,
    this.completedAt,
    List<Sub>? subs,
    int? nid,
  })  : id = id ?? DateTime.now().microsecondsSinceEpoch.toString(),
        created = created ?? DateTime.now(),
        subs = subs ?? [],
        nid = nid ?? (DateTime.now().microsecondsSinceEpoch % 700000000) + 1000;

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'notes': notes,
        'cat': category,
        'pri': priority,
        'due': due?.toIso8601String(),
        'rep': repeat,
        'done': done,
        'created': created.toIso8601String(),
        'comp': completedAt?.toIso8601String(),
        'subs': subs.map((e) => e.toJson()).toList(),
        'nid': nid,
      };

  factory Task.fromJson(Map j) => Task(
        id: j['id'],
        title: j['title'],
        notes: j['notes'] ?? '',
        category: j['cat'] ?? 'Aam',
        priority: j['pri'] ?? 1,
        due: j['due'] == null ? null : DateTime.parse(j['due']),
        repeat: j['rep'] ?? 'none',
        done: j['done'] == true,
        created: DateTime.parse(j['created']),
        completedAt: j['comp'] == null ? null : DateTime.parse(j['comp']),
        subs: ((j['subs'] ?? []) as List).map((e) => Sub.fromJson(e)).toList(),
        nid: j['nid'],
      );
}
