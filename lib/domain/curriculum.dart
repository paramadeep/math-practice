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
          targets: [
            for (final t in ((s['targets'] as List?) ?? const []).cast<Map<String, dynamic>>())
              GradeTarget(grade: t['grade'] as int, term: t['term'] as int? ?? 0, level: t['level'] as int),
          ],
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

  /// Number facts: belongs to every board. Each skill says from which grade
  /// it is taught ([Skill.targets]).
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
      if (s.targets.isNotEmpty) {
        if (!s.isFoundation) problems.add('${s.id}: targets by grade are only for number facts (a chapter skill is taught with its chapter)');
        for (var i = 0; i < s.targets.length; i++) {
          final t = s.targets[i];
          if (t.level < 1 || t.level > s.maxLevel) problems.add('${s.id}: target level ${t.level} not in 1..${s.maxLevel}');
          if (t.term < 0 || t.term > 3) problems.add('${s.id}: target term ${t.term} not in 0..3');
          if (i > 0 && !s.targets[i - 1].isBefore(t)) problems.add('${s.id}: targets must be in school order');
        }
        if (s.targets.last.level != s.targetLevel) problems.add('${s.id}: last target by grade must equal targetLevel');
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
    this.targets = const [],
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

  /// Number facts only: the target as school goes on, in school order, e.g.
  /// addition facts L1 from Grade 1 Term II, L2 from Grade 2 Term II.
  /// Grades are class numbers, so they work for NIOS too (Level A = 3).
  /// Empty: the skill is taught with its chapter, and [targetLevel] applies.
  final List<GradeTarget> targets;

  bool get isFoundation => chapter.board == '*';

  /// The level a learner in [grade] and [term] should hold now; null when
  /// it is not taught yet. Term 0 (a full-year book) counts the whole year.
  int? targetAt(int grade, int term) {
    if (targets.isEmpty) return targetLevel;
    int? level;
    for (final t in targets) {
      if (t.reachedBy(grade, term)) level = t.level;
    }
    return level;
  }
}

/// "From Grade [grade] Term [term], hold level [level]". Term 0 = the start
/// of the school year.
class GradeTarget {
  const GradeTarget({required this.grade, required this.term, required this.level});
  final int grade;
  final int term;
  final int level;

  /// True once a learner in [grade] and [term] has been taught this.
  bool reachedBy(int grade, int term) => grade > this.grade || (grade == this.grade && (term == 0 || term >= this.term));

  bool isBefore(GradeTarget o) => grade < o.grade || (grade == o.grade && term < o.term);
}
