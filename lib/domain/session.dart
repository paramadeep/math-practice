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
  });

  final SessionKind kind;
  final List<Skill> skills;
  final Map<String, int> startLevels;
  final int? questionCount;
  final Duration? timeLimit;
  final bool mcq;
  final bool adaptive;

  static int minLevelOf(Skill s, Map<String, Template> templates) =>
      s.templates.map((t) => templates[t]!.minLevel).reduce((a, b) => a < b ? a : b);

  /// Practice: start one level above the level held (where evidence is needed).
  factory SessionConfig.practice(Skill s, int held, Map<String, Template> templates) {
    final min = minLevelOf(s, templates);
    return SessionConfig(
      kind: SessionKind.practice,
      skills: [s],
      startLevels: {s.id: (held + 1).clamp(min, s.maxLevel)},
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
}

/// Hands out questions for one session and moves the level:
/// 3 right answers in a row (not slow) -> one level up;
/// 2 wrong answers in a row -> one level down.
/// The ratchet only decides what to ask next; mastery comes from history.
class SessionRunner {
  SessionRunner(this.config, this.seed, this.templates) : levels = Map.of(config.startLevels);

  final SessionConfig config;
  final String seed;
  final Map<String, Template> templates;
  final Map<String, int> levels;
  int _index = 0;
  int _rightRun = 0;
  int _wrongRun = 0;
  int answered = 0;

  Question next() {
    final rng = Rng.fromString('$seed:$_index');
    final skill = config.skills.length == 1 ? config.skills.first : rng.pick(config.skills);
    final level = levels[skill.id]!;
    final candidates = [for (final id in skill.templates) templates[id]!].where((t) => t.supports(level)).toList();
    final template = rng.pick(candidates);
    _index++;
    return template.generate(rng, level, skillId: skill.id, mcq: config.mcq);
  }

  void record(Question q, {required bool correct, required int ms}) {
    answered++;
    if (!config.adaptive) return;
    final skill = config.skills.firstWhere((s) => s.id == q.skillId);
    final min = SessionConfig.minLevelOf(skill, templates);
    final current = levels[skill.id]!;
    if (correct && ms <= q.expectedMs * 1.5) {
      _wrongRun = 0;
      if (++_rightRun >= 3) {
        levels[skill.id] = (current + 1).clamp(min, skill.maxLevel);
        _rightRun = 0;
      }
    } else if (!correct) {
      _rightRun = 0;
      if (++_wrongRun >= 2) {
        levels[skill.id] = (current - 1).clamp(min, skill.maxLevel);
        _wrongRun = 0;
      }
    } else {
      // Right but slow: stay at this level.
      _rightRun = 0;
      _wrongRun = 0;
    }
  }

  bool isDone(Duration elapsed) {
    if (config.questionCount != null && answered >= config.questionCount!) return true;
    if (config.timeLimit != null && elapsed >= config.timeLimit!) return true;
    return false;
  }
}
