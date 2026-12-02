// lib/domain/services/recovery_calculator.dart
//
// Doza-Bağlı Kas Toparlanma ve Yeterli Uyaran Modeli ("Biyomekanik Yük ve
// Toparlanma Modeli" raporu, bölüm 3). Her alt kompartıman i için:
//
//   F_i(0)    = min(1, F_prev + MLI_i / MLI_sat_i)          akut yorgunluk
//   R_i(0)    = 100 × (1 − F_i(0))                          anlık toparlanma %
//   τ_req_i   = τ_base_i × F_i(0)^0.80                      tam toparlanma (sa)
//   p         = clamp(t / τ_req_i, 0, 1)
//   R_i(t)    = 100 × (1 − F_i(0) × (1 − p)^1.8)        hızlı başlayan eğri
//   Yeterli   ⇔ MLI_i ≥ MLI_MEV_i
//
// F_prev, kompartımanın önceki seanstan taşıdığı artık yorgunluktur:
// `F_prev = F_önceki(0) × (1 − p_önceki)^1.8` (bkz. `recovery_curve.dart`).

import 'dart:math' as math;

import 'package:calisthenics_app/domain/data/compartment_thresholds.dart';
import 'package:calisthenics_app/domain/enums/muscle_compartment.dart';
import 'package:calisthenics_app/domain/models/mli_models.dart';
import 'package:calisthenics_app/domain/models/muscle_recovery.dart';
import 'package:calisthenics_app/domain/services/mli_calculator.dart';
import 'package:calisthenics_app/domain/services/muscle_key_mapper.dart';
import 'package:calisthenics_app/domain/services/recovery_curve.dart';

export 'package:calisthenics_app/domain/services/recovery_curve.dart';

/// RIR varsayılanı: bilgi yoksa "optimal hipertrofi" kabul edilir.
const double kDefaultRir = 2.0;

/// `τ_req = τ_base × F^0.80` üssü.
const double kRecoveryFatigueExponent = 0.80;

// ─── Kapalı form denklemler ───────────────────────────────────────────────────

/// Seans sonu akut yorgunluk kesri `F_i(0) = min(1, F_prev + MLI_i / MLI_sat_i)`.
double acuteFatigue({
  required MuscleCompartment compartment,
  required double load,
  double previousFatigue = 0.0,
}) {
  final dose = math.max(0.0, load) / compartment.threshold.saturationMli;
  return math.min(1.0, math.max(0.0, previousFatigue) + dose);
}

/// Doza bağlı tam toparlanma süresi `τ_req = τ_base × F^0.80` (saat).
double requiredRecoveryHours(MuscleCompartment compartment, double fatigue) {
  if (fatigue <= 0) return 0.0;
  return compartment.threshold.baseRecoveryHours *
      math.pow(math.min(1.0, fatigue), kRecoveryFatigueExponent);
}

/// `t` saat sonra kalan yorgunluk `F(0) × (1 − recoveryFraction)`,
/// `recoveryFraction = 1 − (1 − clamp(t / τ_req, 0, 1))^1.8`.
double residualFatigue({
  required double fatigue,
  required double requiredHours,
  required double elapsedHours,
}) =>
    residualFatigueOnCurve(
      fatigue: fatigue,
      requiredHours: requiredHours,
      elapsedHours: elapsedHours,
    );

/// `t` saat sonraki toparlanma yüzdesi
/// `R(t) = 100 × (1 − F(0) × (1 − recoveryFraction))`.
double recoveryPercentAt({
  required double fatigue,
  required double requiredHours,
  required double elapsedHours,
}) {
  return 100 *
      (1 -
          residualFatigue(
            fatigue: fatigue,
            requiredHours: requiredHours,
            elapsedHours: elapsedHours,
          ));
}

/// "Yeterli Çalıştı": seans kompartıman MLI'ı `MLI_MEV` eşiğine ulaştı mı?
bool isSufficientStimulus(MuscleCompartment compartment, double load) =>
    load >= compartment.threshold.mevMli;

// ─── RIR ortalamaları (gösterim) ──────────────────────────────────────────────

