// lib/domain/services/recovery_curve.dart
//
// Hızlı başlayan (concave) toparlanma eğrisi ve hazırbulunuşluk eşikleri.
//
// Rapordaki τ_base / MLI_sat tablosu ve τ_req = τ_base × F^0.80 aynen korunur;
// yalnızca τ_req boyunca iyileşmenin şekli değişir. ATP/glikojen ve sinirsel
// toparlanma ilk saatlerde hızlı olduğundan doğrusal `t / τ_req` yerine:
//
//   progress         = clamp(t / τ_req, 0, 1)
//   recoveryFraction = 1 − (1 − progress)^1.8
//   R(t)             = 100 × (1 − F(0) × (1 − recoveryFraction))
//
// t = τ_req anında yine %100'e ulaşılır; sürenin yarısında yorgunluğun
// ≈ %71'i (1 − 0.5^1.8) giderilmiş olur.

import 'dart:math' as math;

/// Concave toparlanma eğrisinin üssü.
const double kRecoveryCurveExponent = 1.8;

/// "Antrenmana Hazır" alt sınırı (%).
const int kReadyToTrainPercent = 80;

/// "Kısmi Toparlanma" alt sınırı (%); altı "Dinlenme Önerilir".
const int kPartialRecoveryPercent = 50;

/// Geçen sürenin τ_req'e oranından giderilen yorgunluk kesri (0–1).
double recoveryCurveFraction(double progress) {
  final p = progress.isNaN ? 0.0 : progress.clamp(0.0, 1.0).toDouble();
  return 1.0 - math.pow(1.0 - p, kRecoveryCurveExponent).toDouble();
}

/// `t` saat sonra kalan yorgunluk `F(0) × (1 − recoveryFraction)`.
double residualFatigueOnCurve({
  required double fatigue,
  required double requiredHours,
  required double elapsedHours,
}) {
  if (fatigue <= 0 || requiredHours <= 0) return 0.0;
  final progress = math.max(0.0, elapsedHours) / requiredHours;
  return fatigue * (1.0 - recoveryCurveFraction(progress));
}

/// Toparlanma yüzdesine göre antrenman hazırbulunuşluk durumu.
enum RecoveryReadiness {
  /// `≥ %80` — yeşil / optimal.
  ready('Antrenmana Hazır'),

  /// `%50 – %79` — sarı / orta.
  partial('Kısmi Toparlanma'),

  /// `< %50` — turuncu-kırmızı / yorgun.
  rest('Dinlenme Önerilir');

  const RecoveryReadiness(this.label);

  final String label;

  /// 0–100 arası yüzdeden durum (yuvarlanmış yüzde ile karşılaştırılır).
  static RecoveryReadiness fromPercent(num percent) {
    final p = percent.round();
    if (p >= kReadyToTrainPercent) return RecoveryReadiness.ready;
    if (p >= kPartialRecoveryPercent) return RecoveryReadiness.partial;
    return RecoveryReadiness.rest;
  }

  /// 0–1 arası orandan durum.
  static RecoveryReadiness fromProgress(double progress) =>
      fromPercent(progress * 100);
}
