import '../question.dart';
import '../rng.dart';

/// One family of questions. A template knows what each level means for its
/// family, builds a question for a level, and lists the mistakes it models.
abstract class Template {
  const Template();

  String get id;
  String get title;
  int get minLevel;
  int get maxLevel;

  /// What each level asks, in plain words (shown on the skill screen).
  Map<int, String> get levelMeaning;

  bool supports(int level) => level >= minLevel && level <= maxLevel;

  /// Builds one question. [mcq] asks for 4 choices instead of typing (only
  /// matters for number answers; choice questions are always buttons).
  Question generate(Rng rng, int level, {required String skillId, bool mcq = false});
}

/// Time a fluent Grade 6-8 student needs per level, in milliseconds.
int expectedMsFor(int level) => const {1: 6000, 2: 15000, 3: 25000, 4: 45000, 5: 60000}[level] ?? 30000;
