import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:intl/intl.dart';
import 'models.dart';
import 'store.dart';

Task taskFromMap(Map m) => Task(
      title: '${m['title'] ?? ''}',
      notes: '${m['notes'] ?? ''}',
      category: '${m['category'] ?? 'Aam'}',
      priority: ((m['priority'] ?? 1) as num).clamp(0, 2).toInt(),
      due: m['due'] == null ? null : DateTime.tryParse('${m['due']}'),
      repeat: ['none', 'daily', 'weekly', 'monthly'].contains(m['repeat']) ? m['repeat'] : 'none',
      subs: ((m['subtasks'] ?? []) as List).map((e) => Sub('$e')).toList(),
    );

class Gemini {
  String get _now => DateFormat('EEEE, d MMMM y, h:mm a').format(DateTime.now());

  Future<String> _call(List<Map<String, dynamic>> contents, {String? system, bool json = false}) async {
    if (store.apiKey.isEmpty) throw 'Pehle Settings mein Gemini API key daalein.';
    final res = await http
        .post(
          Uri.parse('https://generativelanguage.googleapis.com/v1beta/models/${store.model}:generateContent'),
          headers: {'Content-Type': 'application/json', 'x-goog-api-key': store.apiKey},
          body: jsonEncode({
            'contents': contents,
            if (system != null) 'systemInstruction': {'parts': [{'text': system}]},
            if (json) 'generationConfig': {'responseMimeType': 'application/json'},
          }),
        )
        .timeout(const Duration(seconds: 60));
    if (res.statusCode != 200) {
      final b = utf8.decode(res.bodyBytes);
      throw 'Gemini error ${res.statusCode}: ${b.length > 220 ? b.substring(0, 220) : b}';
    }
    final j = jsonDecode(utf8.decode(res.bodyBytes));
    final parts = j['candidates']?[0]?['content']?['parts'] as List?;
    if (parts == null || parts.isEmpty) throw 'Gemini ne khali jawab diya. Dobara koshish karein.';
    return parts.map((p) => p['text'] ?? '').join();
  }

  String get _sys => 'Aap ek dostana, samajhdar personal task assistant hain. Jawab ${store.aiLang} mein dein, mukhtasar aur amali. '
      'Abhi ka waqt: $_now.\nUser ke pending tasks:\n${store.summary()}';

  Future<String> chat(List<Map<String, dynamic>> history) => _call(history, system: _sys);

  Future<String> ask(String prompt) => _call([
        {'role': 'user', 'parts': [{'text': prompt}]}
      ], system: _sys);

  Future<String> advice() => ask(
      'Mere pending tasks dekh kar batayein: pehle kaunsa karun, kaunsa kal par daal doon, aur har zaroori task ke baare mein poochein ke kya wo mukammal hua. Aakhir mein ek chhota hausla afzai jumla.');

  Future<Map> parseTask(String text) async {
    final r = await _call([
      {
        'role': 'user',
        'parts': [
          {
            'text': 'Abhi ka waqt: $_now. User ka jumla: "$text"\n'
                'Is se task nikaalein aur sirf JSON dein: {"title":string,"notes":string,"priority":0|1|2 (2=zaroori),'
                '"due":"YYYY-MM-DDTHH:mm" ya null,"repeat":"none"|"daily"|"weekly"|"monthly","category":string,"subtasks":[string]}. '
                'Title chhota aur saaf ho, usi zubaan mein jo user ne boli.'
          }
        ]
      }
    ], json: true);
    return jsonDecode(r) as Map;
  }

  Future<List<String>> breakdown(String title, String notes) async {
    final r = await _call([
      {
        'role': 'user',
        'parts': [
          {'text': 'Task: "$title". Tafseel: "$notes". Isay 3 se 7 chhote, amali steps mein todein. Sirf JSON array of strings dein, ${store.aiLang} mein.'}
        ]
      }
    ], json: true);
    return (jsonDecode(r) as List).map((e) => '$e').toList();
  }
}
