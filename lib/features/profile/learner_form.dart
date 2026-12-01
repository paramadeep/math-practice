import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/providers.dart';
import '../../data/db.dart';
import '../../domain/curriculum.dart';
import '../../ui/labels.dart';

/// Name, board, grade and term. Used for the first start and for edits.
class LearnerForm extends ConsumerStatefulWidget {
  const LearnerForm({super.key, this.existing, this.onDone, this.submitLabel = 'Start'});
  final LearnerRow? existing;
  final VoidCallback? onDone;
  final String submitLabel;

  @override
  ConsumerState<LearnerForm> createState() => _LearnerFormState();
}

class _LearnerFormState extends ConsumerState<LearnerForm> {
  late final TextEditingController _name = TextEditingController(text: widget.existing?.name ?? '');
  late String _board = widget.existing?.board ?? 'tn';
  late int _grade = widget.existing?.grade ?? 6;
  late int _term = widget.existing?.term ?? currentTnTerm(DateTime.now());
  late int _minutes = widget.existing?.dailyMinutes ?? 60;
  bool _saving = false;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  List<int> _terms(Curriculum c) {
    final g = c.board(_board).grades.where((g) => g.grade == _grade).firstOrNull;
    final terms = g?.books.map((b) => b.term).where((t) => t > 0).toList() ?? const <int>[];
    return terms;
  }

  void _pickBoard(Curriculum c, String id) {
    setState(() {
      _board = id;
      final grades = c.board(id).grades.map((g) => g.grade).toList();
      if (!grades.contains(_grade)) _grade = grades.reduce((a, b) => (a - _grade).abs() <= (b - _grade).abs() ? a : b);
      _fixTerm(c);
    });
  }

  void _fixTerm(Curriculum c) {
    final terms = _terms(c);
    if (terms.isEmpty) {
      _term = 0;
    } else if (!terms.contains(_term)) {
      _term = terms.contains(currentTnTerm(DateTime.now())) ? currentTnTerm(DateTime.now()) : terms.first;
    }
  }

  Future<void> _save(Curriculum c) async {
    setState(() => _saving = true);
    _fixTerm(c);
    await ref.read(repoProvider).saveLearner(
          id: widget.existing?.id,
          name: _name.text.trim().isEmpty ? 'Learner' : _name.text.trim(),
          board: _board,
          grade: _grade,
          term: _term,
          dailyMinutes: _minutes,
        );
    if (mounted) setState(() => _saving = false);
    widget.onDone?.call();
  }

  @override
  Widget build(BuildContext context) {
    final cur = ref.watch(curriculumProvider);
    return cur.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => Text('Could not load the syllabus: $e'),
      data: (c) {
        final board = c.board(_board);
        final terms = _terms(c);
        final label = Theme.of(context).textTheme.titleSmall;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: _name,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(labelText: 'Your name or nickname', border: OutlineInputBorder()),
            ),
            const SizedBox(height: 20),
            Text('Syllabus', style: label),
            const SizedBox(height: 8),
            SegmentedButton<String>(
              segments: [for (final b in c.boards) ButtonSegment(value: b.id, label: Text(b.name))],
              selected: {_board},
              onSelectionChanged: (s) => _pickBoard(c, s.first),
            ),
            const SizedBox(height: 4),
            Text(board.fullName, style: Theme.of(context).textTheme.bodySmall),
            const SizedBox(height: 20),
            Text(_board == 'nios' ? 'Level' : 'Grade', style: label),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final g in board.grades)
                  ChoiceChip(
                    label: Text(g.label),
                    selected: g.grade == _grade,
                    onSelected: (_) => setState(() {
                      _grade = g.grade;
                      _fixTerm(c);
                    }),
                  ),
              ],
            ),
            if (terms.isNotEmpty) ...[
              const SizedBox(height: 20),
              Text('Term now', style: label),
              const SizedBox(height: 8),
              SegmentedButton<int>(
                segments: [for (final t in terms) ButtonSegment(value: t, label: Text('Term ${romanTerm[t]}'))],
                selected: {terms.contains(_term) ? _term : terms.first},
                onSelectionChanged: (s) => setState(() => _term = s.first),
              ),
            ],
            const SizedBox(height: 20),
            Text('Practice each day', style: label),
            const SizedBox(height: 8),
            SegmentedButton<int>(
              segments: [for (final m in const [20, 30, 45, 60]) ButtonSegment(value: m, label: Text('$m min'))],
              selected: {_minutes},
              onSelectionChanged: (s) => setState(() => _minutes = s.first),
            ),
            const SizedBox(height: 4),
            Text('In 10-minute workouts.', style: Theme.of(context).textTheme.bodySmall),
            const SizedBox(height: 24),
            FilledButton(onPressed: _saving ? null : () => _save(c), child: Text(widget.submitLabel)),
          ],
        );
      },
    );
  }
}
