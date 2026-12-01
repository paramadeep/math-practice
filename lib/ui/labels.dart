import '../data/db.dart';
import '../domain/curriculum.dart';

const romanTerm = {1: 'I', 2: 'II', 3: 'III'};

/// "Grade 6 · Term III · Ch 1 Fractions", "Level C · Lesson 2 Integers", "Number facts".
String chapterLabel(Chapter c, Curriculum cur) {
  if (c.board == '*') return c.title;
  final b = cur.board(c.board);
  final grade = b.grades.firstWhere((g) => g.grade == c.grade).label.split(' (').first;
  final term = c.term == 0 ? '' : ' · Term ${romanTerm[c.term]}';
  final unit = c.board == 'nios' ? 'Lesson' : 'Ch';
  return '$grade$term · $unit ${c.number} ${c.title}';
}

String placeLabel(LearnerRow l, Curriculum cur) {
  final b = cur.board(l.board);
  final g = b.grades.where((g) => g.grade == l.grade).map((g) => g.label).firstOrNull ?? 'Grade ${l.grade}';
  return '${b.name} · $g${l.term == 0 ? '' : ' · Term ${romanTerm[l.term]}'}';
}

/// When number facts start: "Grade 3 Term II", or "Class 3 level" for NIOS.
String startLabel(GradeTarget t, String board) =>
    board == 'nios' ? 'Class ${t.grade} level' : 'Grade ${t.grade}${t.term > 0 ? ' Term ${romanTerm[t.term]}' : ''}';

/// Tamil Nadu school terms: I = June-Sept, II = Oct-Dec, III = Jan-May.
int currentTnTerm(DateTime now) => now.month >= 6 && now.month <= 9 ? 1 : (now.month >= 10 ? 2 : 3);
