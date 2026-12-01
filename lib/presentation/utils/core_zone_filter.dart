// lib/presentation/utils/core_zone_filter.dart
//
// Hareket kütüphanesindeki "Karın" filtresinin Karın / Oblik alt ayrımı.
//
// Biyomekanik modelde karın iki kompartımandır: Karın (`core`, sagital
// fleksiyon / anti-ekstansiyon) ve Oblik (`obliques`, lateral fleksiyon /
// anti-rotasyon). Alt filtre doğrudan bu kompartıman ağırlıklarını kullanır.

import 'package:calisthenics_app/domain/enums/muscle_compartment.dart';
import 'package:calisthenics_app/domain/services/muscle_filter.dart';
import 'package:calisthenics_app/presentation/widgets/ui/anatomical_muscle_map.dart';

/// Hareket bu karın alt bölgesini hedefliyor mu? (kompartıman ağırlığı
/// ≥ [kMuscleFilterMinWeight])
bool targetsCoreZone(
  String exerciseId,
  Map<MuscleCompartment, double> weights,
  CoreZone zone,
) {
  switch (zone) {
    case CoreZone.obliques:
      return targetsCompartment(weights, MuscleCompartment.obliques);
    case CoreZone.abs:
      return targetsCompartment(weights, MuscleCompartment.core);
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
