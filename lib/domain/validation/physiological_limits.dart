// lib/domain/validation/physiological_limits.dart
//
// Antrenman ve profil sayısal girişleri için fizyolojik alt/üst sınırlar.
// Arayüzdeki tüm alanlar bu aralıkları kullanır; hata metinleri de buradan
// üretilir, böylece set penceresi, program düzenleyici ve profil aynı dili
// konuşur.

/// Kapalı bir sayısal aralık ve hata mesajında kullanılacak adı.
class PhysiologicalRange {
  const PhysiologicalRange({
    required this.min,
    required this.max,
    required this.unit,
    required this.noun,
  });

  final double min;
  final double max;

  /// Birim (kg, cm, tekrar, saniye).
  final String unit;

  /// Hata mesajındaki nesne ("ağırlık", "boy", "tekrar sayısı"...).
  final String noun;

  bool contains(double value) => value >= min && value <= max;

  /// "Lütfen 0.5 – 500 kg arasında geçerli bir ağırlık girin"
  String get errorText =>
      'Lütfen ${formatLimit(min)} – ${formatLimit(max)} $unit arasında '
      'geçerli bir $noun girin';

  /// Değer aralıkta değilse hata metni, değilse `null`.
  /// `null` değer (ayrıştırılamayan giriş) de hata sayılır.
  String? validate(double? value) =>
      value != null && contains(value) ? null : errorText;
}

/// 500.0 → "500", 0.5 → "0.5".
String formatLimit(double value) => value == value.roundToDouble()
    ? value.toStringAsFixed(0)
    : value.toString();

/// Virgülü de kabul eden ondalık ayrıştırıcı; boş / geçersizse `null`.
double? parseDecimalInput(String text) {
  final cleaned = text.trim().replaceAll(',', '.');
  if (cleaned.isEmpty) return null;
  return double.tryParse(cleaned);
}

/// Fizyolojik aralıklar.
abstract final class PhysiologicalLimits {
  /// Saf dış ağırlık (α_BW = 0): 0 kg set yükünü (MLI) sıfırlar.
  static const externalLoadKg = PhysiologicalRange(
    min: 0.5,
    max: 500.0,
    unit: 'kg',
    noun: 'ağırlık',
  );

  /// Hibrit bileşik hareket (0 < α_BW < 1): gövde payı zaten yük üretir.
  static const hybridLoadKg = PhysiologicalRange(
    min: 0.0,
    max: 500.0,
    unit: 'kg',
    noun: 'ağırlık',
  );

  /// Kalistenik ek yük (yelek / kemer).
  static const extraWeightKg = PhysiologicalRange(
    min: 0.0,
    max: 150.0,
    unit: 'kg',
    noun: 'ekstra ağırlık',
  );

  /// Kişisel rekorda "ekstra ağırlık var" seçiliyse sıfırdan büyük olmalı.
  static const recordExtraWeightKg = PhysiologicalRange(
    min: 0.5,
    max: 150.0,
    unit: 'kg',
    noun: 'ekstra ağırlık',
  );

  static const bodyWeightKg = PhysiologicalRange(
    min: 30.0,
    max: 250.0,
    unit: 'kg',
    noun: 'vücut ağırlığı',
  );

  static const heightCm = PhysiologicalRange(
    min: 100.0,
    max: 250.0,
    unit: 'cm',
    noun: 'boy',
  );

  static const reps = PhysiologicalRange(
    min: 1,
    max: 100,
    unit: 'tekrar',
    noun: 'tekrar sayısı',
  );

  /// İzometrik tutuş süresi.
  static const holdSeconds = PhysiologicalRange(
    min: 1,
    max: 600,
    unit: 'saniye',
    noun: 'süre',
  );

  /// Tekrar ya da süre aralığı.
  static PhysiologicalRange repsOrSeconds({required bool isTimed}) =>
      isTimed ? holdSeconds : reps;

  /// Program hedef yükü (boş bırakılabilir; girilirse bu aralıkta).
  static const targetLoadKg = externalLoadKg;
}

/// İsteğe bağlı hedef yük alanı: boşsa geçerli (`null`), doluysa
/// [PhysiologicalLimits.targetLoadKg] aralığında olmalı.
String? validateOptionalTargetLoad(String text) {
  final cleaned = text.toLowerCase().replaceAll('kg', '').trim();
  if (cleaned.isEmpty) return null;
  return PhysiologicalLimits.targetLoadKg.validate(parseDecimalInput(cleaned));
}
