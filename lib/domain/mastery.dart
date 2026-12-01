import 'dart:math' as math;

/// One answered question, as the mastery model needs it.
class AttemptFact {
  const AttemptFact({
    required this.skillId,
    required this.level,
    required this.correct,
    required this.ms,
    required this.expectedMs,
    required this.at,
    this.error,
  });

  final String skillId;
  final int level;
  final bool correct;
  final int ms;
  final int expectedMs;
  final DateTime at;
  final String? error;
}

class LevelEvidence {
  const LevelEvidence(this.level, this.evidence, this.accuracy, this.held);
  final int level;

  /// Recent evidence: the sum of recency weights (fades with time).
  final double evidence;

  /// Recency-weighted share of right answers, 0..1.
  final double accuracy;
  final bool held;
}

class Standing {
  const Standing({
    required this.skillId,
    required this.level,
    required this.peakLevel,
    required this.confidence,
    required this.levels,
    required this.attempts,
    required this.lastPractised,
    required this.practiceDays,
    required this.recentErrors,
  });

  factory Standing.empty(String skillId) => Standing(
        skillId: skillId,
        level: 0,
        peakLevel: 0,
        confidence: 0,
        levels: const [],
        attempts: 0,
        lastPractised: null,
        practiceDays: 0,
        recentErrors: const {},
      );

  final String skillId;

  /// The level held now (0 = not yet L1).
  final int level;

  /// The highest level ever held.
  final int peakLevel;

  /// 0..1: how sure we are about [level] (more recent evidence = surer).
  final double confidence;
  final List<LevelEvidence> levels;
  final int attempts;
  final DateTime? lastPractised;

  /// Number of different days the skill was practised on.
  final int practiceDays;

  /// Mistake kind -> count, over the last 40 wrong answers.
  final Map<String, int> recentErrors;

  bool get started => attempts > 0;

  /// Level held at the peak but faded since: show "needs review".
  bool get faded => peakLevel > level;
}

/// Mastery is worked out from attempts every time; it is never stored as
/// truth. Same attempts + same time = same answer on every device.
///
/// Per level n of a skill:
///   evidence = attempts at level n + right answers at higher levels
///   w        = 0.5 ^ (ageDays / 21)
///   E_n      = sum of w;  acc_n = sum of w * correct / E_n
///   held_n   = E_n >= 6 and acc_n >= threshold_n
/// level = highest held n. L1 counts a right answer only within expectedMs.
class MasteryModel {
  const MasteryModel();

  static const version = 1;
  static const halfLifeDays = 21.0;
  static const minEvidence = 6.0;
  static const thresholds = {1: 0.80, 2: 0.75, 3: 0.70, 4: 0.65, 5: 0.60};

  static double weight(DateTime at, DateTime now) {
    final ageDays = now.difference(at).inMilliseconds / Duration.millisecondsPerDay;
    return math.pow(0.5, ageDays.clamp(0, 3650) / halfLifeDays).toDouble();
  }

  /// "Right" for the level's purpose: L1 must also be fast.
  static bool countsRight(AttemptFact a) => a.correct && (a.level != 1 || a.ms <= a.expectedMs);

  /// Evidence per level at time [now], using attempts up to [now].
  List<LevelEvidence> levelsAt(List<AttemptFact> attempts, DateTime now, {int maxLevel = 5}) {
    final out = <LevelEvidence>[];
    for (var n = 1; n <= maxLevel; n++) {
      var e = 0.0, c = 0.0;
      for (final a in attempts) {
        if (a.at.isAfter(now)) continue;
        final right = countsRight(a);
        if (a.level == n || (a.level > n && right)) {
          final w = weight(a.at, now);
          e += w;
          if (right) c += w;
        }
      }
      final acc = e == 0 ? 0.0 : c / e;
      out.add(LevelEvidence(n, e, acc, e >= minEvidence && acc >= thresholds[n]!));
    }
    return out;
  }

  int levelFrom(List<LevelEvidence> levels) {
    var held = 0;
    for (final l in levels) {
      if (l.held) held = l.level;
    }
    return held;
  }

  Standing standing(String skillId, List<AttemptFact> attempts, DateTime now, {int maxLevel = 5}) {
    if (attempts.isEmpty) return Standing.empty(skillId);
    final sorted = [...attempts]..sort((a, b) => a.at.compareTo(b.at));
    final levels = levelsAt(sorted, now, maxLevel: maxLevel);
    final level = levelFrom(levels);

    // Peak: the level held right after each practice day (cheap, and peaks
    // only change when the student practises).
    var peak = level;
    final dayEnds = <DateTime>[];
    for (var i = 0; i < sorted.length; i++) {
      final isLastOfDay = i == sorted.length - 1 || !_sameDay(sorted[i].at, sorted[i + 1].at);
      if (isLastOfDay) dayEnds.add(sorted[i].at);
    }
    for (final t in dayEnds) {
      final l = levelFrom(levelsAt(sorted, t, maxLevel: maxLevel));
      if (l > peak) peak = l;
    }

    // Confidence in the level shown: evidence at that level (L1 when at L0).
    final e = levels[level == 0 ? 0 : level - 1].evidence;
    final errors = <String, int>{};
    var seen = 0;
    for (final a in sorted.reversed) {
      if (a.correct) continue;
      if (++seen > 40) break;
      final k = a.error ?? 'other';
      errors[k] = (errors[k] ?? 0) + 1;
    }
    return Standing(
      skillId: skillId,
      level: level,
      peakLevel: peak,
      confidence: 1 - math.exp(-e / 8),
      levels: levels,
      attempts: sorted.length,
      lastPractised: sorted.last.at,
      practiceDays: dayEnds.length,
      recentErrors: errors,
    );
  }

  static bool _sameDay(DateTime a, DateTime b) => a.year == b.year && a.month == b.month && a.day == b.day;
}
