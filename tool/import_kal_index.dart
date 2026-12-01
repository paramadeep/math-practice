// Imports chapter lists from the kal-imbamaai corpus into
// assets/curriculum/boards/<board>.json.
//
//   dart run tool/import_kal_index.dart [path/to/kal-imbamaai]
//
// Source: <kal>/corpus/index/<grade>/maths/<medium>.json (one per book).
//   em, em-termN  -> Samacheer Kalvi (board "tn"), grades 1-10
//   obc-em        -> NIOS Open Basic Education: grade 3 = Level A,
//                    5 = Level B, 8 = Level C (a missing book is skipped)
// Only chapter lists are imported. Skills live in skills.json, keyed by
// chapter id, so re-importing never touches them. Chapter ids come from
// our own slug of the title, so they stay stable when kal re-slugs.
import 'dart:convert';
import 'dart:io';

const tnGrades = [1, 2, 3, 4, 5, 6, 7, 8, 9, 10];
const niosLevels = {3: 'A', 5: 'B', 8: 'C'};

void main(List<String> args) {
  final kal = args.isNotEmpty ? args.first : '../kal-imbamaai';
  final indexDir = Directory('$kal/corpus/index');
  if (!indexDir.existsSync()) {
    stderr.writeln('Not found: ${indexDir.path}');
    exit(1);
  }
  final tn = <Map<String, dynamic>>[];
  final nios = <Map<String, dynamic>>[];
  for (final grade in {...tnGrades, ...niosLevels.keys}.toList()..sort()) {
    final dir = Directory('${indexDir.path}/$grade/maths');
    if (!dir.existsSync()) continue;
    final files = dir.listSync().whereType<File>().where((f) => f.path.endsWith('.json')).toList()
      ..sort((a, b) => a.path.compareTo(b.path));
    final tnBooks = <Map<String, dynamic>>[];
    for (final f in files) {
      final medium = f.uri.pathSegments.last.replaceAll('.json', '');
      final data = jsonDecode(f.readAsStringSync()) as Map<String, dynamic>;
      final chapters = (data['chapters'] as List).cast<Map<String, dynamic>>();
      if (medium == 'obc-em') {
        final level = niosLevels[grade];
        if (level == null) continue;
        nios.add({
          'grade': grade,
          'label': 'Level $level (Class $grade level)',
          'books': [
            {
              'term': 0,
              'label': 'Full course',
              'chapters': [for (final c in chapters) _chapter('nios.${level.toLowerCase()}', c)],
            }
          ],
        });
        continue;
      }
      if (!tnGrades.contains(grade)) continue;
      final m = RegExp(r'^em(?:-term(\d))?$').firstMatch(medium);
      if (m == null) continue; // e.g. a second printing like em-term1-2025
      final term = int.parse(m.group(1) ?? '0');
      final prefix = term == 0 ? 'tn.g$grade' : 'tn.g$grade.t$term';
      tnBooks.add({
        'term': term,
        'label': term == 0 ? 'Full year' : 'Term ${const ['', 'I', 'II', 'III'][term]}',
        'chapters': [for (final c in chapters) _chapter(prefix, c)],
      });
    }
    if (tnBooks.isNotEmpty) {
      tnBooks.sort((a, b) => (a['term'] as int).compareTo(b['term'] as int));
      tn.add({'grade': grade, 'label': 'Grade $grade', 'books': tnBooks});
    }
  }
  final today = DateTime.now().toIso8601String().substring(0, 10);
  _write('tn', {
    'formatVersion': 1,
    'board': 'tn',
    'name': 'Samacheer Kalvi',
    'fullName': 'Tamil Nadu State Board (Samacheer Kalvi), English medium',
    'source': 'Chapter lists from the kal-imbamaai corpus (book tables of contents), imported $today.',
    'grades': tn,
  });
  _write('nios', {
    'formatVersion': 1,
    'board': 'nios',
    'name': 'NIOS',
    'fullName': 'National Institute of Open Schooling, Open Basic Education',
    'source': 'Chapter lists from the kal-imbamaai corpus (book tables of contents), imported $today.',
    'grades': nios,
  });
}

Map<String, dynamic> _chapter(String prefix, Map<String, dynamic> c) {
  final title = _title(c['title'] as String);
  return {'id': '$prefix.${_slug(title)}', 'number': c['number'], 'title': title};
}

const _small = {'and', 'of', 'the', 'to', 'in', 'on', 'a', 'an', 'its'};

/// "BILL, PROFIT AND LOSS" -> "Bill, Profit and Loss".
String _title(String raw) {
  final words = raw.trim().replaceAll(RegExp(r'\s+'), ' ').toLowerCase().split(' ');
  return [
    for (var i = 0; i < words.length; i++)
      i > 0 && _small.contains(words[i]) ? words[i] : (words[i].isEmpty ? '' : words[i][0].toUpperCase() + words[i].substring(1)),
  ].join(' ');
}

String _slug(String title) => title.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), '-').replaceAll(RegExp(r'^-|-$'), '');

void _write(String board, Map<String, dynamic> data) {
  final file = File('assets/curriculum/boards/$board.json');
  file.parent.createSync(recursive: true);
  file.writeAsStringSync('${const JsonEncoder.withIndent('  ').convert(data)}\n');
  final count = (data['grades'] as List).fold<int>(0, (n, g) => n + (g['books'] as List).fold<int>(0, (m, b) => m + (b['chapters'] as List).length));
  stdout.writeln('wrote ${file.path}: $count chapters');
}
