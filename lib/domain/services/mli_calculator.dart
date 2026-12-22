import 'dart:math' as math;

import 'package:calisthenics_app/domain/data/compartment_thresholds.dart';
import 'package:calisthenics_app/domain/enums/muscle_compartment.dart';
import 'package:calisthenics_app/domain/models/mli_models.dart';

// ─── Birleşik Muscular Load Index (MLI) ───────────────────────────────────────
//
// "Biyomekanik Yük ve Toparlanma Modeli" raporundaki set başına formül:
//
//   MLI_set = K × ((W_ext + α_BW × BW) / BW) × Lf × N_eq^0.70 × e^(−0.14 × max(0, RIR))
//
//  * K = 10 ölçek sabiti (çıktıyı okunabilir 0–200 bandına oturtur),
//  * W_ext dış yük (kg), BW vücut ağırlığı (kg), α_BW bodyWeightRatio,
//  * Lf leverageFactor,
//  * N_eq: dinamikte tekrar, izometrikte `süre / κ_iso` (κ_iso = isoRefSec,
//    yoksa 3.5 sn),
//  * 0.70 hacim azalan verim üssü, 0.14 Helms–Zourdos RIR katsayısı.

/// Ölçek sabiti `K`.
const double kMliScale = 10.0;

/// Hacim azalan verim üssü.
const double kMliVolumeExponent = 0.70;

/// RIR şiddet çarpanının üstel katsayısı.
const double kMliRirDecay = 0.14;

/// Vücut ağırlığı bilinmiyorsa kullanılan tek referans (kg): MLI motoru,
/// program önizlemesi ve antrenman seansları bunu paylaşır.
const double kDefaultBodyWeightKg = 70.0;

/// Helms–Zourdos RIR şiddet çarpanı `e^(−0.14 × max(0, RIR))`
/// (RIR 0 → 1.000, 1 → 0.869, 2 → 0.756, 3 → 0.657, 4 → 0.571, 5 → 0.497).
double rirIntensityFactor(double rir) =>
    math.exp(-kMliRirDecay * math.max(0.0, rir));

/// Setin MLI formülünde kullanılan RIR değeri.
///
/// Süreli (izometrik) setlerde arayüz `rir` alanına "tükenişe kalan saniye"
/// yazar; bu değer dinamik RIR ölçeğine (0–4) normalize edilir:
/// ≤0 sn → 0, 1–3 sn → 2, 4–6 sn → 3, 7+ sn → 4.
double effectiveRir(WorkoutSet set) {
  if (set.durationInSeconds == null) {
    return set.rir.toDouble();
  }
  final secondsInReserve = set.rir;
  if (secondsInReserve <= 0) return 0.0;
  if (secondsInReserve <= 3) return 2.0;
  if (secondsInReserve <= 6) return 3.0;
  return 4.0;
}

/// Setin vücut ağırlığı (kg); bilinmiyorsa [kDefaultBodyWeightKg].
double setBodyWeightKg(WorkoutSet set) {
  final bw = set.bodyWeightKg;
  return (bw == null || bw <= 0) ? kDefaultBodyWeightKg : bw;
}

/// Setin dış yükü `W_ext` (kg): vücut geliştirmede kaldırılan toplam yük
/// (`loadKg`; çift dambıl/kabloda iki elin toplamı), kalistenikte ek yük
/// (`extraWeightKg`: yelek, kemer). İkisi de yoksa 0.
double setExternalWeightKg(WorkoutSet set) {
  final load = set.loadKg;
  if (load != null && load > 0) return load;
  return set.extraWeightKg > 0 ? set.extraWeightKg : 0.0;
}

/// Vücut ağırlığına normalize efektif yük `(W_ext + α_BW × BW) / BW`.
double effectiveLoadRatio({
  required Exercise exercise,
  required WorkoutSet set,
}) {
  final bw = setBodyWeightKg(set);
  return (setExternalWeightKg(set) + exercise.bodyWeightRatio * bw) / bw;
}

/// Dinamik–izometrik eşdeğer tekrar `N_eq`.
///
/// İzometrik harekette (veya süreli girilmiş sette) `süre / κ_iso`,
/// dinamikte tekrar sayısı.
double equivalentReps({required Exercise exercise, required WorkoutSet set}) {
  final duration = set.durationInSeconds;
  if (duration != null && (exercise.isIsometric || set.reps <= 0)) {
    return duration / (exercise.isoRefSec ?? kDefaultIsoRefSec);
  }
  if (exercise.isIsometric && duration == null) {
    // Süre bilinmeyen izometrik set: tekrar alanı saniye kabul edilir.
    return set.reps / (exercise.isoRefSec ?? kDefaultIsoRefSec);
  }
  return set.reps.toDouble();
}

/// Tek bir setin ham MLI skoru (kompartıman ağırlıklarıyla çarpılmadan önce).
double calculateSetMli({
  required Exercise exercise,
  required WorkoutSet set,
}) {
  final nEq = equivalentReps(exercise: exercise, set: set);
  if (nEq <= 0) return 0.0;
  return kMliScale *
      effectiveLoadRatio(exercise: exercise, set: set) *
      exercise.leverageFactor *
      math.pow(nEq, kMliVolumeExponent) *
      rirIntensityFactor(effectiveRir(set));
}

