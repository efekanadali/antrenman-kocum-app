// test/widgets/number_edit_sheet_test.dart
//
// Profil kilo / boy düzenleme penceresi: fizyolojik aralık dışında Kaydet
// pasif kalır ve hata gösterilir.

import 'package:calisthenics_app/domain/validation/physiological_limits.dart';
import 'package:calisthenics_app/presentation/widgets/body_measurement_sheet.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

NumberEditResult? _result;

Future<void> _open(
  WidgetTester tester, {
  required String unit,
  required PhysiologicalRange range,
}) async {
  _result = null;
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: Builder(
          builder: (context) => TextButton(
            onPressed: () async {
              _result = await showNumberEditSheet(
                context,
                title: 'Kilo',
                unit: unit,
                initial: 70,
                min: range.min,
                max: range.max,
              );
            },
            child: const Text('open'),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('open'));
  await tester.pumpAndSettle();
}

bool _saveEnabled(WidgetTester tester) => tester
    .widget<ElevatedButton>(
      find.descendant(
        of: find.byKey(const ValueKey('body-measurement-save')),
        matching: find.byType(ElevatedButton),
      ),
    )
    .enabled;

void main() {
  testWidgets('Vücut ağırlığı 30–250 kg: 1000000 kg reddedilir', (
    tester,
  ) async {
    await _open(tester, unit: 'kg', range: PhysiologicalLimits.bodyWeightKg);
    final input = find.byKey(const ValueKey('body-measurement-input'));
    expect(_saveEnabled(tester), isTrue);

    await tester.enterText(input, '1000000');
    await tester.pump();
    expect(
      tester.widget<TextField>(input).controller!.text.length,
      lessThanOrEqualTo(6),
    );
    expect(
      find.text('Lütfen 30 – 250 kg arasında geçerli bir değer girin'),
      findsOneWidget,
    );
    expect(_saveEnabled(tester), isFalse);

    await tester.enterText(input, '29');
    await tester.pump();
    expect(_saveEnabled(tester), isFalse);

    await tester.enterText(input, '82,5');
    await tester.pump();
    expect(_saveEnabled(tester), isTrue);
    await tester.tap(find.text('Kaydet'));
    await tester.pumpAndSettle();
    expect(_result!.value, 82.5);
  });

  testWidgets('Boy 100–250 cm', (tester) async {
    await _open(tester, unit: 'cm', range: PhysiologicalLimits.heightCm);
    final input = find.byKey(const ValueKey('body-measurement-input'));
    await tester.enterText(input, '99');
    await tester.pump();
    expect(_saveEnabled(tester), isFalse);
    await tester.enterText(input, '180');
    await tester.pump();
    expect(_saveEnabled(tester), isTrue);
  });
}
