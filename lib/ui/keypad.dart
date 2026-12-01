import 'package:flutter/material.dart';

import '../app/theme.dart';
import '../domain/fraction.dart' show minus;

/// On-screen number pad. [fractions] adds the fraction bar and the space
/// used for mixed numbers ("2 1/3").
class Keypad extends StatelessWidget {
  const Keypad({super.key, required this.onKey, required this.onSubmit, required this.fractions, required this.canSubmit});

  final ValueChanged<String> onKey;
  final VoidCallback onSubmit;
  final bool fractions;
  final bool canSubmit;

  @override
  Widget build(BuildContext context) {
    Widget key(String label, String value, {Color? color, IconData? icon, int flex = 1, String? tooltip}) => Expanded(
          flex: flex,
          child: Padding(
            padding: const EdgeInsets.all(4),
            child: SizedBox(
              height: 54,
              child: Tooltip(
                message: tooltip ?? '',
                child: OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    padding: EdgeInsets.zero,
                    backgroundColor: color ?? Colors.white,
                    side: const BorderSide(color: Color(0xFFE1DACB)),
                  ),
                  onPressed: () => onKey(value),
                  child: icon != null ? Icon(icon, color: ink) : Text(label, style: const TextStyle(fontSize: 22, color: ink, fontWeight: FontWeight.w600)),
                ),
              ),
            ),
          ),
        );
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(children: [key('7', '7'), key('8', '8'), key('9', '9'), key('', 'back', icon: Icons.backspace_outlined, tooltip: 'Delete')]),
        Row(children: [key('4', '4'), key('5', '5'), key('6', '6'), fractions ? key('/', '/', tooltip: 'Fraction bar') : key(minus, '-', tooltip: 'Minus')]),
        Row(children: [key('1', '1'), key('2', '2'), key('3', '3'), fractions ? key('', ' ', icon: Icons.space_bar, tooltip: 'Space, for mixed numbers like 2 1/3') : key('0', '0')]),
        Row(children: [
          if (fractions) key(minus, '-', tooltip: 'Minus'),
          if (fractions) key('0', '0'),
          Expanded(
            flex: fractions ? 2 : 4,
            child: Padding(
              padding: const EdgeInsets.all(4),
              child: SizedBox(
                height: 54,
                child: FilledButton(onPressed: canSubmit ? onSubmit : null, child: const Text('Check')),
              ),
            ),
          ),
        ]),
      ],
    );
  }
}
