import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/providers.dart';
import '../../app/theme.dart';
import '../../domain/mastery.dart';
import '../../ui/level_bar.dart';

/// The number facts game: pick operations and difficulty, 60 seconds.
class GameScreen extends ConsumerStatefulWidget {
  const GameScreen({super.key});

  @override
  ConsumerState<GameScreen> createState() => _GameScreenState();
}

class _GameScreenState extends ConsumerState<GameScreen> {
  final _ops = <String>{'add', 'sub', 'mul', 'div'};
  int _level = 1;
  bool _mcq = true;

  static const _labels = {'add': '+  Add', 'sub': '−  Subtract', 'mul': '×  Multiply', 'div': '÷  Divide'};

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final learner = ref.watch(learnerProvider).value;
    final best = ref.watch(quickBestProvider).value ?? 0;
    final cur = ref.watch(curriculumProvider).value;
    final standings = ref.watch(standingsProvider);
    if (learner == null) return const Center(child: Text('Set up your profile on the Today tab first.'));
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 32),
      children: [
        Text('Number facts game', style: t.headlineSmall?.copyWith(fontWeight: FontWeight.w800)),
        const Text('60 seconds. As many as you can. Fast facts make every chapter easier.'),
        const SizedBox(height: 20),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Operations', style: t.titleSmall),
              const SizedBox(height: 8),
              Wrap(spacing: 8, runSpacing: 8, children: [
                for (final op in _labels.keys)
                  FilterChip(
                    label: Text(_labels[op]!),
                    selected: _ops.contains(op),
                    onSelected: (v) => setState(() {
                      if (v) {
                        _ops.add(op);
                      } else if (_ops.length > 1) {
                        _ops.remove(op);
                      }
                    }),
                  ),
              ]),
              const SizedBox(height: 18),
              Text('Difficulty', style: t.titleSmall),
              const SizedBox(height: 8),
              SegmentedButton<int>(
                segments: const [ButtonSegment(value: 1, label: Text('Easier')), ButtonSegment(value: 2, label: Text('Harder'))],
                selected: {_level},
                onSelectionChanged: (s) => setState(() => _level = s.first),
              ),
              const SizedBox(height: 18),
              Text('Answer by', style: t.titleSmall),
              const SizedBox(height: 8),
              SegmentedButton<bool>(
                segments: const [ButtonSegment(value: true, label: Text('Tapping a choice')), ButtonSegment(value: false, label: Text('Typing'))],
                selected: {_mcq},
                onSelectionChanged: (s) => setState(() => _mcq = s.first),
              ),
              const SizedBox(height: 22),
              FilledButton.icon(
                style: FilledButton.styleFrom(backgroundColor: saffron),
                onPressed: () => context.push(
                    '/play/quick?skills=${_labels.keys.where(_ops.contains).map((o) => 'base.facts.$o').join(',')}&level=$_level&mcq=${_mcq ? 1 : 0}'),
                icon: const Icon(Icons.bolt),
                label: const Text('Start (60 s)'),
              ),
              if (best > 0) ...[
                const SizedBox(height: 10),
                Center(child: Text('Your best: $best right in 60 seconds', style: t.bodyMedium?.copyWith(fontWeight: FontWeight.w700, color: teal))),
              ],
            ]),
          ),
        ),
        if (cur != null) ...[
          const SizedBox(height: 22),
          Text('Your number facts', style: t.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
          const SizedBox(height: 8),
          for (final s in cur.foundations.skills)
            Card(
              margin: const EdgeInsets.only(bottom: 8),
              child: ListTile(
                title: Text(s.title),
                subtitle: Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: LevelBar(level: (standings[s.id] ?? Standing.empty(s.id)).level, target: s.targetLevel, maxLevel: s.maxLevel, height: 8),
                ),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => context.push('/skill/${s.id}'),
              ),
            ),
        ],
      ],
    );
  }
}
