import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/providers.dart';
import '../../app/theme.dart';
import '../../domain/errors.dart';
import '../../domain/mastery.dart';
import '../../domain/path.dart';
import '../../domain/templates/registry.dart';
import '../../ui/labels.dart';
import '../../ui/level_bar.dart';

/// One skill: the ladder, where the learner stands, the mistakes they make,
/// prerequisites, and buttons to practise.
class SkillScreen extends ConsumerWidget {
  const SkillScreen({super.key, required this.skillId});
  final String skillId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cur = ref.watch(curriculumProvider).value;
    final skill = cur?.skills[skillId];
    if (cur == null) return const Scaffold(body: Center(child: CircularProgressIndicator()));
    if (skill == null) return Scaffold(appBar: AppBar(), body: const Center(child: Text('Skill not found')));
    final standings = ref.watch(standingsProvider);
    final st = standings[skill.id] ?? Standing.empty(skill.id);
    final engine = ref.watch(pathEngineProvider)!;
    final learner = ref.watch(learnerProvider).value;
    final reviewDue = engine.reviewDue(st, DateTime.now());
    final place = learner == null ? null : placeOf(learner);
    final target = targetFor(skill, place);
    final startsLater = place != null && skill.isFoundation && !engine.taught(skill, place);
    final prereqGaps = engine.prerequisiteGaps(skill, standings, place);
    final t = Theme.of(context).textTheme;
    final minLevel = skill.templates.map((id) => templateById[id]!.minLevel).reduce((a, b) => a < b ? a : b);

    String meaning(int level) {
      for (final id in skill.templates) {
        final m = templateById[id]!.levelMeaning[level];
        if (m != null) return m;
      }
      return '';
    }

    final errors = st.recentErrors.entries.where((e) => e.key != 'other').toList()..sort((a, b) => b.value.compareTo(a.value));
    return Scaffold(
      appBar: AppBar(
        title: Text(skill.isFoundation ? 'Number facts' : 'Skill'),
        leading: context.canPop() ? null : IconButton(icon: const Icon(Icons.arrow_back), onPressed: () => context.go('/map')),
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 32),
            children: [
              Text(skill.title, style: t.headlineSmall?.copyWith(fontWeight: FontWeight.w800)),
              const SizedBox(height: 4),
              Text(chapterLabel(skill.chapter, cur), style: t.bodyMedium?.copyWith(color: Colors.black54)),
              if (skill.section.isNotEmpty || skill.ref.isNotEmpty)
                Text([if (skill.section.isNotEmpty) 'Section ${skill.section}', if (skill.ref.isNotEmpty) skill.ref].join(' · '),
                    style: t.bodySmall?.copyWith(color: Colors.black45)),
              const SizedBox(height: 12),
              Text(skill.summary, style: t.bodyLarge),
              const SizedBox(height: 18),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(18),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(children: [
                      Expanded(
                        child: Text(
                          startsLater && !st.started
                              ? 'Taught from ${startLabel(skill.targets.first, place.board)}'
                              : (st.level >= target ? 'At target' : (st.started ? 'Working towards L$target' : 'Not started')),
                          style: t.titleMedium?.copyWith(fontWeight: FontWeight.w700),
                        ),
                      ),
                      LevelChip(st.level),
                    ]),
                    const SizedBox(height: 10),
                    LevelBar(level: st.level, target: target, maxLevel: skill.maxLevel, faded: st.faded),
                    const SizedBox(height: 10),
                    Text(
                      [
                        'You hold L${st.level}',
                        'target L$target',
                        if (st.peakLevel > st.level) 'best so far L${st.peakLevel}',
                        if (st.started) '${st.attempts} answers',
                      ].join(' · '),
                      style: t.bodySmall,
                    ),
                    if (st.faded) ...[
                      const SizedBox(height: 6),
                      Text('You held L${st.peakLevel} before. A short review brings it back.', style: t.bodySmall?.copyWith(color: saffron)),
                    ],
                  ]),
                ),
              ),
              const SizedBox(height: 18),
              Text('The ladder', style: t.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
              const SizedBox(height: 8),
              for (var l = minLevel; l <= skill.maxLevel; l++) _LadderRow(level: l, meaning: meaning(l), target: target, standing: st),
              if (prereqGaps.isNotEmpty) ...[
                const SizedBox(height: 18),
                Text('Helps to practise first', style: t.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
                const SizedBox(height: 4),
                Text('You can practise this skill now. These skills underneath it are below target:', style: t.bodySmall),
                for (final p in prereqGaps)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: LevelChip(standings[p.id]?.level ?? 0),
                    title: Text(p.title),
                    subtitle: Text('Target L${targetFor(p, place)}'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => context.push('/skill/${p.id}'),
                  ),
              ],
              if (errors.isNotEmpty) ...[
                const SizedBox(height: 18),
                Text('Your common mistakes', style: t.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
                const SizedBox(height: 6),
                for (final e in errors.take(3))
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                        decoration: BoxDecoration(color: saffron.withValues(alpha: 0.15), borderRadius: BorderRadius.circular(8)),
                        child: Text('${e.value}×', style: const TextStyle(fontWeight: FontWeight.w700)),
                      ),
                      const SizedBox(width: 10),
                      Expanded(child: Text(tipFor(e.key))),
                    ]),
                  ),
              ],
              const SizedBox(height: 24),
              if (learner != null) ...[
                FilledButton.icon(
                  onPressed: () => context.push('/play/${reviewDue ? 'review' : 'practice'}?skills=${skill.id}'),
                  icon: const Icon(Icons.play_arrow),
                  label: Text(reviewDue ? 'Review (8 questions)' : 'Practise (10 questions)'),
                ),
                const SizedBox(height: 10),
                OutlinedButton.icon(
                  onPressed: () => context.push('/play/fluency?skills=${skill.id}'),
                  icon: const Icon(Icons.timer_outlined),
                  label: Text('Speed drill: L$minLevel in 60 seconds'),
                ),
              ],
              const SizedBox(height: 12),
              Text('Targets are our suggestion for the end of the term, not part of the official syllabus.',
                  style: t.bodySmall?.copyWith(color: Colors.black45)),
            ],
          ),
        ),
      ),
    );
  }
}

