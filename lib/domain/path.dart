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

/// Picks what to practise next. Pure: same inputs, same answer.
///
/// priority = gap x reach x (1 + 0.5 x (1 - confidence))
///   gap   = target level - level held (0 when held)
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
    if (s.isFoundation) return true;
    final c = s.chapter;
    if (c.board != p.board) return false;
    if (c.grade != p.grade) return c.grade < p.grade;
    return c.term == 0 || p.term == 0 || c.term <= p.term;
  }

  /// Later in this grade's school year.
  bool upcoming(Skill s, LearnerPlace p) => !s.isFoundation && s.chapter.board == p.board && s.chapter.grade == p.grade && !taught(s, p);

  int gap(Skill s, Standing st) => st.level >= s.targetLevel ? 0 : s.targetLevel - st.level;

  double priority(Skill s, Standing st, [LearnerPlace? place]) => gap(s, st) * reach(s.id, place) * (1 + 0.5 * (1 - st.confidence));

  /// Prerequisites below their own target.
  List<Skill> prerequisiteGaps(Skill s, Map<String, Standing> standings) => [
        for (final p in s.prereqs)
          if (curriculum.skills[p] case final ps? when (standings[p]?.level ?? 0) < ps.targetLevel) ps,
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
    final ahead = <Recommendation>[];
    for (final s in curriculum.skills.values) {
      if (!inBoard(s, place)) continue;
      final standing = st(s);
      final g = gap(s, standing);
      if (taught(s, place) && g > 0) {
        final r = reach(s.id, place) - 1;
        gaps.add(Recommendation(
          s,
          RecKind.gap,
          priority(s, standing, place),
          'Target L${s.targetLevel}, you hold L${standing.level}.${r > 0 ? ' Helps $r more skill${r == 1 ? '' : 's'}.' : ''}',
        ));
      } else if (reviewDue(standing, now)) {
        final days = now.difference(standing.lastPractised!).inDays;
        reviews.add(Recommendation(s, RecKind.review, days.toDouble(), 'Last practised $days day${days == 1 ? '' : 's'} ago.'));
      } else if (upcoming(s, place) && g > 0) {
        ahead.add(Recommendation(s, RecKind.ahead, priority(s, standing, place), 'Coming up in Term ${_roman(s.chapter.term)}. Get ahead.'));
      }
    }
    int byPriority(Recommendation a, Recommendation b) {
      final c = b.priority.compareTo(a.priority);
      return c != 0 ? c : a.skill.id.compareTo(b.skill.id);
    }

    gaps.sort(byPriority);
    reviews.sort(byPriority);
    ahead.sort(byPriority);
    return [...gaps, ...reviews, ...ahead].take(limit).toList();
  }

  static String _roman(int t) => const {1: 'I', 2: 'II', 3: 'III'}[t] ?? '$t';
}
