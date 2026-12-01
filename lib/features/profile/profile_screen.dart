import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/providers.dart';
import '../../app/theme.dart';
import '../../platform/save_file.dart';
import '../../ui/labels.dart';
import 'learner_form.dart';

class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = Theme.of(context).textTheme;
    final learner = ref.watch(learnerProvider).value;
    final learners = ref.watch(learnersProvider).value ?? const [];
    final cur = ref.watch(curriculumProvider).value;
    final attempts = ref.watch(attemptsProvider).value ?? const [];
    if (learner == null || cur == null) return const Center(child: Text('Set up your profile on the Today tab first.'));
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 32),
      children: [
        Text('Me', style: t.headlineSmall?.copyWith(fontWeight: FontWeight.w800)),
        const SizedBox(height: 12),
        Card(
          clipBehavior: Clip.antiAlias,
          child: ExpansionTile(
            shape: const Border(),
            leading: CircleAvatar(backgroundColor: teal, foregroundColor: Colors.white, child: Text(learner.name.characters.first.toUpperCase())),
            title: Text(learner.name, style: t.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
            subtitle: Text('${placeLabel(learner, cur)}\n${attempts.length} answer${attempts.length == 1 ? '' : 's'} so far'),
            childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            children: [LearnerForm(key: ValueKey(learner.id), existing: learner, submitLabel: 'Save changes')],
          ),
        ),
        if (learners.length > 1) ...[
          const SizedBox(height: 18),
          Text('Switch learner', style: t.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
          for (final l in learners.where((l) => l.id != learner.id))
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.person_outline),
              title: Text(l.name),
              subtitle: Text(placeLabel(l, cur)),
              onTap: () => ref.read(repoProvider).switchLearner(l.id),
            ),
        ],
        const SizedBox(height: 8),
        TextButton.icon(
          onPressed: () => showDialog<void>(
            context: context,
            builder: (c) => AlertDialog(
              title: const Text('Add a learner'),
              content: SizedBox(width: 420, child: SingleChildScrollView(child: LearnerForm(submitLabel: 'Add', onDone: () => Navigator.of(c).pop()))),
            ),
          ),
          icon: const Icon(Icons.person_add_alt),
          label: const Text('Add another learner (for brothers, sisters, classmates)'),
        ),
        const SizedBox(height: 18),
        Text('Backup', style: t.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
        const SizedBox(height: 6),
        const Text('Your progress lives only on this device. Save a backup file to move it to another device or to share it with a teacher.'),
        const SizedBox(height: 10),
        Row(children: [
          Expanded(
            child: OutlinedButton.icon(
              icon: const Icon(Icons.download),
              label: const Text('Save backup'),
              onPressed: () async {
                final json = await ref.read(repoProvider).exportLearner(learner.id);
                final date = DateTime.now().toIso8601String().substring(0, 10);
                final where = await saveTextFile('mathme-${learner.name.replaceAll(RegExp(r'[^A-Za-z0-9]'), '')}-$date.json', json);
                if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Saved: $where')));
              },
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: OutlinedButton.icon(
              icon: const Icon(Icons.upload_file),
              label: const Text('Restore backup'),
              onPressed: () async {
                final picked = await FilePicker.pickFiles(type: FileType.custom, allowedExtensions: const ['json']);
                if (picked.isEmpty) return;
                try {
                  final bytes = await picked.single.readAsBytes();
                  final added = await ref.read(repoProvider).importBackup(utf8.decode(bytes));
                  if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Restored. $added new answers added.')));
                } on FormatException catch (e) {
                  if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Could not read that file: ${e.message}')));
                }
              },
            ),
          ),
        ]),
        const SizedBox(height: 24),
        Text('About', style: t.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
        const SizedBox(height: 6),
        const Text(
          'MathMe maps your practice onto your syllabus. Chapter lists come from the official textbooks. '
          'Practice is ready for: number facts; Samacheer Kalvi Grade 6 Term III (Fractions, Integers); NIOS Level C (Integers). '
          'More chapters are being added.\n\nNo account, no ads, no tracking. Nothing leaves this device unless you save a backup.',
        ),
      ],
    );
  }
}
