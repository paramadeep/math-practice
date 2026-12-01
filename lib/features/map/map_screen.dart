import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/providers.dart';
import '../../app/theme.dart';

import '../../domain/curriculum.dart';
import '../../domain/mastery.dart';
import '../../domain/path.dart';
import '../../ui/labels.dart';
import '../../ui/level_bar.dart';

/// The syllabus as a map: every grade, term and chapter of the learner's
/// board, with the standing on each skill we can practise.
class MapScreen extends ConsumerWidget {
  const MapScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cur = ref.watch(curriculumProvider).value;
    final learner = ref.watch(learnerProvider).value;
    if (cur == null) return const Center(child: CircularProgressIndicator());
    if (learner == null) return const Center(child: Text('Set up your profile on the Today tab first.'));
    final standings = ref.watch(standingsProvider);
    final engine = ref.watch(pathEngineProvider)!;
    final place = placeOf(learner);
    final board = cur.board(learner.board);
    final t = Theme.of(context).textTheme;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 20, 16, 32),
      children: [
        Text('Your map', style: t.headlineSmall?.copyWith(fontWeight: FontWeight.w800)),
        Text(board.fullName, style: t.bodyMedium?.copyWith(color: Colors.black54)),
        const SizedBox(height: 12),
        const _Legend(),
        const SizedBox(height: 16),
        _ChapterCard(chapter: cur.foundations, standings: standings, engine: engine, place: place, expanded: true),
        // The learner's own grade first, then the others.
        for (final g in [...board.grades.where((g) => g.grade == learner.grade), ...board.grades.where((g) => g.grade != learner.grade)]) ...[
          const SizedBox(height: 18),
          Text(g.grade == learner.grade ? '${g.label} (your ${learner.board == 'nios' ? 'level' : 'grade'})' : g.label,
              style: t.titleLarge?.copyWith(fontWeight: FontWeight.w800, color: g.grade == learner.grade ? teal : ink)),
          for (final book in g.books) ...[
            if (book.term != 0 || g.books.length > 1)
              Padding(
                padding: const EdgeInsets.only(top: 10, bottom: 6),
                child: Row(children: [
                  Text(book.label, style: t.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
                  const SizedBox(width: 8),
                  if (g.grade == learner.grade && book.term == learner.term && book.term != 0) const _Tag('This term', teal),
                ]),
              )
            else
              const SizedBox(height: 8),
            for (final c in book.chapters.where((c) => c.skills.isNotEmpty)) ...[
              _ChapterCard(
                chapter: c,
                standings: standings,
                engine: engine,
                place: place,
                expanded: g.grade == learner.grade,
                note: _when(engine, c, place),
              ),
              const SizedBox(height: 8),
            ],
            if (book.chapters.any((c) => c.skills.isEmpty))
              Padding(
                padding: const EdgeInsets.only(bottom: 8, left: 4),
                child: Text(
                  'Practice coming soon: ${book.chapters.where((c) => c.skills.isEmpty).map((c) => '${c.number}. ${c.title}').join(' · ')}',
                  style: t.bodySmall?.copyWith(color: Colors.black54, height: 1.5),
                ),
              ),
          ],
        ],
        const SizedBox(height: 16),
        Text(board.source, style: t.bodySmall?.copyWith(color: Colors.black45)),
      ],
    );
  }

  String? _when(PathEngine engine, Chapter c, LearnerPlace p) {
    if (c.skills.isEmpty) return null;
    final s = c.skills.first;
    if (engine.taught(s, p)) return null;
    if (engine.upcoming(s, p)) return 'Later this year';
    return null;
  }
}

class _Legend extends StatelessWidget {
  const _Legend();

