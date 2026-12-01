import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/providers.dart';
import '../../app/theme.dart';
import '../../data/db.dart';
import '../../domain/curriculum.dart';
import '../../domain/mastery.dart';
import '../../domain/path.dart';
import '../../domain/session.dart';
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

class _Welcome extends ConsumerStatefulWidget {
  const _Welcome();

  @override
  ConsumerState<_Welcome> createState() => _WelcomeState();
}

class _WelcomeState extends ConsumerState<_Welcome> {
  bool _adding = false;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final learners = ref.watch(learnersProvider).value ?? const [];
    final cur = ref.watch(curriculumProvider).value;
    final sync = ref.watch(syncProvider);
    final showForm = learners.isEmpty || _adding;
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 32, 20, 32),
      children: [
        Text('MathMe', style: t.displaySmall?.copyWith(fontWeight: FontWeight.w800, color: teal)),
        const SizedBox(height: 8),
        Text('Maths practice that knows your syllabus. It shows where you stand on every skill, and what to practise next.',
            style: t.titleMedium),
        if (learners.isNotEmpty) ...[
          const SizedBox(height: 28),
          Text('Who is practising?', style: t.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
          const SizedBox(height: 8),
          for (final l in learners)
            Card(
              child: ListTile(
                leading: CircleAvatar(backgroundColor: teal, foregroundColor: Colors.white, child: Text(l.name.characters.first.toUpperCase())),
                title: Text(l.name, style: t.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
                subtitle: cur == null ? null : Text(placeLabel(l, cur)),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => ref.read(repoProvider).switchLearner(l.id),
              ),
            ),
          const SizedBox(height: 12),
          if (!_adding)
            OutlinedButton.icon(
              onPressed: () => setState(() => _adding = true),
              icon: const Icon(Icons.person_add_alt),
              label: const Text('Add a new learner'),
            ),
        ],
        if (showForm) ...[
          const SizedBox(height: 12),
          if (learners.isNotEmpty) Text('New learner', style: t.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
          const SizedBox(height: 8),
          const Card(child: Padding(padding: EdgeInsets.all(20), child: LearnerForm())),
        ],
        const SizedBox(height: 16),
        Text(
          sync.on ? 'Progress is shared with the other devices at home. No account, no ads.' : 'Everything stays on this device. No account, no ads.',
          style: t.bodySmall,
          textAlign: TextAlign.center,
        ),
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
    final held = taught.where((s) => (standings[s.id]?.level ?? 0) >= targetFor(s, place)).length;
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
            if ((ref.watch(learnersProvider).value ?? const []).length > 1)
              IconButton(
                tooltip: 'Switch learner',
                icon: const Icon(Icons.switch_account),
                onPressed: () => _pickLearner(context, ref, cur),
              ),
          ],
        ),
        const SizedBox(height: 20),
        _WorkoutCard(learner),
        const SizedBox(height: 20),
        if (recs.isEmpty)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('All caught up', style: t.titleLarge?.copyWith(fontWeight: FontWeight.w700)),
                const SizedBox(height: 6),
                const Text('Every skill taught so far is at its top level. Play the number facts game, or look ahead on the map.'),
              ]),
            ),
          )
        else ...[
          Text('Or practise one skill', style: t.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
          for (final r in recs) ...[
            const SizedBox(height: 10),
            _SmallRec(rec: r, standing: standings[r.skill.id] ?? Standing.empty(r.skill.id), cur: cur, target: targetFor(r.skill, place)),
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
      RecKind.stretch => 'Go further',
      RecKind.ahead => 'Get ahead',
    };

String playRoute(Skill s, RecKind kind) => '/play/${kind == RecKind.review ? 'review' : 'practice'}?skills=${s.id}';

class _SmallRec extends StatelessWidget {
  const _SmallRec({required this.rec, required this.standing, required this.cur, required this.target});
  final Recommendation rec;
  final Standing standing;
  final Curriculum cur;
  final int target;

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
                Text(rec.reason, style: t.bodySmall?.copyWith(color: Colors.black54)),
                const SizedBox(height: 8),
                LevelBar(level: standing.level, target: target, maxLevel: rec.skill.maxLevel, height: 8),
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

/// Today's workout: 10 minutes, planned from where the learner stands, and
/// the minutes done today against the daily goal.
class _WorkoutCard extends ConsumerWidget {
  const _WorkoutCard(this.learner);
  final LearnerRow learner;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = Theme.of(context).textTheme;
    final parts = ref.watch(workoutPlanProvider);
    final done = ref.watch(workoutMinutesTodayProvider).value ?? 0;
    final goal = dailyGoal(learner);
    final practice = [for (final p in parts) if (p.kind == PartKind.main) for (final s in p.skills) s.title];
    return Card(
      color: teal,
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(child: Text("TODAY'S WORKOUT", style: t.labelMedium?.copyWith(color: Colors.white70, letterSpacing: 1.2))),
            Text('$done of $goal min', style: t.labelLarge?.copyWith(color: Colors.white, fontWeight: FontWeight.w800)),
          ]),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(value: (done / goal).clamp(0, 1).toDouble(), minHeight: 8, backgroundColor: Colors.white24, color: saffron),
          ),
          const SizedBox(height: 14),
          Text(done >= goal ? 'Goal done for today. Well done!' : '10 minutes',
              style: t.headlineSmall?.copyWith(color: Colors.white, fontWeight: FontWeight.w800)),
          if (parts.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text([for (final p in parts) p.title].join(' · '), style: t.bodyMedium?.copyWith(color: Colors.white70)),
            if (practice.isNotEmpty) Text('Practice: ${practice.join(', ')}', style: t.bodyMedium?.copyWith(color: Colors.white)),
          ] else
            Text('Nothing to practise yet for your term. Try the number facts game.', style: t.bodyMedium?.copyWith(color: Colors.white)),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              style: FilledButton.styleFrom(backgroundColor: saffron, foregroundColor: Colors.white, padding: const EdgeInsets.symmetric(vertical: 14)),
              onPressed: parts.isEmpty ? null : () => context.push('/play/workout'),
              icon: const Icon(Icons.play_arrow),
              label: Text(done > 0 ? 'Next 10 minutes' : 'Start workout'),
            ),
          ),
        ]),
      ),
    );
  }
}

void _pickLearner(BuildContext context, WidgetRef ref, Curriculum cur) {
  final learners = ref.read(learnersProvider).value ?? const [];
  showModalBottomSheet<void>(
    context: context,
    builder: (c) => SafeArea(
      child: ListView(shrinkWrap: true, padding: const EdgeInsets.symmetric(vertical: 12), children: [
        const ListTile(title: Text('Who is practising?', style: TextStyle(fontWeight: FontWeight.w800))),
        for (final l in learners)
          ListTile(
            leading: const Icon(Icons.person_outline),
            title: Text(l.name),
            subtitle: Text(placeLabel(l, cur)),
            onTap: () {
              ref.read(repoProvider).switchLearner(l.id);
              Navigator.of(c).pop();
            },
          ),
      ]),
    ),
  );
}
