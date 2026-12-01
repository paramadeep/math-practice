import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/providers.dart';
import '../../app/theme.dart';
import '../../data/repository.dart';
import '../../domain/answer_check.dart';
import '../../domain/curriculum.dart';
import '../../domain/errors.dart';
import '../../domain/mastery.dart';
import '../../domain/path.dart';
import '../../domain/question.dart';
import '../../domain/session.dart';
import '../../domain/templates/registry.dart';
import '../../ui/keypad.dart';
import '../../ui/level_bar.dart';
import '../../ui/math_text.dart';

/// One practice session: questions, instant feedback, then a summary.
class SessionScreen extends ConsumerStatefulWidget {
  const SessionScreen({super.key, required this.kind, required this.skillIds, this.level, this.mcq = true});

  /// practice | review | fluency | quick | workout
  final String kind;
  final List<String> skillIds;
  final int? level;
  final bool mcq;

  @override
  ConsumerState<SessionScreen> createState() => _SessionScreenState();
}

class _Result {
  const _Result(this.question, this.correct, this.ms, this.error);
  final Question question;
  final bool correct;
  final int ms;
  final String? error;
  bool get slow => correct && ms > question.expectedMs;
}

class _Feedback {
  const _Feedback({required this.correct, this.error, this.note, this.picked});
  final bool correct;
  final String? error;
  final String? note;
  final String? picked;
}

class _SessionScreenState extends ConsumerState<SessionScreen> {
  SessionRunner? _runner;
  String? _sessionId;
  String? _learnerId;
  List<Skill> _skills = const [];
  Map<String, Standing> _before = const {};
  Question? _q;
  String _typed = '';
  String? _formatHint;
  _Feedback? _fb;
  final _results = <_Result>[];
  final _qWatch = Stopwatch();
  final _total = Stopwatch();
  Timer? _ticker;
  Timer? _advance;
  bool _finished = false;
  bool _saving = false;
  String? _error;
  final _focus = FocusNode();

  bool get _timed => _runner?.config.timeLimit != null;

  /// Quick feedback, no explanations: games, speed drills and the warm-up.
  bool get _fast => widget.kind == 'quick' || widget.kind == 'fluency' || _runner?.part?.kind == PartKind.warmup;

  bool get _workout => widget.kind == 'workout';

  // Kept so dispose() never touches `ref` (unsafe after unmount).
  late final Repo _repo = ref.read(repoProvider);

  @override
  void initState() {
    super.initState();
    _repo; // read now, while mounted
    WidgetsBinding.instance.addPostFrameCallback((_) => _start());
  }

  @override
  void dispose() {
    _ticker?.cancel();
    _advance?.cancel();
    _focus.dispose();
    if (_sessionId != null && !_finished) _repo.endSession(_sessionId!);
    super.dispose();
  }

  Future<void> _start() async {
    try {
      final cur = await ref.read(curriculumProvider.future);
      // Wait for stored data: a reload or a shared link can land here first.
      final learner = await ref.read(learnerProvider.future);
      if (learner == null) throw StateError('No learner yet. Set up your profile on the Today tab first.');
      await ref.read(attemptsProvider.future);
      if (!mounted) return;
      final standings = ref.read(standingsProvider);
      int held(Skill s) => standings[s.id]?.level ?? 0;
      late final SessionConfig config;
      if (_workout) {
        final parts = ref.read(workoutPlanProvider);
        if (parts.isEmpty) throw StateError('Nothing to practise yet for your term. Try the number facts game.');
        config = SessionConfig.workout(parts);
      } else {
        final skills = [for (final id in widget.skillIds) ?cur.skills[id]];
        if (skills.isEmpty) throw StateError('Nothing to practise.');
        config = switch (widget.kind) {
          'review' => SessionConfig.review(skills.first, held(skills.first), templateById),
          'fluency' => SessionConfig.fluency(skills.first, templateById),
          'quick' => SessionConfig.quick(skills, widget.level ?? 1, mcq: widget.mcq),
          _ => SessionConfig.practice(skills.first, held(skills.first), templateById,
              start: ref.read(pathEngineProvider)?.startLevel(
                  skills.first, standings[skills.first.id] ?? Standing.empty(skills.first.id), placeOf(learner))),
        };
      }
      final skills = config.skills;
      // Questions from the last two days are skipped when another one can be made.
      final avoid = await _repo.recentQuestionKeys(learner.id, DateTime.now().subtract(SessionRunner.avoidWindow));
      final seed = newId();
      final id = await _repo.startSession(learnerId: learner.id, kind: config.kind.name, skillIds: [for (final s in skills) s.id], seed: seed);
      if (!mounted) return;
      setState(() {
        _skills = skills;
        _before = standings;
        _learnerId = learner.id;
        _sessionId = id;
        _runner = SessionRunner(config, seed, templateById, avoid: avoid);
      });
      _total.start();
      if (_timed) {
        _ticker = Timer.periodic(const Duration(milliseconds: 200), (_) {
          if (!mounted) return;
          if (_runner!.isDone(_total.elapsed)) {
            _finish();
          } else {
            setState(() {});
          }
        });
      }
      _next();
    } catch (e) {
      if (mounted) setState(() => _error = e is StateError ? e.message : '$e');
    }
  }

