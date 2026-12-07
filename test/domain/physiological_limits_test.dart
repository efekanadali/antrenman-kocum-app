// test/domain/physiological_limits_test.dart
//
// Antrenman ve profil girişlerindeki fizyolojik alt/üst sınırlar.

import 'package:calisthenics_app/domain/validation/physiological_limits.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('Aralıklar istenen değerlerde', () {
    expect(PhysiologicalLimits.externalLoadKg.min, 0.5);
    expect(PhysiologicalLimits.externalLoadKg.max, 500.0);
    expect(PhysiologicalLimits.hybridLoadKg.min, 0.0);
    expect(PhysiologicalLimits.hybridLoadKg.max, 500.0);
    expect(PhysiologicalLimits.extraWeightKg.max, 150.0);
    expect(PhysiologicalLimits.bodyWeightKg.min, 30.0);
    expect(PhysiologicalLimits.bodyWeightKg.max, 250.0);
    expect(PhysiologicalLimits.heightCm.min, 100.0);
    expect(PhysiologicalLimits.heightCm.max, 250.0);
    expect(PhysiologicalLimits.repsOrSeconds(isTimed: false).max, 100);
    expect(PhysiologicalLimits.repsOrSeconds(isTimed: true).max, 600);
  });

  test('Hata metni ve sınır değerleri', () {
    const range = PhysiologicalLimits.externalLoadKg;
    expect(
      range.errorText,
      'Lütfen 0.5 – 500 kg arasında geçerli bir ağırlık girin',
    );
    expect(range.validate(0.5), isNull);
    expect(range.validate(500), isNull);
    expect(range.validate(0), range.errorText);
    expect(range.validate(500.1), range.errorText);
    expect(range.validate(1000000), range.errorText);
    expect(range.validate(null), range.errorText);
  });

  test('parseDecimalInput virgülü kabul eder', () {
    expect(parseDecimalInput('62,5'), 62.5);
    expect(parseDecimalInput(' 40 '), 40.0);
    expect(parseDecimalInput(''), isNull);
    expect(parseDecimalInput('abc'), isNull);
  });

  test('İsteğe bağlı hedef yük: boş geçerli, aralık dışı hata', () {
    expect(validateOptionalTargetLoad(''), isNull);
    expect(validateOptionalTargetLoad('62.5 kg'), isNull);
    expect(validateOptionalTargetLoad('100000'), isNotNull);
    expect(validateOptionalTargetLoad('0'), isNotNull);
  });
}