/// Kas bazında (eski bölge anahtarlarıyla), yük ağırlıklı ortalama RIR hesaplar.
Map<String, double> calculateWorkoutMuscleRir(
  List<ExerciseWorkoutEntry> entries,
) {
  final weightedRir = <String, double>{};
  final totalLoad = <String, double>{};

  for (final entry in entries) {
    for (final set in entry.sets) {
      final setLoad = calculateMuscleLoad(exercise: entry.exercise, set: set);
      final rir = effectiveRir(set);
      setLoad.forEach((muscle, load) {
        weightedRir[muscle] = (weightedRir[muscle] ?? 0) + load * rir;
        totalLoad[muscle] = (totalLoad[muscle] ?? 0) + load;
      });
    }
  }

  final result = <String, double>{};
  totalLoad.forEach((muscle, load) {
    if (load > 0) {
      result[muscle] = (weightedRir[muscle] ?? 0) / load;
    }
  });
  return result;
}

/// Kompartıman bazında, yük ağırlıklı ortalama RIR hesaplar.
Map<MuscleCompartment, double> calculateWorkoutCompartmentRir(
  List<ExerciseWorkoutEntry> entries,
) {
  final weightedRir = <MuscleCompartment, double>{};
  final totalLoad = <MuscleCompartment, double>{};

  for (final entry in entries) {
    for (final set in entry.sets) {
      final rir = effectiveRir(set);
      calculateCompartmentLoad(exercise: entry.exercise, set: set)
          .forEach((c, load) {
        weightedRir[c] = (weightedRir[c] ?? 0) + load * rir;
        totalLoad[c] = (totalLoad[c] ?? 0) + load;
      });
    }
  }

  final result = <MuscleCompartment, double>{};
  totalLoad.forEach((c, load) {
    if (load > 0) result[c] = (weightedRir[c] ?? 0) / load;
  });
  return result;
}

// ─── Kompartıman kayıtları ────────────────────────────────────────────────────

/// Bir kas kompartımanının son antrenmanı ve doza bağlı toparlanma durumu.
class CompartmentRecoveryRecord {
  const CompartmentRecoveryRecord({
    required this.compartment,
    required this.lastTrainedAt,
    required this.recoveryHours,
    required this.averageRir,
    required this.load,
    this.fatigue = 1.0,
    this.sufficientStimulus = false,
  });

  final MuscleCompartment compartment;
  final DateTime lastTrainedAt;

  /// Doza bağlı tam toparlanma süresi `τ_req` (saat).
  final double recoveryHours;
  final double averageRir;

  /// Son seansta kompartımanın aldığı MLI (`MLI_i`).
  final double load;

  /// Seans sonu akut yorgunluk `F(0)` (0–1). Eski kayıtlarda alan yoksa 1.0
  /// kabul edilir; bu durumda toparlanma eski doğrusal modelle aynıdır.
  final double fatigue;

  /// Son seansta `MLI_i ≥ MLI_MEV` sağlandı mı ("Yeterli Çalıştı").
  final bool sufficientStimulus;

  DateTime get readyAt =>
      lastTrainedAt.add(Duration(minutes: (recoveryHours * 60).round()));

  double _elapsedHours(DateTime now) =>
      now.difference(lastTrainedAt).inMinutes / 60.0;

  /// 0.0 – 1.0 arası toparlanma oranı (`R(t) / 100`).
  double progressAt(DateTime now) =>
      recoveryPercentAt(
        fatigue: fatigue,
        requiredHours: recoveryHours,
        elapsedHours: _elapsedHours(now),
      ) /
      100;

  /// [now] anında taşınan artık yorgunluk.
  double residualFatigueAt(DateTime now) => residualFatigue(
        fatigue: fatigue,
        requiredHours: recoveryHours,
        elapsedHours: _elapsedHours(now),
      );

  bool isReadyAt(DateTime now) => !now.isBefore(readyAt);

  Duration remainingAt(DateTime now) {
    final remaining = readyAt.difference(now);
    return remaining.isNegative ? Duration.zero : remaining;
  }
}