  void _next() {
    _advance?.cancel();
    final runner = _runner!;
    if (runner.isDone(_total.elapsed)) {
      _finish();
      return;
    }
    setState(() {
      _q = runner.next(elapsed: _total.elapsed);
      _typed = '';
      _formatHint = null;
      _fb = null;
    });
    _qWatch
      ..reset()
      ..start();
    _focus.requestFocus();
  }

  Future<void> _answer({String? choiceKey}) async {
    final q = _q;
    if (q == null || _fb != null || _saving || _finished) return;
    late CheckResult result;
    late String shown;
    if (choiceKey != null) {
      result = checkChoice(q, choiceKey);
      shown = choiceKey;
    } else {
      final typed = parseTyped(_typed);
      if (typed == null) {
        setState(() => _formatHint = q.templateId.startsWith('frac.')
            ? 'Type a whole number, a fraction like 3/4, or a mixed number like 2 1/3.'
            : 'Type a whole number, like 12 or -5.');
        return;
      }
      result = checkTyped(q, typed);
      shown = _typed.trim();
    }
    final ms = _qWatch.elapsedMilliseconds;
    _qWatch.stop();
    _saving = true;
    await _repo.addAttempt(
          sessionId: _sessionId!,
          learnerId: _learnerId!,
          skillId: q.skillId,
          templateId: q.templateId,
          level: q.level,
          correct: result.correct,
          ms: ms,
          expectedMs: q.expectedMs,
          answer: shown,
          errorKind: result.correct ? null : result.error,
          prompt: q.prompt,
        );
    _saving = false;
    if (!mounted) return;
    _runner!.record(q, correct: result.correct, ms: ms);
    _results.add(_Result(q, result.correct, ms, result.error));
    setState(() => _fb = _Feedback(correct: result.correct, error: result.error, note: result.note, picked: shown));
    if (_fast) {
      _advance = Timer(Duration(milliseconds: result.correct ? 250 : 1400), _next);
    } else if (result.correct) {
      _advance = Timer(const Duration(milliseconds: 900), _next);
    }
  }

  Future<void> _finish() async {
    if (_finished) return;
    _ticker?.cancel();
    _advance?.cancel();
    _total.stop();
    setState(() => _finished = true);
    if (_sessionId != null) await _repo.endSession(_sessionId!);
    if (mounted) unawaited(ref.read(syncProvider.notifier).now());
  }

  /// "Go again": same kind and skills, new questions, fresh summary.
  void _restart() {
    _ticker?.cancel();
    _advance?.cancel();
    _total
      ..stop()
      ..reset();
    setState(() {
      _runner = null;
      _sessionId = null;
      _q = null;
      _fb = null;
      _typed = '';
      _formatHint = null;
      _results.clear();
      _finished = false;
      _error = null;
    });
    _start();
  }

