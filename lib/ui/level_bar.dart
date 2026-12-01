import 'package:flutter/material.dart';

import '../app/theme.dart';

/// Segments 1..maxLevel; filled up to [level]; the target segment has a
/// saffron outline. No red: a gap is "not yet", never "failed".
class LevelBar extends StatelessWidget {
  const LevelBar({super.key, required this.level, required this.target, required this.maxLevel, this.height = 10, this.faded = false});

  final int level;
  final int target;
  final int maxLevel;
  final double height;
  final bool faded;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        for (var i = 1; i <= maxLevel; i++) ...[
          if (i > 1) const SizedBox(width: 3),
          Expanded(
            child: Container(
              height: height,
              decoration: BoxDecoration(
                color: i <= level ? levelColor(i).withValues(alpha: faded ? 0.55 : 1) : levelColor(0),
                borderRadius: BorderRadius.circular(height),
                border: i == target ? Border.all(color: saffron, width: 2) : null,
              ),
            ),
          ),
        ],
      ],
    );
  }
}

/// Names of the ladder levels (same words as the map legend).
const levelNames = ['Not started', 'Recall', 'Procedure', 'Understand', 'Apply', 'Master'];

/// "L2" pill in the level's colour.
class LevelChip extends StatelessWidget {
  const LevelChip(this.level, {super.key, this.prefix = 'L'});
  final int level;
  final String prefix;

  @override
  Widget build(BuildContext context) {
    final dark = level >= 3;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(color: levelColor(level), borderRadius: BorderRadius.circular(8)),
      child: Text('$prefix$level', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12, color: dark ? Colors.white : ink)),
    );
  }
}
