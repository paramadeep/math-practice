import 'curriculum.dart';
import 'question.dart';
import 'rng.dart';
import 'templates/template.dart';

enum SessionKind {
  /// One skill, 10 questions, typed answers, level moves up and down.
  practice,

  /// One skill, 8 questions starting at the level held, to keep it fresh.
  review,

  /// One skill's easiest level, 60 seconds, multiple choice: speed.
  fluency,

  /// Number facts game: chosen operations, 60 seconds.
  quick,

  /// Daily workout: a fixed time in parts (warm-up, main, review, challenge).
  workout,
}

enum PartKind { warmup, main, review, challenge }

/// One part of a workout: which skills, from which level, for how long.
class WorkoutPart {
  const WorkoutPart({required this.kind, required this.skills, required this.startLevels, required this.length, this.mcq = false});
  final PartKind kind;
  final List<Skill> skills;

  /// By skill id.
  final Map<String, int> startLevels;
  final Duration length;

  /// Tap answers (the warm-up, for speed).
  final bool mcq;

  String get title => switch (kind) {
        PartKind.warmup => 'Warm-up',
        PartKind.main => 'Practice',
        PartKind.review => 'Review',
        PartKind.challenge => 'Challenge',
      };
}

class SessionConfig {
  const SessionConfig({
    required this.kind,
    required this.skills,
    required this.startLevels,
    this.questionCount,
    this.timeLimit,
    this.mcq = false,
    this.adaptive = true,
    this.parts,
  });

  final SessionKind kind;
  final List<Skill> skills;
  final Map<String, int> startLevels;
  final int? questionCount;
  final Duration? timeLimit;
  final bool mcq;
  final bool adaptive;

  /// Workouts only: the parts, in order. The time limit is their sum.
  final List<WorkoutPart>? parts;

  static int minLevelOf(Skill s, Map<String, Template> templates) =>
      s.templates.map((t) => templates[t]!.minLevel).reduce((a, b) => a < b ? a : b);

  /// Practice: start one level above the level held (where evidence is
  /// needed), or at [start] when given (see PathEngine.startLevel).
  factory SessionConfig.practice(Skill s, int held, Map<String, Template> templates, {int? start}) {
    final min = minLevelOf(s, templates);
    return SessionConfig(
      kind: SessionKind.practice,
      skills: [s],
      startLevels: {s.id: (start ?? held + 1).clamp(min, s.maxLevel)},
      questionCount: 10,
    );
  }

  factory SessionConfig.review(Skill s, int held, Map<String, Template> templates) {
    final min = minLevelOf(s, templates);
    return SessionConfig(
      kind: SessionKind.review,
      skills: [s],
      startLevels: {s.id: held.clamp(min, s.maxLevel)},
      questionCount: 8,
    );
  }

  factory SessionConfig.fluency(Skill s, Map<String, Template> templates) => SessionConfig(
        kind: SessionKind.fluency,
        skills: [s],
        startLevels: {s.id: minLevelOf(s, templates)},
        timeLimit: const Duration(seconds: 60),
        questionCount: 40,
        mcq: true,
        adaptive: false,
      );

  factory SessionConfig.quick(List<Skill> facts, int level, {bool mcq = true}) => SessionConfig(
        kind: SessionKind.quick,
        skills: facts,
        startLevels: {for (final s in facts) s.id: level},
        timeLimit: const Duration(seconds: 60),
        questionCount: 60,
        mcq: mcq,
        adaptive: false,
      );

  factory SessionConfig.workout(List<WorkoutPart> parts) => SessionConfig(
        kind: SessionKind.workout,
        skills: {for (final p in parts) ...p.skills}.toList(),
        startLevels: const {},
        timeLimit: parts.fold<Duration>(Duration.zero, (sum, p) => sum + p.length),
        parts: parts,
      );
}

/// Same question = same template, prompt and choices.
String questionKey(Question q) => '${q.templateId}|${q.prompt}|${([for (final c in q.choices) c.label]..sort()).join(';')}';

/// The key kept with an attempt, to avoid asking it again in the next days.
String recentKey(String templateId, String prompt) => '$templateId|$prompt';

