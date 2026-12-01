import 'curriculum.dart';
import 'mastery.dart';

/// Where the learner is in school: board, grade and term (0 = full-year book).
class LearnerPlace {
  const LearnerPlace({required this.board, required this.grade, required this.term});
  final String board;
  final int grade;
  final int term;
}

enum RecKind {
  /// Below target in a chapter already taught in school.
  gap,

  /// Held before; time to practise again so it does not fade.
  review,

  /// At target and taught: the harder levels above the target.
  stretch,

  /// From a later term of this grade: optional.
  ahead,
}

class Recommendation {
  const Recommendation(this.skill, this.kind, this.priority, this.reason);
  final Skill skill;
  final RecKind kind;
  final double priority;
  final String reason;
}

/// The level [s] should be at for a learner at [p]. Number facts depend on
/// the grade (see [Skill.targets]); before they are taught, this is the
/// first target. Without [p], the skill's final target.
int targetFor(Skill s, [LearnerPlace? p]) => p == null ? s.targetLevel : (s.targetAt(p.grade, p.term) ?? s.targets.first.level);

/// Picks what to practise next. Pure: same inputs, same answer.
///
/// priority = gap x reach x (1 + 0.5 x (1 - confidence))
///   gap   = target level for the learner's place - level held (0 when held)
///   reach = 1 + number of distinct skills that depend on this one
/// Prerequisites never lock a skill; they only raise the priority of the
/// prerequisite itself (it has a bigger reach).
class PathEngine {
  PathEngine(this.curriculum);

  final Curriculum curriculum;
  final Map<String, int> _reach = {};

  /// Review intervals in days, by how many days the skill has been practised.
  static const reviewDays = [1, 3, 7, 16, 35];

  /// 1 + skills that depend on this one. With [place], only skills the
  /// learner's board shows count (number facts feed every board).
  int reach(String skillId, [LearnerPlace? place]) => _reach.putIfAbsent(
        '$skillId@${place?.board ?? '*'}',
        () => 1 + curriculum.descendants(skillId).where((id) => place == null || inBoard(curriculum.skills[id]!, place)).length,
      );

  bool inBoard(Skill s, LearnerPlace p) => s.isFoundation || s.chapter.board == p.board;

  /// Already taught in school by now (so a gap is a real gap).
  bool taught(Skill s, LearnerPlace p) {
    if (s.isFoundation) return s.targetAt(p.grade, p.term) != null;
    final c = s.chapter;
    if (c.board != p.board) return false;
    if (c.grade != p.grade) return c.grade < p.grade;
    return c.term == 0 || p.term == 0 || c.term <= p.term;
  }

  /// Later in this grade's school year.
  bool upcoming(Skill s, LearnerPlace p) {
    if (taught(s, p)) return false;
    if (s.isFoundation) return s.targets.first.grade == p.grade;
    return s.chapter.board == p.board && s.chapter.grade == p.grade;
  }

  /// Taught before the learner's current term: an earlier grade, or an
  /// earlier term of this grade.
  bool earlier(Skill s, LearnerPlace p) {
    if (!taught(s, p)) return false;
    if (s.isFoundation) return s.targets.isEmpty || s.targets.first.grade < p.grade;
    final c = s.chapter;
    return c.grade < p.grade || (c.term != 0 && p.term != 0 && c.term < p.term);
  }

  /// Where practice starts: one level above the level held. A skill from an
  /// earlier grade or term that was never practised starts at its target, as
  /// a quick check: a child who knows it shows it in a few questions, and
  /// two wrong answers in a row move down a level.
  int startLevel(Skill s, Standing st, [LearnerPlace? p]) {
    final up = st.level + 1;
    if (p == null || st.attempts > 0 || !earlier(s, p)) return up;
    final t = targetFor(s, p);
    return t > up ? t : up;
  }

  /// The term a skill is taught in (number facts: the term they start).
  int termOf(Skill s) => s.isFoundation && s.targets.isNotEmpty ? s.targets.first.term : s.chapter.term;

  int gap(Skill s, Standing st, [LearnerPlace? place]) {
    final target = targetFor(s, place);
    return st.level >= target ? 0 : target - st.level;
  }

  double priority(Skill s, Standing st, [LearnerPlace? place]) => gap(s, st, place) * reach(s.id, place) * (1 + 0.5 * (1 - st.confidence));

  /// Prerequisites below their own target.
  List<Skill> prerequisiteGaps(Skill s, Map<String, Standing> standings, [LearnerPlace? place]) => [
        for (final p in s.prereqs)
          if (curriculum.skills[p] case final ps? when (standings[p]?.level ?? 0) < targetFor(ps, place)) ps,
      ];

  bool reviewDue(Standing st, DateTime now) {
    if (st.peakLevel < 1 || st.lastPractised == null) return false;
    final k = (st.practiceDays - 1).clamp(0, reviewDays.length - 1);
    return now.difference(st.lastPractised!).inHours >= reviewDays[k] * 24;
  }

  List<Recommendation> recommend(LearnerPlace place, Map<String, Standing> standings, DateTime now, {int limit = 3}) {
    Standing st(Skill s) => standings[s.id] ?? Standing.empty(s.id);
    final gaps = <Recommendation>[];
    final reviews = <Recommendation>[];
    final stretch = <Recommendation>[];
    final ahead = <Recommendation>[];
    for (final s in curriculum.skills.values) {
      if (!inBoard(s, place)) continue;
      final standing = st(s);
      final g = gap(s, standing, place);
      if (taught(s, place) && g > 0) {
        final r = reach(s.id, place) - 1;
        gaps.add(Recommendation(
          s,
          RecKind.gap,
          priority(s, standing, place),
          'Target L${targetFor(s, place)}, you hold L${standing.level}.${r > 0 ? ' Helps $r more skill${r == 1 ? '' : 's'}.' : ''}',
        ));
      } else if (reviewDue(standing, now)) {
        final days = now.difference(standing.lastPractised!).inDays;
        reviews.add(Recommendation(s, RecKind.review, days.toDouble(), 'Last practised $days day${days == 1 ? '' : 's'} ago.'));
      } else if (taught(s, place) && standing.level < s.maxLevel) {
        final next = standing.level + 1;
        stretch.add(Recommendation(
          s,
          RecKind.stretch,
          (s.maxLevel - standing.level) * reach(s.id, place) * (1 + 0.5 * (1 - standing.confidence)),
          'At target. Go further: L$next questions are harder.',
        ));
      } else if (upcoming(s, place) && g > 0) {
        ahead.add(Recommendation(s, RecKind.ahead, priority(s, standing, place), 'Coming up in Term ${_roman(termOf(s))}. Get ahead.'));
      }
    }
    int byPriority(Recommendation a, Recommendation b) {
      final c = b.priority.compareTo(a.priority);
      return c != 0 ? c : a.skill.id.compareTo(b.skill.id);
    }

    gaps.sort(byPriority);
    reviews.sort(byPriority);
    stretch.sort(byPriority);
    ahead.sort(byPriority);
    return [...gaps, ...reviews, ...stretch, ...ahead].take(limit).toList();
  }

  static String _roman(int t) => const {1: 'I', 2: 'II', 3: 'III'}[t] ?? '$t';
}
