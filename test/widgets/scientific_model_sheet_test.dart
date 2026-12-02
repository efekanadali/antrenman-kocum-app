// test/widgets/scientific_model_sheet_test.dart

import 'package:calisthenics_app/presentation/widgets/scientific_model_sheet.dart';
import 'package:calisthenics_app/presentation/widgets/ui/ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('reference note renders its text', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(body: ReferenceNote(kRecoveryReferenceNote)),
      ),
    );
    expect(find.text(kRecoveryReferenceNote), findsOneWidget);
    expect(find.byIcon(Icons.info_outline_rounded), findsOneWidget);
  });

  testWidgets('scientific model sheet opens with methodology points',
      (tester) async {
    tester.view.physicalSize = const Size(1000, 2400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () => showScientificModelSheet(context),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('scientific-model-sheet')), findsOneWidget);
    expect(find.text('Bilimsel Model ve Referanslar'), findsOneWidget);
    expect(find.textContaining('Muscular Load Index (MLI)'), findsOneWidget);
    expect(find.textContaining('popülasyon ortalamalarına'), findsOneWidget);
    expect(find.textContaining('yaş, antrenman deneyimi'), findsOneWidget);
    expect(find.textContaining('tıbbi tavsiye yerine geçmez'), findsOneWidget);
  });
}