/// Tamamlanan seanstan kompartıman bazlı doza bağlı toparlanma kayıtları
/// üretir.
///
/// * Yük alan (MLI_i > 0) her kompartıman kayda girer; düşük doz kısa süre ve
///   yüksek anlık toparlanma üretir (tek hareketle %0'a çakılma olmaz).
/// * [previous] verilirse kompartımanın [completedAt] anındaki artık
///   yorgunluğu `F_prev` olarak eklenir.
/// * [compartmentRir] yalnızca gösterim (ortalama RIR) içindir; RIR'ın
///   etkisi MLI'a zaten `e^(−0.14 × RIR)` ile yansır.
Map<MuscleCompartment, CompartmentRecoveryRecord> buildCompartmentRecovery({
  required Map<MuscleCompartment, double> compartmentLoad,
  Map<MuscleCompartment, double> compartmentRir = const {},
  required DateTime completedAt,
  double defaultRir = kDefaultRir,
  Map<MuscleCompartment, CompartmentRecoveryRecord> previous = const {},
}) {
  final records = <MuscleCompartment, CompartmentRecoveryRecord>{};
  compartmentLoad.forEach((c, load) {
    if (load <= 0) return;
    final prev = previous[c]?.residualFatigueAt(completedAt) ?? 0.0;
    final fatigue = acuteFatigue(
      compartment: c,
      load: load,
      previousFatigue: prev,
    );
    records[c] = CompartmentRecoveryRecord(
      compartment: c,
      lastTrainedAt: completedAt,
      recoveryHours: requiredRecoveryHours(c, fatigue),
      averageRir: compartmentRir[c] ?? defaultRir,
      load: load,
      fatigue: fatigue,
      sufficientStimulus: isSufficientStimulus(c, load),
    );
  });
  return records;
}

/// Kompartıman kayıtlarından 6 ana bölge için kayıt türetir.
///
/// * Bölgenin hazır olma zamanı = en geç toparlanan kompartımanın zamanı
///   (`lastTrainedAt`, `recoveryHours` ve `fatigue` o kompartımandan alınır).
/// * `averageRir` kayıttaki kompartımanların yük ağırlıklı ortalamasıdır.
/// * `load` kayıttaki kompartıman yüklerinin toplamıdır.
Map<RecoveryMuscle, MuscleRecoveryRecord> regionRecoveryFromCompartments(
  Map<MuscleCompartment, CompartmentRecoveryRecord> compartments,
) {
  final latest = <MuscleRegion, CompartmentRecoveryRecord>{};
  final loads = <MuscleRegion, double>{};
  final rirWeighted = <MuscleRegion, double>{};

  for (final record in compartments.values) {
    final region = record.compartment.region;
    final current = latest[region];
    if (current == null || record.readyAt.isAfter(current.readyAt)) {
      latest[region] = record;
    }
    loads[region] = (loads[region] ?? 0) + record.load;
    rirWeighted[region] =
        (rirWeighted[region] ?? 0) + record.load * record.averageRir;
  }

  final result = <RecoveryMuscle, MuscleRecoveryRecord>{};
  for (final region in MuscleRegion.values) {
    final record = latest[region];
    if (record == null) continue;
    final load = loads[region]!;
    result[region] = MuscleRecoveryRecord(
      muscle: region,
      lastTrainedAt: record.lastTrainedAt,
      recoveryHours: record.recoveryHours,
      averageRir: load > 0 ? rirWeighted[region]! / load : record.averageRir,
      load: load,
      fatigue: record.fatigue,
    );
  }
  return result;
}

