// lib/domain/data/compartment_thresholds.dart
//
// "Biyomekanik Yük ve Toparlanma Modeli" raporundaki 18 alt kompartıman eşik
// tablosu (sabit referans). Değerler uygulamalı koçluk literatüründeki
// haftalık hacim eşikleri (MEV/MRV) ve kas grubu bazlı 24–72 sa toparlanma
// tahminlerinden türetilmiş başlangıç mühendislik sabitleridir.

import 'package:calisthenics_app/domain/enums/muscle_compartment.dart';

/// Bir alt kompartımanın seans eşikleri.
class CompartmentThreshold {
  const CompartmentThreshold({
    required this.mevMli,
    required this.saturationMli,
    required this.baseRecoveryHours,
  });

  /// `MLI_MEV`: tek seansta "Yeterli Çalıştı" sayılmak için gereken en az
  /// kompartıman MLI'ı.
  final double mevMli;

  /// `MLI_sat` (Session_Saturation_MLI): akut yorgunluğu 1.0'a (tam doyum)
  /// çıkaran seans kompartıman MLI'ı.
  final double saturationMli;

  /// `τ_base` (Base_Recovery_Hours): tam doyumdaki (F = 1) toparlanma süresi.
  final double baseRecoveryHours;
}

/// 18 alt kompartımanın eşik tablosu.
const Map<MuscleCompartment, CompartmentThreshold> kCompartmentThresholds = {
  // Göğüs
  MuscleCompartment.upperChest: CompartmentThreshold(
    mevMli: 28,
    saturationMli: 95,
    baseRecoveryHours: 48,
  ),
  MuscleCompartment.midChest: CompartmentThreshold(
    mevMli: 35,
    saturationMli: 124,
    baseRecoveryHours: 48,
  ),
  MuscleCompartment.lowerChest: CompartmentThreshold(
    mevMli: 28,
    saturationMli: 95,
    baseRecoveryHours: 48,
  ),
  // Sırt
  MuscleCompartment.lats: CompartmentThreshold(
    mevMli: 40,
    saturationMli: 140,
    baseRecoveryHours: 54,
  ),
  MuscleCompartment.upperBackTraps: CompartmentThreshold(
    mevMli: 34,
    saturationMli: 125,
    baseRecoveryHours: 42,
  ),
  MuscleCompartment.lowerBack: CompartmentThreshold(
    mevMli: 30,
    saturationMli: 105,
    baseRecoveryHours: 66,
  ),
  // Omuz
  MuscleCompartment.anteriorDeltoid: CompartmentThreshold(
    mevMli: 24,
    saturationMli: 90,
    baseRecoveryHours: 42,
  ),
  MuscleCompartment.lateralDeltoid: CompartmentThreshold(
    mevMli: 26,
    saturationMli: 95,
    baseRecoveryHours: 30,
  ),
  MuscleCompartment.posteriorDeltoid: CompartmentThreshold(
    mevMli: 24,
    saturationMli: 90,
    baseRecoveryHours: 30,
  ),
  // Kol
  MuscleCompartment.biceps: CompartmentThreshold(
    mevMli: 26,
    saturationMli: 95,
    baseRecoveryHours: 36,
  ),
  MuscleCompartment.triceps: CompartmentThreshold(
    mevMli: 28,
    saturationMli: 100,
    baseRecoveryHours: 38,
  ),
  MuscleCompartment.forearms: CompartmentThreshold(
    mevMli: 24,
    saturationMli: 95,
    baseRecoveryHours: 24,
  ),
  // Bacak
  MuscleCompartment.quads: CompartmentThreshold(
    mevMli: 60,
    saturationMli: 190,
    baseRecoveryHours: 66,
  ),
  MuscleCompartment.hamstrings: CompartmentThreshold(
    mevMli: 50,
    saturationMli: 160,
    baseRecoveryHours: 72,
  ),
  MuscleCompartment.glutes: CompartmentThreshold(
    mevMli: 55,
    saturationMli: 185,
    baseRecoveryHours: 56,
  ),
  MuscleCompartment.calves: CompartmentThreshold(
    mevMli: 55,
    saturationMli: 195,
    baseRecoveryHours: 28,
  ),
  // Karın
  MuscleCompartment.core: CompartmentThreshold(
    mevMli: 35,
    saturationMli: 125,
    baseRecoveryHours: 26,
  ),
  MuscleCompartment.obliques: CompartmentThreshold(
    mevMli: 28,
    saturationMli: 105,
    baseRecoveryHours: 26,
  ),
};

/// Kompartımanın eşikleri (tablo tüm kompartımanları kapsar).
extension CompartmentThresholdLookup on MuscleCompartment {
  CompartmentThreshold get threshold => kCompartmentThresholds[this]!;
}