  @override
  Widget build(BuildContext context) {
    final small = Theme.of(context).textTheme.bodySmall;
    return Wrap(
      spacing: 10,
      runSpacing: 6,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        for (var l = 1; l <= 5; l++)
          Row(mainAxisSize: MainAxisSize.min, children: [
            Container(width: 14, height: 14, decoration: BoxDecoration(color: levelColor(l), borderRadius: BorderRadius.circular(4))),
            const SizedBox(width: 4),
            Text(levelNames[l], style: small),
          ]),
        Row(mainAxisSize: MainAxisSize.min, children: [
          Container(width: 14, height: 14, decoration: BoxDecoration(border: Border.all(color: saffron, width: 2), borderRadius: BorderRadius.circular(4))),
          const SizedBox(width: 4),
          Text('Target', style: small),
        ]),
      ],
    );
  }
}

class _Tag extends StatelessWidget {
  const _Tag(this.text, this.color);
  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
        decoration: BoxDecoration(color: color.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(8)),
        child: Text(text, style: TextStyle(color: color, fontWeight: FontWeight.w700, fontSize: 12)),
      );
}

class _ChapterCard extends StatelessWidget {
  const _ChapterCard({required this.chapter, required this.standings, required this.engine, required this.place, required this.expanded, this.note});
  final Chapter chapter;
  final Map<String, Standing> standings;
  final PathEngine engine;
  final LearnerPlace place;
  final bool expanded;
  final String? note;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final skills = chapter.skills;
    // Number facts not taught yet at this grade are shown, but not counted.
    final counted = chapter.board == '*' ? skills.where((s) => engine.taught(s, place)).toList() : skills;
    final later = skills.length - counted.length;
    final held = counted.where((s) => (standings[s.id]?.level ?? 0) >= targetFor(s, place)).length;
    final title = chapter.board == '*' ? chapter.title : '${chapter.number}. ${chapter.title}';
    if (skills.isEmpty) {
      return Card(
        child: ListTile(
          title: Text(title, style: t.titleMedium),
          subtitle: const Text('Practice coming soon'),
          trailing: const Icon(Icons.hourglass_empty, color: Colors.black26),
        ),
      );
    }
    return Card(
      clipBehavior: Clip.antiAlias,
      child: ExpansionTile(
        initiallyExpanded: expanded,
        shape: const Border(),
        title: Row(children: [
          Expanded(child: Text(title, style: t.titleMedium?.copyWith(fontWeight: FontWeight.w700))),
          if (note != null) _Tag(note!, saffron),
        ]),
        subtitle: Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Row(children: [
            for (final s in skills)
              Container(
                width: 16,
                height: 16,
                margin: const EdgeInsets.only(right: 3),
                decoration: BoxDecoration(
                  color: levelColor(standings[s.id]?.level ?? 0),
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
            const SizedBox(width: 8),
            Flexible(child: Text('$held of ${counted.length} at target${later > 0 ? ' · $later not taught yet' : ''}', style: t.bodySmall)),
          ]),
        ),
        children: [
          for (final s in skills)
            _SkillRow(
              skill: s,
              standing: standings[s.id] ?? Standing.empty(s.id),
              target: targetFor(s, place),
              startsLater: s.isFoundation && !engine.taught(s, place) ? 'From ${startLabel(s.targets.first, place.board)}' : null,
            ),
        ],
      ),
    );
  }
}

class _SkillRow extends StatelessWidget {
  const _SkillRow({required this.skill, required this.standing, required this.target, this.startsLater});
  final Skill skill;
  final Standing standing;
  final int target;
  final String? startsLater;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      onTap: () => context.push('/skill/${skill.id}'),
      title: Text(skill.title),
      subtitle: Padding(
        padding: const EdgeInsets.only(top: 6),
        child: startsLater != null && !standing.started
            ? Text(startsLater!, style: const TextStyle(color: Colors.black54))
            : LevelBar(level: standing.level, target: target, maxLevel: skill.maxLevel, height: 8, faded: standing.faded),
      ),
      trailing: Row(mainAxisSize: MainAxisSize.min, children: [
        if (standing.faded) const Tooltip(message: 'Was higher before: needs review', child: Icon(Icons.history, size: 18, color: saffron)),
        const SizedBox(width: 4),
        LevelChip(standing.level),
        const Icon(Icons.chevron_right),
      ]),
    );
  }
}