  void _key(String k) {
    if (_fb != null) return;
    setState(() {
      _formatHint = null;
      if (k == 'back') {
        if (_typed.isNotEmpty) _typed = _typed.substring(0, _typed.length - 1);
      } else if (_typed.length < 16) {
        _typed += k;
      }
    });
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent e) {
    if (e is! KeyDownEvent || _q == null || _finished) return KeyEventResult.ignored;
    final q = _q!;
    if (_fb != null) {
      if (e.logicalKey == LogicalKeyboardKey.enter || e.logicalKey == LogicalKeyboardKey.space) {
        _next();
        return KeyEventResult.handled;
      }
      return KeyEventResult.ignored;
    }
    if (q.isMcq) {
      final i = '1234'.indexOf(e.character ?? '');
      if (i >= 0 && i < q.choices.length) {
        _answer(choiceKey: q.choices[i].key);
        return KeyEventResult.handled;
      }
      return KeyEventResult.ignored;
    }
    if (e.logicalKey == LogicalKeyboardKey.enter) {
      _answer();
      return KeyEventResult.handled;
    }
    if (e.logicalKey == LogicalKeyboardKey.backspace) {
      _key('back');
      return KeyEventResult.handled;
    }
    final ch = e.character;
    if (ch != null && RegExp(r'^[0-9/ \-]$').hasMatch(ch)) {
      _key(ch);
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  String get _title {
    if (widget.kind == 'quick') return 'Number facts game';
    if (_workout) return 'Workout';
    if (_skills.isEmpty) return '';
    return _skills.first.title;
  }

  @override
  Widget build(BuildContext context) {
    // Keep these providers listened to: Riverpod 3 pauses unwatched
    // providers, and _start() awaits their first values.
    ref.watch(learnerProvider);
    ref.watch(attemptsProvider);
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(icon: const Icon(Icons.close), tooltip: 'Stop', onPressed: () => context.canPop() ? context.pop() : context.go('/')),
        title: Text(_title, overflow: TextOverflow.ellipsis),
        actions: [
          if (_runner != null && !_finished)
            Padding(
              padding: const EdgeInsets.only(right: 16),
              child: Center(
                child: Text(
                  _timed
                      ? _clock(_runner!.config.timeLimit! - _total.elapsed)
                      : '${(_results.length + (_fb == null ? 1 : 0)).clamp(1, _runner!.config.questionCount!)} / ${_runner!.config.questionCount}',
                  style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 18),
                ),
              ),
            ),
        ],
      ),
      body: Focus(
        focusNode: _focus,
        autofocus: true,
        onKeyEvent: _onKey,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: _error != null
                ? Padding(padding: const EdgeInsets.all(24), child: Text(_error!))
                : (_finished ? _summary(context) : (_q == null ? const Center(child: CircularProgressIndicator()) : _play(context))),
          ),
        ),
      ),
    );
  }

  /// "45 s", or "8:05" for a minute or more.
  static String _clock(Duration left) {
    final s = left.inSeconds.clamp(0, 99999);
    return s < 60 ? '$s s' : '${s ~/ 60}:${(s % 60).toString().padLeft(2, '0')}';
  }

  Widget _play(BuildContext context) {
    final q = _q!;
    final t = Theme.of(context).textTheme;
    final runner = _runner!;
    final part = runner.part;
    final partSkill = part == null ? null : _skills.where((s) => s.id == q.skillId).firstOrNull;
    final progress = _timed
        ? _total.elapsed.inMilliseconds / runner.config.timeLimit!.inMilliseconds
        : _results.length / runner.config.questionCount!;
    final hint = q.type == AnswerType.number && !q.isMcq
        ? switch (q.form) {
            NumberForm.simplest => 'Simplest form',
            NumberForm.mixed => 'Mixed fraction, like 2 1/3',
            NumberForm.improper => 'Improper fraction, like 7/3',
            NumberForm.any => null,
          }
        : null;
    return Column(
      children: [
        LinearProgressIndicator(value: progress.clamp(0, 1), minHeight: 6, color: teal, backgroundColor: levelColor(0)),
        if (part != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
            child: Row(children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                decoration: BoxDecoration(color: (part.kind == PartKind.challenge ? saffron : teal).withValues(alpha: 0.14), borderRadius: BorderRadius.circular(10)),
                child: Text(part.title,
                    style: TextStyle(fontWeight: FontWeight.w800, color: part.kind == PartKind.challenge ? saffron : teal)),
              ),
              const SizedBox(width: 8),
              if (partSkill != null) Expanded(child: Text(partSkill.title, overflow: TextOverflow.ellipsis, style: t.bodyMedium)),
            ]),
          ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
          child: Row(children: [
            LevelChip(q.level),
            const SizedBox(width: 8),
            if (hint != null) Text(hint, style: t.bodySmall?.copyWith(color: Colors.black54)),
            const Spacer(),
            Text('${_results.where((r) => r.correct).length} right', style: t.bodySmall?.copyWith(fontWeight: FontWeight.w700)),
          ]),
        ),
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Column(
              children: [
                const SizedBox(height: 12),
                MathText(q.prompt, textAlign: TextAlign.center, style: TextStyle(fontSize: q.prompt.length > 80 ? 20 : 28, fontWeight: FontWeight.w600, color: ink, height: 1.4)),
                const SizedBox(height: 20),
                if (!q.isMcq) _answerBox(q),
                if (_formatHint != null) Padding(padding: const EdgeInsets.only(top: 8), child: Text(_formatHint!, style: const TextStyle(color: wrong))),
                if (_fb != null) _feedback(context, q),
              ],
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 0, 12, 16),
          child: q.isMcq
              ? _choices(q)
              : (_fb == null
                  ? Keypad(onKey: _key, onSubmit: _answer, fractions: q.templateId.startsWith('frac.'), canSubmit: _typed.trim().isNotEmpty)
                  : (_fb!.correct ? const SizedBox(height: 60) : _nextButton())),
        ),
      ],
    );
  }

  Widget _answerBox(Question q) {
    final shown = _typed.isEmpty ? ' ' : _typed;
    final asMarkup = shown.replaceAllMapped(RegExp(r'^(-?)(?:(\d+) )?(\d+)/(\d+)$'), (m) => '{${m[1]}${m[2] == null ? '' : '${m[2]} '}${m[3]}/${m[4]}}');
    final color = _fb == null ? teal : (_fb!.correct ? right : wrong);
    return Container(
      constraints: const BoxConstraints(minWidth: 180, minHeight: 72),
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16), border: Border.all(color: color, width: 2)),
      child: Center(
        widthFactor: 1,
        child: RegExp(r'\{.*\}').hasMatch(asMarkup)
            ? MathText(asMarkup, style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w700, color: ink))
            : Text(shown.replaceAll('-', '−'), style: const TextStyle(fontSize: 30, fontWeight: FontWeight.w700, color: ink)),
      ),
    );
  }

  Widget _choices(Question q) {
    final buttons = [
      for (var i = 0; i < q.choices.length; i++)
        Padding(
          padding: const EdgeInsets.all(5),
          child: SizedBox(
            height: q.choices[i].label.length > 30 ? 72 : 64,
            child: OutlinedButton(
              style: OutlinedButton.styleFrom(
                backgroundColor: _choiceColor(q, q.choices[i].key),
                side: const BorderSide(color: Color(0xFFE1DACB)),
                padding: const EdgeInsets.symmetric(horizontal: 10),
              ),
              onPressed: _fb == null ? () => _answer(choiceKey: q.choices[i].key) : null,
              child: MathText(q.choices[i].label,
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: q.choices[i].label.length > 30 ? 15 : 22, color: ink, fontWeight: FontWeight.w600)),
            ),
          ),
        ),
    ];
    final grid = q.choices.length == 3 && q.choices.every((c) => c.label.length <= 2)
        ? Row(children: [for (final b in buttons) Expanded(child: b)])
        : Column(children: [
            for (var i = 0; i < buttons.length; i += 2)
              Row(children: [Expanded(child: buttons[i]), if (i + 1 < buttons.length) Expanded(child: buttons[i + 1]) else const Expanded(child: SizedBox())]),
          ]);
    return Column(mainAxisSize: MainAxisSize.min, children: [grid, if (_fb != null && !_fb!.correct && !_fast) _nextButton()]);
  }

  Color? _choiceColor(Question q, String key) {
    if (_fb == null) return Colors.white;
    if (key == q.answerKey) return right.withValues(alpha: 0.18);
    if (key == _fb!.picked) return wrong.withValues(alpha: 0.18);
    return Colors.white;
  }

  Widget _nextButton() => Padding(
        padding: const EdgeInsets.only(top: 8),
        child: SizedBox(
          width: double.infinity,
          child: FilledButton(onPressed: _fb != null && !_fb!.correct ? _next : null, child: const Text('Next')),
        ),
      );

  Widget _feedback(BuildContext context, Question q) {
    final fb = _fb!;
    final t = Theme.of(context).textTheme;
    if (fb.correct) {
      final last = _results.last;
      return Padding(
        padding: const EdgeInsets.only(top: 16),
        child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          const Icon(Icons.check_circle, color: right, size: 32),
          const SizedBox(width: 8),
          Text(last.slow ? 'Right!' : 'Right, and fast!', style: t.titleLarge?.copyWith(color: right, fontWeight: FontWeight.w800)),
        ]),
      );
    }
    return Container(
      margin: const EdgeInsets.only(top: 16),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: wrong.withValues(alpha: 0.08), borderRadius: BorderRadius.circular(16)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          const Icon(Icons.cancel, color: wrong),
          const SizedBox(width: 8),
          Text('Not quite. Answer: ', style: t.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
          Flexible(child: MathText(q.answerLabel, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: ink))),
        ]),
        if (fb.note != null) Padding(padding: const EdgeInsets.only(top: 6), child: Text(fb.note!)),
        if (!_fast) ...[
          if (fb.error != null && fb.error != 'other' && fb.note == null) Padding(padding: const EdgeInsets.only(top: 6), child: Text(tipFor(fb.error))),
          const SizedBox(height: 8),
          MathText(q.explanation, style: const TextStyle(fontSize: 16, color: ink, height: 1.5)),
        ],
      ]),
    );
  }

  Widget _summary(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final right = _results.where((r) => r.correct).length;
    final after = ref.watch(standingsProvider);
    final best = widget.kind == 'quick' ? ref.watch(quickBestProvider).value ?? 0 : 0;
    final mistakes = <String, int>{};
    for (final r in _results.where((r) => !r.correct)) {
      final k = r.error ?? 'other';
      mistakes[k] = (mistakes[k] ?? 0) + 1;
    }
    final sortedMistakes = mistakes.entries.where((e) => e.key != 'other').toList()..sort((a, b) => b.value.compareTo(a.value));
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Text(_workout ? 'Workout done!' : (_timed ? 'Time!' : 'Done'), style: t.headlineMedium?.copyWith(fontWeight: FontWeight.w800)),
        const SizedBox(height: 4),
        Text(
          _workout
              ? '$right of ${_results.length} right in ${_runner!.config.timeLimit!.inMinutes} minutes'
              : (_timed ? '$right right in ${_runner!.config.timeLimit!.inSeconds} seconds' : '$right of ${_results.length} right'),
          style: t.titleLarge,
        ),
        if (widget.kind == 'quick' && best > 0) Text(right >= best ? 'Your best score!' : 'Your best: $best', style: t.bodyMedium?.copyWith(color: saffron, fontWeight: FontWeight.w700)),
        const SizedBox(height: 16),
        Wrap(spacing: 6, runSpacing: 6, children: [
          for (final r in _results)
            Tooltip(
              message: r.correct ? (r.slow ? 'Right, a bit slow' : 'Right') : 'Wrong',
              child: Container(
                width: 26,
                height: 26,
                decoration: BoxDecoration(color: r.correct ? (r.slow ? slow : _right) : wrong, borderRadius: BorderRadius.circular(6)),
              ),
            ),
        ]),
        const SizedBox(height: 6),
        Text('Green: right · Yellow: right but slow · Red: wrong', style: t.bodySmall?.copyWith(color: Colors.black45)),
        const SizedBox(height: 20),
        if (widget.kind != 'quick')
          for (final s in _skills.where((s) => _results.any((r) => r.question.skillId == s.id)))
            _levelChange(context, s, _before[s.id] ?? Standing.empty(s.id), after[s.id] ?? Standing.empty(s.id)),
        if (sortedMistakes.isNotEmpty) ...[
          const SizedBox(height: 12),
          Text('Watch out for', style: t.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
          const SizedBox(height: 6),
          for (final m in sortedMistakes.take(3))
            Padding(padding: const EdgeInsets.only(bottom: 6), child: Text('• ${tipFor(m.key)}')),
        ],
        const SizedBox(height: 24),
        FilledButton(onPressed: _restart, child: Text(_workout ? 'Another 10 minutes' : 'Go again')),
        const SizedBox(height: 10),
        OutlinedButton(onPressed: () => context.canPop() ? context.pop() : context.go('/'), child: const Text('Done')),
      ],
    );
  }

  static const _right = Color(0xFF2E9E5B);

  int _targetOf(Skill s) {
    final l = ref.read(learnerProvider).value;
    return targetFor(s, l == null ? null : placeOf(l));
  }

  Widget _levelChange(BuildContext context, Skill s, Standing before, Standing after) {
    final t = Theme.of(context).textTheme;
    final up = after.level > before.level;
    final next = (after.level + 1).clamp(1, s.maxLevel);
    final ev = after.levels.where((e) => e.level == next).firstOrNull;
    final needMore = ev == null || ev.evidence < MasteryModel.minEvidence;
    return Card(
      color: up ? teal.withValues(alpha: 0.08) : null,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(child: Text(s.title, style: t.titleMedium?.copyWith(fontWeight: FontWeight.w700))),
            LevelChip(before.level),
            const Padding(padding: EdgeInsets.symmetric(horizontal: 6), child: Icon(Icons.arrow_forward, size: 18)),
            LevelChip(after.level),
          ]),
          const SizedBox(height: 10),
          LevelBar(level: after.level, target: _targetOf(s), maxLevel: s.maxLevel),
          const SizedBox(height: 8),
          Text(
            up
                ? 'New level: L${after.level}!'
                : (after.level >= s.maxLevel
                    ? 'Top level held. Keep it fresh with reviews.'
                    : 'Next: L$next. Get ${(MasteryModel.thresholds[next]! * 100).round()}% right on L$next questions${needMore ? ' (answer more of them)' : ''}.'),
            style: t.bodyMedium?.copyWith(fontWeight: up ? FontWeight.w800 : FontWeight.w400, color: up ? teal : ink),
          ),
        ]),
      ),
    );
  }
}