/// Tamamlanan seanstan, ana bölge (6 grup) bazlı toparlanma kayıtları üretir.
/// Firestore `muscle_recovery/{bölge}` yazımı bu çıktıyı kullanır.
///
/// Hesap kompartıman seviyesinde yapılır ([buildCompartmentRecovery]) ve
/// bölgeye [regionRecoveryFromCompartments] ile indirgenir.
///
/// * [compartmentLoad]/[compartmentRir] verilirse doğrudan kullanılır
///   (en doğru sonuç).
/// * Verilmezse [muscleLoad] anahtarları [splitLoad] ile kompartımanlara
///   açılır; eski bölge anahtarları (`chest`, `legs` …) sabit
///   [kLegacyRegionSplit] oranlarıyla bölünür. Her kompartımanın RIR'ı, onu
///   besleyen anahtarların yük ağırlıklı RIR ortalamasıdır.
Map<RecoveryMuscle, MuscleRecoveryRecord> buildSessionRecovery({
  required Map<String, double> muscleLoad,
  required Map<String, double> muscleRir,
  required DateTime completedAt,
  double defaultRir = kDefaultRir,
  Map<MuscleCompartment, double>? compartmentLoad,
  Map<MuscleCompartment, double>? compartmentRir,
}) {
  Map<MuscleCompartment, double> loads;
  Map<MuscleCompartment, double> rirs;

  if (compartmentLoad != null) {
    loads = compartmentLoad;
    rirs = compartmentRir ?? const {};
  } else {
    loads = <MuscleCompartment, double>{};
    final rirWeighted = <MuscleCompartment, double>{};
    muscleLoad.forEach((key, load) {
      if (load <= 0) return;
      final rir = muscleRir[key] ?? defaultRir;
      splitLoad({key: load}).loads.forEach((c, part) {
        loads[c] = (loads[c] ?? 0) + part;
        rirWeighted[c] = (rirWeighted[c] ?? 0) + part * rir;
      });
    });
    rirs = {
      for (final e in loads.entries)
        if (e.value > 0) e.key: rirWeighted[e.key]! / e.value,
    };
  }

  final compartmentRecords = buildCompartmentRecovery(
    compartmentLoad: loads,
    compartmentRir: rirs,
    completedAt: completedAt,
    defaultRir: defaultRir,
  );
  return regionRecoveryFromCompartments(compartmentRecords);
}

// ─── Ardışık seans birleştirmesi ──────────────────────────────────────────────

/// Önceki kaydın gelen seans anındaki artık yorgunluğu yeni dozla toplanır:
/// `F = min(1, F_prev + F_yeni)`. Önceki kayıt tamamen toparlandıysa `null`
/// döner (yeni kayıt aynen kullanılır).
///
/// `F_yeni = min(1, MLI_i / MLI_sat_i)` olduğundan sonuç, raporun
/// `min(1, F_prev + MLI_i / MLI_sat_i)` ifadesiyle aynıdır.
double? _mergedFatigue({
  required double residual,
  required double incomingFatigue,
}) {
  if (residual <= 0) return null;
  return math.min(1.0, residual + incomingFatigue);
}

/// Bölge kaydı birleştirme (eski sürümler için yazılan bölge dokümanları).
///
/// Süre, gelen kaydın süresinden aynı `F^0.80` ilişkisiyle ölçeklenir.
MuscleRecoveryRecord mergeRecovery(
  MuscleRecoveryRecord? existing,
  MuscleRecoveryRecord incoming,
) {
  if (existing == null) return incoming;
  final fatigue = _mergedFatigue(
    residual: existing.residualFatigueAt(incoming.lastTrainedAt),
    incomingFatigue: incoming.fatigue,
  );
  if (fatigue == null) return incoming;
  final hours = incoming.fatigue > 0
      ? incoming.recoveryHours *
          math.pow(fatigue / incoming.fatigue, kRecoveryFatigueExponent)
      : incoming.recoveryHours;
  return MuscleRecoveryRecord(
    muscle: incoming.muscle,
    lastTrainedAt: incoming.lastTrainedAt,
    recoveryHours: hours.toDouble(),
    averageRir: math.min(existing.averageRir, incoming.averageRir),
    load: incoming.load,
    fatigue: fatigue,
  );
}

/// Kompartıman kaydı birleştirme: `F(0) = min(1, F_prev + MLI_i / MLI_sat_i)`
/// ve `τ_req = τ_base × F(0)^0.80` yeniden hesaplanır. `load` ve
/// "Yeterli Çalıştı" durumu yeni seansa aittir.
CompartmentRecoveryRecord mergeCompartmentRecovery(
  CompartmentRecoveryRecord? existing,
  CompartmentRecoveryRecord incoming,
) {
  if (existing == null) return incoming;
  final fatigue = _mergedFatigue(
    residual: existing.residualFatigueAt(incoming.lastTrainedAt),
    incomingFatigue: incoming.fatigue,
  );
  if (fatigue == null) return incoming;
  return CompartmentRecoveryRecord(
    compartment: incoming.compartment,
    lastTrainedAt: incoming.lastTrainedAt,
    recoveryHours: requiredRecoveryHours(incoming.compartment, fatigue),
    averageRir: math.min(existing.averageRir, incoming.averageRir),
    load: incoming.load,
    fatigue: fatigue,
    sufficientStimulus: incoming.sufficientStimulus,
  );
}
