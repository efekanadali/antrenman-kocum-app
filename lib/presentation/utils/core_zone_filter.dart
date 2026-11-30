// lib/presentation/utils/core_zone_filter.dart
//
// Hareket kütüphanesindeki "Karın" filtresinin Karın / Oblik alt ayrımı.
//
// Biyomekanik modelde karın tek kompartımandır (`MuscleCompartment.core`) ve
// MLI ağırlıkları bu ayrımdan ETKİLENMEZ. Alt bölge yalnızca harita ve
// filtre içindir: oblik (yan karın / anti-rotasyon / yana bükülme) ağırlıklı
// hareketler aşağıdaki listede tutulur.

import 'package:calisthenics_app/domain/enums/muscle_compartment.dart';
import 'package:calisthenics_app/domain/models/exercise_database.dart';
import 'package:calisthenics_app/domain/models/workout_session_summary.dart';
import 'package:calisthenics_app/domain/services/recovery_calculator.dart';
import 'package:calisthenics_app/domain/services/muscle_filter.dart';
import 'package:calisthenics_app/presentation/widgets/ui/anatomical_muscle_map.dart';

/// Obliği belirgin çalıştıran hareketler (anti-rotasyon, yan plank, rotasyonel
/// stabilizasyon, bacak kaldırma varyasyonları).
const Set<String> kObliqueExerciseIds = {
  'side_plank',
  'pallof_press',
  'single_arm_dumbbell_row',
  'one_arm_pull_up',
  'hanging_leg_raise',
  'ab_wheel_rollout',
};

/// Karın orta hattını (rectus abdominis) değil, yalnızca obliği öne çıkaran
/// hareketler; "Karın" alt filtresinde listelenmez.
const Set<String> kObliqueOnlyExerciseIds = {
  'side_plank',
  'pallof_press',
  'single_arm_dumbbell_row',
  'one_arm_pull_up',
};

/// Hareket bu karın alt bölgesini hedefliyor mu?
bool targetsCoreZone(
  String exerciseId,
  Map<MuscleCompartment, double> weights,
  CoreZone zone,
) {
  switch (zone) {
    case CoreZone.obliques:
      return kObliqueExerciseIds.contains(exerciseId);
    case CoreZone.abs:
      return targetsCompartment(weights, MuscleCompartment.core) &&
          !kObliqueOnlyExerciseIds.contains(exerciseId);
  }
}

/// Seçili alt bölgelerden herhangi biri hedefleniyorsa `true` (seçim yoksa
/// her hareket eşleşir).
bool matchesCoreZones(
  String exerciseId,
  Map<MuscleCompartment, double> weights,
  Set<CoreZone> zones,
) {
  if (zones.isEmpty) return true;
  return zones.any((z) => targetsCoreZone(exerciseId, weights, z));
}

/// Katalog adı (küçük harf) → hareket id'si; seans kayıtları hareket adını
/// tutar (`exercisesDone`).
final Map<String, String> _catalogIdByName = {
  for (final e in exerciseCatalog.entries)
    e.value.name.trim().toLowerCase(): e.key,
};

/// Seans kaydındaki hareketlerden (ad veya id) en az biri oblik ağırlıklı mı?
bool sessionHitsObliques(Iterable<String> exercisesDone) {
  for (final raw in exercisesDone) {
    final key = raw.trim();
    final id = kObliqueExerciseIds.contains(key)
        ? key
        : _catalogIdByName[key.toLowerCase()];
    if (id != null && kObliqueExerciseIds.contains(id)) return true;
  }
  return false;
}

/// Obliklerin toparlanma kaydı: oblik hareket içeren en son seanstan
/// türetilir (süre, karın kompartımanının boyut katsayısı ve o kaydın RIR
/// ortalamasıyla hesaplanır). Oblik hareket yoksa `null` → "Hazır".
///
/// Yalnızca gösterim içindir; biyomekanik model ve MLI değişmez.
CompartmentRecoveryRecord? obliqueRecoveryFrom(
  Iterable<WorkoutSessionSummary> sessions, {
  CompartmentRecoveryRecord? coreRecord,
}) {
  WorkoutSessionSummary? latest;
  for (final s in sessions) {
    if (!sessionHitsObliques(s.exercisesDone)) continue;
    if (latest == null || s.completedAt.isAfter(latest.completedAt)) {
      latest = s;
    }
  }
  if (latest == null) return null;
  final rir = coreRecord?.averageRir ?? 2.0;
  return CompartmentRecoveryRecord(
    compartment: MuscleCompartment.core,
    lastTrainedAt: latest.completedAt,
    recoveryHours: compartmentRecoveryHours(MuscleCompartment.core, rir),
    averageRir: rir,
    load: latest.load.compartments[MuscleCompartment.core] ?? 0,
  );
}