class _LadderRow extends StatelessWidget {
  const _LadderRow({required this.level, required this.meaning, required this.target, required this.standing});
  final int level;
  final String meaning;
  final int target;
  final Standing standing;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final ev = standing.levels.where((e) => e.level == level).firstOrNull;
    final held = standing.level >= level;
    final isTarget = level == target;
    final threshold = (MasteryModel.thresholds[level]! * 100).round();
    final status = ev == null || ev.evidence < 0.5
        ? 'No answers yet'
        : '${(ev.accuracy * 100).round()}% right recently${ev.evidence < MasteryModel.minEvidence ? ' · need more answers' : ''}';
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: isTarget ? saffron : const Color(0xFFE8E2D6), width: isTarget ? 2 : 1),
      ),
      child: Row(children: [
        Container(
          width: 40,
          height: 40,
          alignment: Alignment.center,
          decoration: BoxDecoration(color: held ? levelColor(level) : levelColor(0), shape: BoxShape.circle),
          child: held
              ? Icon(Icons.check, color: level >= 3 ? Colors.white : ink)
              : Text('L$level', style: const TextStyle(fontWeight: FontWeight.w800)),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Text('${levelNames[level]} ', style: t.labelLarge?.copyWith(fontWeight: FontWeight.w800)),
              if (isTarget) const Text('Target', style: TextStyle(color: saffron, fontWeight: FontWeight.w700, fontSize: 12)),
            ]),
            Text(meaning),
            const SizedBox(height: 2),
            Text('$status · hold it with $threshold%${level == 1 ? ', answered fast' : ''}', style: t.bodySmall?.copyWith(color: Colors.black54)),
          ]),
        ),
      ]),
    );
  }
}
