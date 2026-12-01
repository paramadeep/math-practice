import 'templates/template.dart';

/// The syllabus map: boards -> grades -> books (terms) -> chapters -> skills.
///
/// Two kinds of files feed it:
/// * `assets/curriculum/boards/<board>.json`: the chapter list of every book,
///   imported from the kal-imbamaai corpus (`tool/import_kal_index.dart`).
/// * `assets/curriculum/skills.json`: the skills we can practise, written by
///   hand, attached to chapters by chapter id.
class Curriculum {
  Curriculum._(this.boards, this.foundations, this.chapters, this.skills);

  /// Builds the map from parsed JSON. Throws [FormatException] on bad shape;
  /// use [validate] for the content rules.
  factory Curriculum.fromJson(List<Map<String, dynamic>> boardFiles, Map<String, dynamic> skillsFile) {
    final chapters = <String, Chapter>{};
    final boards = <Board>[];
    for (final b in boardFiles) {
      final boardId = b['board'] as String;
      final grades = <GradeBooks>[];
      for (final g in (b['grades'] as List).cast<Map<String, dynamic>>()) {
        final grade = g['grade'] as int;
        final books = <Book>[];
        for (final bk in (g['books'] as List).cast<Map<String, dynamic>>()) {
          final term = bk['term'] as int;
          final list = <Chapter>[];
          for (final c in (bk['chapters'] as List).cast<Map<String, dynamic>>()) {
            final ch = Chapter(
              id: c['id'] as String,
              number: c['number'] as int,
              title: c['title'] as String,
              board: boardId,
              grade: grade,
              term: term,
            );
            if (chapters.containsKey(ch.id)) throw FormatException('duplicate chapter id ${ch.id}');
            chapters[ch.id] = ch;
            list.add(ch);
          }
          books.add(Book(term: term, label: bk['label'] as String, chapters: list));
        }
        grades.add(GradeBooks(grade: grade, label: g['label'] as String, books: books));
      }
      boards.add(Board(
        id: boardId,
        name: b['name'] as String,
        fullName: b['fullName'] as String,
        source: b['source'] as String? ?? '',
        grades: grades,
      ));
    }

    final f = skillsFile['foundations'] as Map<String, dynamic>;
    final foundations = Chapter(id: f['id'] as String, number: 0, title: f['title'] as String, board: '*', grade: 0, term: 0);
    chapters[foundations.id] = foundations;

    final skills = <String, Skill>{};
    void addSkills(Chapter ch, List list) {
      for (final s in list.cast<Map<String, dynamic>>()) {
        final skill = Skill(
          id: s['id'] as String,
          chapter: ch,
          title: s['title'] as String,
          summary: s['summary'] as String? ?? '',
          section: s['section'] as String? ?? '',
          ref: s['ref'] as String? ?? '',
          targetLevel: s['targetLevel'] as int,
          maxLevel: s['maxLevel'] as int,
          prereqs: ((s['prereqs'] as List?) ?? const []).cast<String>(),
          templates: (s['templates'] as List).cast<String>(),
        );
        if (skills.containsKey(skill.id)) throw FormatException('duplicate skill id ${skill.id}');
        skills[skill.id] = skill;
        ch.skills.add(skill);
      }
    }

    addSkills(foundations, f['skills'] as List);
    final byChapter = (skillsFile['chapters'] as Map<String, dynamic>);
    for (final entry in byChapter.entries) {
      final ch = chapters[entry.key];
      if (ch == null) throw FormatException('skills.json names unknown chapter ${entry.key}');
      final e = entry.value as Map<String, dynamic>;
      ch.source = e['source'] as String? ?? '';
      addSkills(ch, e['skills'] as List);
    }
    return Curriculum._(boards, foundations, chapters, skills);
  }

  final List<Board> boards;

  /// Number facts: belongs to every board, always "taught".
  final Chapter foundations;
  final Map<String, Chapter> chapters;
  final Map<String, Skill> skills;

  Board board(String id) => boards.firstWhere((b) => b.id == id, orElse: () => boards.first);

  /// Skills that list [id] as a prerequisite.
  List<Skill> dependents(String id) => [for (final s in skills.values) if (s.prereqs.contains(id)) s];

