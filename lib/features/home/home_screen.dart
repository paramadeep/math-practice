import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/providers.dart';
import '../../app/theme.dart';
import '../../data/db.dart';
import '../../domain/curriculum.dart';
import '../../domain/mastery.dart';
import '../../domain/path.dart';
import '../../ui/labels.dart';
import '../../ui/level_bar.dart';
import '../profile/learner_form.dart';

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final learner = ref.watch(learnerProvider);
    return learner.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => Center(child: Text('Something went wrong: $e')),
      data: (l) => l == null ? const _Welcome() : _Today(l),
    );
  }
}

class _Welcome extends StatelessWidget {
  const _Welcome();

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 32, 20, 32),
      children: [
        Text('MathMe', style: t.displaySmall?.copyWith(fontWeight: FontWeight.w800, color: teal)),
        const SizedBox(height: 8),
        Text('Maths practice that knows your syllabus. It shows where you stand on every skill, and what to practise next.',
            style: t.titleMedium),
        const SizedBox(height: 28),
        const Card(child: Padding(padding: EdgeInsets.all(20), child: LearnerForm())),
        const SizedBox(height: 16),
        Text('Everything stays on this device. No account, no ads.', style: t.bodySmall, textAlign: TextAlign.center),
      ],
    );
  }
}

class _Today extends ConsumerWidget {
  const _Today(this.learner);
  final LearnerRow learner;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = Theme.of(context).textTheme;
    final cur = ref.watch(curriculumProvider).value;
    if (cur == null) return const Center(child: CircularProgressIndicator());
    final recs = ref.watch(recommendationsProvider);
    final standings = ref.watch(standingsProvider);
    final streak = ref.watch(streakProvider);
    final engine = ref.watch(pathEngineProvider)!;
    final place = placeOf(learner);
    final taught = cur.skills.values.where((s) => engine.inBoard(s, place) && engine.taught(s, place)).toList();
    final held = taught.where((s) => (standings[s.id]?.level ?? 0) >= s.targetLevel).length;
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 32),
      children: [
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Hi, ${learner.name}', style: t.headlineSmall?.copyWith(fontWeight: FontWeight.w800)),
                  Text(placeLabel(learner, cur), style: t.bodyMedium?.copyWith(color: Colors.black54)),
                ],
              ),
            ),
            _StreakBadge(streak),
          ],
        ),
        const SizedBox(height: 20),
        if (recs.isEmpty)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('All caught up', style: t.titleLarge?.copyWith(fontWeight: FontWeight.w700)),
                const SizedBox(height: 6),
                const Text('Every skill taught so far is at its target. Play the number facts game, or look ahead on the map.'),
              ]),
            ),
          )
        else ...[
          _NextCard(rec: recs.first, standing: standings[recs.first.skill.id] ?? Standing.empty(recs.first.skill.id), cur: cur),
          for (final r in recs.skip(1)) ...[
            const SizedBox(height: 10),
            _SmallRec(rec: r, standing: standings[r.skill.id] ?? Standing.empty(r.skill.id), cur: cur),
          ],
        ],
        const SizedBox(height: 16),
        Card(
          child: InkWell(
            borderRadius: BorderRadius.circular(18),
            onTap: () => context.go('/game'),
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Row(children: [
                const CircleAvatar(backgroundColor: saffron, foregroundColor: Colors.white, child: Icon(Icons.bolt)),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('Number facts game', style: t.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
                    const Text('60 seconds. As many as you can.'),
                  ]),
                ),
                const Icon(Icons.chevron_right),
              ]),
            ),
          ),
        ),
        const SizedBox(height: 16),
        Card(
          child: InkWell(
            borderRadius: BorderRadius.circular(18),
            onTap: () => context.go('/map'),
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Expanded(child: Text('Your map', style: t.titleMedium?.copyWith(fontWeight: FontWeight.w700))),
                  const Icon(Icons.chevron_right),
                ]),
                const SizedBox(height: 6),
                Text(taught.isEmpty
                    ? 'Skills for your term are coming soon. You can still practise any skill on the map.'
                    : '$held of ${taught.length} skills taught so far are at their target.'),
                if (taught.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(6),
                    child: LinearProgressIndicator(value: held / taught.length, minHeight: 10, backgroundColor: levelColor(0), color: teal),
                  ),
                ],
              ]),
            ),
          ),
        ),
      ],
    );
  }
}

String _kindTitle(RecKind k) => switch (k) {
      RecKind.gap => 'Next for you',
      RecKind.review => 'Time to review',
      RecKind.ahead => 'Get ahead',
    };

String playRoute(Skill s, RecKind kind) => '/play/${kind == RecKind.review ? 'review' : 'practice'}?skills=${s.id}';

class _NextCard extends StatelessWidget {
  const _NextCard({required this.rec, required this.standing, required this.cur});
  final Recommendation rec;
  final Standing standing;
  final Curriculum cur;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final s = rec.skill;
    return Card(
      color: teal,
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(_kindTitle(rec.kind).toUpperCase(), style: t.labelMedium?.copyWith(color: Colors.white70, letterSpacing: 1.2)),
            const SizedBox(height: 8),
            Text(s.title, style: t.headlineSmall?.copyWith(color: Colors.white, fontWeight: FontWeight.w800)),
            const SizedBox(height: 4),
            Text(chapterLabel(s.chapter, cur), style: t.bodyMedium?.copyWith(color: Colors.white70)),
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(10)),
              child: LevelBar(level: standing.level, target: s.targetLevel, maxLevel: s.maxLevel),
            ),
            const SizedBox(height: 10),
            Text(rec.reason, style: t.bodyMedium?.copyWith(color: Colors.white)),
            const SizedBox(height: 16),
            Row(children: [
              Expanded(
                child: FilledButton(
                  style: FilledButton.styleFrom(backgroundColor: saffron, foregroundColor: Colors.white),
                  onPressed: () => context.push(playRoute(s, rec.kind)),
                  child: Text(rec.kind == RecKind.review ? 'Review (8 questions)' : 'Practise (10 questions)'),
                ),
              ),
              const SizedBox(width: 10),
              IconButton.filledTonal(
                tooltip: 'About this skill',
                onPressed: () => context.push('/skill/${s.id}'),
                icon: const Icon(Icons.info_outline),
              ),
            ]),
          ],
        ),
      ),
    );
  }
}

class _SmallRec extends StatelessWidget {
  const _SmallRec({required this.rec, required this.standing, required this.cur});
  final Recommendation rec;
  final Standing standing;
  final Curriculum cur;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: () => context.push(playRoute(rec.skill, rec.kind)),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(_kindTitle(rec.kind), style: t.labelSmall?.copyWith(color: teal, fontWeight: FontWeight.w700)),
                Text(rec.skill.title, style: t.titleMedium?.copyWith(fontWeight: FontWeight.w600)),
                const SizedBox(height: 8),
                LevelBar(level: standing.level, target: rec.skill.targetLevel, maxLevel: rec.skill.maxLevel, height: 8),
              ]),
            ),
            const SizedBox(width: 12),
            const Icon(Icons.play_circle_fill, color: teal, size: 36),
          ]),
        ),
      ),
    );
  }
}

class _StreakBadge extends StatelessWidget {
  const _StreakBadge(this.days);
  final int days;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: 'Days in a row you practised',
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(color: days > 0 ? saffron.withValues(alpha: 0.15) : Colors.black12, borderRadius: BorderRadius.circular(14)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(Icons.local_fire_department, color: days > 0 ? saffron : Colors.black38),
          const SizedBox(width: 4),
          Text('$days', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 18)),
        ]),
      ),
    );
  }
}