/// Hands out questions for one session and moves the level:
/// 3 right answers in a row (not slow) -> one level up;
/// 2 wrong answers in a row -> one level down.
/// The ratchet only decides what to ask next; mastery comes from history.
///
/// A question is never asked twice in a session, and questions from
/// [avoid] (asked in recent sessions) are skipped when another one can be
/// made. Workouts move through their parts by elapsed time.
class SessionRunner {
  SessionRunner(this.config, this.seed, this.templates, {this.avoid = const {}})
      : levels = {
          if (config.parts == null) ...config.startLevels,
          for (final p in config.parts ?? const <WorkoutPart>[])
            for (final e in p.startLevels.entries) levelKey(p.kind, e.key): e.value,
        };

  /// Right answers in a row (not slow) that move one level up.
  static const upAfter = 3;

  /// Wrong answers in a row that move one level down.
  static const downAfter = 2;

  /// A right answer slower than expectedMs x this is "slow": no move.
  static const slowFactor = 1.5;

  /// Questions asked within this time are skipped when another can be made.
  static const avoidWindow = Duration(days: 2);

  final SessionConfig config;
  final String seed;
  final Map<String, Template> templates;

  /// Current level by [levelKey] (the skill id outside workouts).
  final Map<String, int> levels;

  /// Questions asked in recent sessions ([recentKey]); skipped when possible.
  final Set<String> avoid;
  final _seen = <String>{};
  final _rightRun = <String, int>{};
  final _wrongRun = <String, int>{};
  final _partCount = <PartKind, int>{};
  int _index = 0;
  int answered = 0;
  WorkoutPart? _part;

  /// The workout part of the last question handed out (null outside workouts).
  WorkoutPart? get part => _part;

  static String levelKey(PartKind? part, String skillId) => part == null ? skillId : '${part.name}:$skillId';

  /// The workout part at [elapsed] (null outside workouts).
  WorkoutPart? partAt(Duration elapsed) {
    final parts = config.parts;
    if (parts == null) return null;
    var end = Duration.zero;
    for (final p in parts) {
      end += p.length;
      if (elapsed < end) return p;
    }
    return parts.last;
  }

  Question next({Duration elapsed = Duration.zero}) {
    final part = partAt(elapsed);
    _part = part;
    final skills = part?.skills ?? config.skills;
    final n = part == null ? _index : (_partCount[part.kind] = (_partCount[part.kind] ?? -1) + 1);
    late Question q;
    for (var attempt = 0; attempt < 12; attempt++) {
      final rng = Rng.fromString(attempt == 0 ? '$seed:$_index' : '$seed:$_index:$attempt');
      // Workouts take turns between their skills; other sessions pick at random.
      final skill = skills.length == 1 ? skills.first : (part == null ? rng.pick(skills) : skills[(n + attempt) % skills.length]);
      final level = levels[levelKey(part?.kind, skill.id)]!;
      final candidates = [for (final id in skill.templates) templates[id]!].where((t) => t.supports(level)).toList();
      final template = rng.pick(candidates);
      q = template.generate(rng, level, skillId: skill.id, mcq: part?.mcq ?? config.mcq);
      final fresh = !_seen.contains(questionKey(q)) && !avoid.contains(recentKey(q.templateId, q.prompt));
      if (fresh) break;
    }
    _seen.add(questionKey(q));
    _index++;
    return q;
  }

  void record(Question q, {required bool correct, required int ms}) {
    answered++;
    if (!config.adaptive) return;
    final part = _part;
    final skill = (part?.skills ?? config.skills).firstWhere((s) => s.id == q.skillId);
    final key = levelKey(part?.kind, skill.id);
    final min = SessionConfig.minLevelOf(skill, templates);
    final current = levels[key]!;
    if (correct && ms <= q.expectedMs * slowFactor) {
      _wrongRun[key] = 0;
      _rightRun[key] = (_rightRun[key] ?? 0) + 1;
      if (_rightRun[key]! >= upAfter) {
        levels[key] = (current + 1).clamp(min, skill.maxLevel);
        _rightRun[key] = 0;
      }
    } else if (!correct) {
      _rightRun[key] = 0;
      _wrongRun[key] = (_wrongRun[key] ?? 0) + 1;
      if (_wrongRun[key]! >= downAfter) {
        levels[key] = (current - 1).clamp(min, skill.maxLevel);
        _wrongRun[key] = 0;
      }
    } else {
      // Right but slow: stay at this level.
      _rightRun[key] = 0;
      _wrongRun[key] = 0;
    }
  }

  bool isDone(Duration elapsed) {
    if (config.questionCount != null && answered >= config.questionCount!) return true;
    if (config.timeLimit != null && elapsed >= config.timeLimit!) return true;
    return false;
  }
}