  /// All skills that depend on [id], directly or not (each counted once).
  Set<String> descendants(String id) {
    final out = <String>{};
    final stack = [id];
    while (stack.isNotEmpty) {
      final cur = stack.removeLast();
      for (final s in skills.values) {
        if (s.prereqs.contains(cur) && out.add(s.id)) stack.add(s.id);
      }
    }
    return out;
  }

  /// Content rules. Empty list = valid.
  List<String> validate(Map<String, Template> templates) {
    final problems = <String>[];
    for (final s in skills.values) {
      final prefix = '${s.chapter.id}.';
      if (!s.id.startsWith(prefix)) problems.add('${s.id}: id must start with "$prefix"');
      if (s.maxLevel < 1 || s.maxLevel > 5) problems.add('${s.id}: maxLevel ${s.maxLevel} not in 1..5');
      if (s.targetLevel < 1 || s.targetLevel > s.maxLevel) problems.add('${s.id}: targetLevel ${s.targetLevel} not in 1..${s.maxLevel}');
      if (s.templates.isEmpty) problems.add('${s.id}: no templates');
      final known = [for (final t in s.templates) templates[t]];
      for (var i = 0; i < s.templates.length; i++) {
        if (known[i] == null) problems.add('${s.id}: unknown template ${s.templates[i]}');
      }
      final present = known.whereType<Template>().toList();
      if (present.isNotEmpty) {
        final minLevel = present.map((t) => t.minLevel).reduce((a, b) => a < b ? a : b);
        for (var l = minLevel; l <= s.maxLevel; l++) {
          if (!present.any((t) => t.supports(l))) problems.add('${s.id}: no template makes level $l');
        }
      }
      for (final p in s.prereqs) {
        if (p == s.id) problems.add('${s.id}: lists itself as a prerequisite');
        if (!skills.containsKey(p)) problems.add('${s.id}: unknown prerequisite $p');
      }
    }
    // Cycle check (depth-first, colours).
    final state = <String, int>{};
    bool visit(String id, List<String> path) {
      if (state[id] == 1) {
        problems.add('prerequisite cycle: ${[...path, id].join(' -> ')}');
        return false;
      }
      if (state[id] == 2) return true;
      state[id] = 1;
      for (final p in skills[id]?.prereqs ?? const <String>[]) {
        if (skills.containsKey(p) && !visit(p, [...path, id])) return false;
      }
      state[id] = 2;
      return true;
    }

    for (final id in skills.keys) {
      visit(id, const []);
    }
    return problems;
  }
}

class Board {
  const Board({required this.id, required this.name, required this.fullName, required this.source, required this.grades});
  final String id;
  final String name;
  final String fullName;
  final String source;
  final List<GradeBooks> grades;
}

class GradeBooks {
  const GradeBooks({required this.grade, required this.label, required this.books});
  final int grade;
  final String label;
  final List<Book> books;
}

class Book {
  const Book({required this.term, required this.label, required this.chapters});

  /// 1..3 for term books, 0 for a full-year book.
  final int term;
  final String label;
  final List<Chapter> chapters;
}

class Chapter {
  Chapter({required this.id, required this.number, required this.title, required this.board, required this.grade, required this.term});
  final String id;
  final int number;
  final String title;

  /// Board id, or '*' for the foundations chapter.
  final String board;
  final int grade;
  final int term;
  String source = '';
  final List<Skill> skills = [];
}

class Skill {
  Skill({
    required this.id,
    required this.chapter,
    required this.title,
    required this.summary,
    required this.section,
    required this.ref,
    required this.targetLevel,
    required this.maxLevel,
    required this.prereqs,
    required this.templates,
  });

  /// Stable forever: attempts point to it.
  final String id;
  final Chapter chapter;
  final String title;
  final String summary;

  /// Textbook section, e.g. "1.3".
  final String section;

  /// Textbook reference, e.g. "Term III Ch 1, Ex 1.1 Q3".
  final String ref;

  /// The level a student should hold by the end of the chapter's term.
  /// Our own judgment (not part of the official syllabus); a teacher should
  /// review it.
  final int targetLevel;
  final int maxLevel;
  final List<String> prereqs;
  final List<String> templates;

  bool get isFoundation => chapter.board == '*';
}
