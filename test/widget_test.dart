import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mathme/app/app.dart';
import 'package:mathme/app/providers.dart';

void main() {
  testWidgets('first start shows the welcome form', (tester) async {
    // No learner yet. The database itself is covered by test/data.
    await tester.pumpWidget(ProviderScope(
      overrides: [
        learnerProvider.overrideWith((ref) => Stream.value(null)),
        learnersProvider.overrideWith((ref) => Stream.value(const [])),
      ],
      child: const MathMeApp(),
    ));
    for (var i = 0; i < 40 && find.text('Start').evaluate().isEmpty; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
      await tester.pump();
    }
    expect(find.text('MathMe'), findsOneWidget);
    expect(find.text('Samacheer Kalvi'), findsOneWidget);
    expect(find.text('NIOS'), findsOneWidget);
    expect(find.widgetWithText(FilledButton, 'Start'), findsOneWidget);
  });
}