/// Tek bir setin kompartıman bazlı yükü: `setMli × kompartıman_ağırlığı`.
Map<MuscleCompartment, double> calculateCompartmentLoad({
  required Exercise exercise,
  required WorkoutSet set,
}) {
  final mli = calculateSetMli(exercise: exercise, set: set);
  return {
    for (final entry in exercise.compartments.entries)
      entry.key: mli * entry.value,
  };
}

/// Tüm antrenmandaki setleri kompartıman bazında toplar.
Map<MuscleCompartment, double> calculateWorkoutCompartmentLoad(
  List<ExerciseWorkoutEntry> entries,
) {
  final totals = <MuscleCompartment, double>{};
  for (final entry in entries) {
    for (final set in entry.sets) {
      calculateCompartmentLoad(exercise: entry.exercise, set: set)
          .forEach((c, value) {
        totals[c] = (totals[c] ?? 0) + value;
      });
    }
  }
  return totals;
}

/// Tek bir setin kas bazli dagilimini hesaplar.
///
/// Geriye dönük uyumlu görünüm: kompartıman yükleri 6 ana bölgeye toplanır ve
/// eski İngilizce bölge anahtarlarıyla (`chest`, `back`, `shoulders`, `arms`,
/// `core`, `legs`) döner. Mevcut ekranlar ve Firestore yazımları bu biçimi
/// kullanır.
Map<String, double> calculateMuscleLoad({
  required Exercise exercise,
  required WorkoutSet set,
}) {
  final mli = calculateSetMli(exercise: exercise, set: set);

  final result = <String, double>{};
  exercise.muscles.forEach((muscleName, weight) {
    result[muscleName] = mli * weight;
  });
  return result;
}

/// Tum antrenmandaki setleri kas bazinda (eski bölge anahtarlarıyla) toplar.
Map<String, double> calculateWorkoutLoad(List<ExerciseWorkoutEntry> entries) {
  final totals = <String, double>{};

  for (final entry in entries) {
    for (final set in entry.sets) {
      final setLoad = calculateMuscleLoad(exercise: entry.exercise, set: set);
      setLoad.forEach((muscleName, value) {
        totals[muscleName] = (totals[muscleName] ?? 0) + value;
      });
    }
  }

  return totals;
}

// ─── Yük Eşik Değerlendirmesi ─────────────────────────────────────────────────
//
// Sınıflandırma, rapordaki 18 alt kompartıman eşik tablosuna dayanır
// (`compartment_thresholds.dart`):
//   MLI_i <  MLI_MEV_i               → Yetersiz  (bakım / eşik altı)
//   MLI_MEV_i ≤ MLI_i ≤ MLI_sat_i    → Optimal   (etkili gelişim aralığı)
//   MLI_i >  MLI_sat_i               → Aşırı Yük (seans MRV aşımı)

enum MliStimulusLevel {
  understimulated,
  optimal,
  overload,
}

class MliEvaluation {
  const MliEvaluation({
    required this.level,
    required this.label,
    required this.description,
  });

  final MliStimulusLevel level;
  final String label;
  final String description;

  static const understimulated = MliEvaluation(
    level: MliStimulusLevel.understimulated,
    label: 'Yetersiz',
    description: 'Yeterli uyaran eşiğinin (MEV) altında; bakım düzeyi.',
  );

  static const optimal = MliEvaluation(
    level: MliStimulusLevel.optimal,
    label: 'Optimal',
    description: 'MEV ile seans doyum eşiği arasında; etkili gelişim aralığı.',
  );

  static const overload = MliEvaluation(
    level: MliStimulusLevel.overload,
    label: 'Aşırı Yük',
    description: 'Seans doyum eşiği aşıldı (seans MRV aşımı).',
  );

  static MliEvaluation of(MliStimulusLevel level) => switch (level) {
        MliStimulusLevel.understimulated => understimulated,
        MliStimulusLevel.optimal => optimal,
        MliStimulusLevel.overload => overload,
      };
}

/// Tek bir alt kompartımanın seans MLI'ını kendi eşikleriyle değerlendirir.
MliEvaluation evaluateCompartmentLoad(
  MuscleCompartment compartment,
  double load,
) {
  final t = compartment.threshold;
  if (load < t.mevMli) return MliEvaluation.understimulated;
  if (load <= t.saturationMli) return MliEvaluation.optimal;
  return MliEvaluation.overload;
}

/// Bir ana bölgenin durumunu alt kompartımanlarından türetir; böylece bölge
/// etiketi kompartıman etiketleriyle hiçbir zaman çelişmez:
///  * herhangi bir kompartıman doyum eşiğini aştıysa → Aşırı Yük,
///  * değilse herhangi biri MEV'e ulaştıysa → Optimal,
///  * aksi halde → Yetersiz.
///
/// [compartmentLoads] tüm seansın kompartıman yükleri olabilir; yalnızca
/// [region]'a ait olanlar dikkate alınır.
MliEvaluation evaluateRegionLoad(
  MuscleRegion region,
  Map<MuscleCompartment, double> compartmentLoads,
) {
  var level = MliStimulusLevel.understimulated;
  for (final c in region.compartments) {
    final current = evaluateCompartmentLoad(c, compartmentLoads[c] ?? 0).level;
    if (current == MliStimulusLevel.overload) return MliEvaluation.overload;
    if (current == MliStimulusLevel.optimal) level = MliStimulusLevel.optimal;
  }
  return MliEvaluation.of(level);
}
