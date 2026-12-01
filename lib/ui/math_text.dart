import 'package:flutter/material.dart';

import '../domain/fraction.dart' show minus;

final _frac = RegExp(r'\{(-?)(?:(\d+) )?([\d?]+)/([\d?]+)\}');

/// Renders prompt markup: plain text with stacked fractions.
/// `{3/4}` fraction, `{2 1/3}` mixed number, `{-3/4}` negative, `{?/8}` blank.
class MathText extends StatelessWidget {
  const MathText(this.markup, {super.key, this.style, this.textAlign = TextAlign.start});

  final String markup;
  final TextStyle? style;
  final TextAlign textAlign;

  @override
  Widget build(BuildContext context) {
    final s = style ?? DefaultTextStyle.of(context).style;
    final spans = <InlineSpan>[];
    var last = 0;
    for (final m in _frac.allMatches(markup)) {
      if (m.start > last) spans.add(TextSpan(text: markup.substring(last, m.start)));
      spans.add(WidgetSpan(
        alignment: PlaceholderAlignment.middle,
        child: FractionView(
          negative: m.group(1) == '-',
          whole: m.group(2),
          numerator: m.group(3)!,
          denominator: m.group(4)!,
          style: s,
        ),
      ));
      last = m.end;
    }
    if (last < markup.length) spans.add(TextSpan(text: markup.substring(last)));
    return Semantics(
      label: spokenMath(markup),
      excludeSemantics: true,
      child: Text.rich(TextSpan(style: s, children: spans), textAlign: textAlign),
    );
  }
}

/// Markup read aloud: "{2 1/3}" -> "2 and 1 over 3", "−" -> "minus".
String spokenMath(String markup) => markup
    .replaceAllMapped(_frac, (m) => '${m[1] == '-' ? 'minus ' : ''}${m[2] == null ? '' : '${m[2]} and '}${m[3] == '?' ? 'blank' : m[3]} over ${m[4]}')
    .replaceAll(minus, 'minus ')
    .replaceAll(RegExp(r'\s+'), ' ')
    .trim();

class FractionView extends StatelessWidget {
  const FractionView({super.key, required this.numerator, required this.denominator, this.whole, this.negative = false, required this.style});

  final String numerator;
  final String denominator;
  final String? whole;
  final bool negative;
  final TextStyle style;

  @override
  Widget build(BuildContext context) {
    final size = style.fontSize ?? 16;
    final small = style.copyWith(fontSize: size * 0.78, height: 1.05);
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: size * 0.08, vertical: size * 0.1),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          if (negative) Text(minus, style: style),
          if (whole != null) Padding(padding: EdgeInsets.only(right: size * 0.12), child: Text(whole!, style: style)),
          IntrinsicWidth(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(numerator, style: small, textAlign: TextAlign.center),
                Container(height: (size / 14).clamp(1.2, 2.5), color: style.color ?? Colors.black, margin: EdgeInsets.symmetric(vertical: size * 0.04)),
                Text(denominator, style: small, textAlign: TextAlign.center),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
