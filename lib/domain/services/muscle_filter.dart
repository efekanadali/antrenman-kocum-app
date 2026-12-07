// lib/domain/services/muscle_filter.dart
//
// Kütüphane / favori filtreleri için kompartıman ağırlıklarına dayalı eşleme.

import 'package:calisthenics_app/domain/enums/muscle_compartment.dart';

/// Bir egzersizin bir bölgeyi / kompartımanı "hedeflediği" kabul edilen en
/// düşük ağırlık (toplam 1.00 içinde). Böylece %5'lik stabilizatör payları
/// (ör. şınavda kalça) filtre sonuçlarını kirletmez.
const double kMuscleFilterMinWeight = 0.10;

/// Bölgenin toplam ağırlığı.
double regionWeight(
  Map<MuscleCompartment, double> weights,
  MuscleRegion region,
) {
  var sum = 0.0;
  weights.forEach((c, w) {
    if (c.region == region) sum += w;
  });
  return sum;
}

bool targetsRegion(Map<MuscleCompartment, double> weights, MuscleRegion r) =>
    regionWeight(weights, r) >= kMuscleFilterMinWeight;

bool targetsCompartment(
  Map<MuscleCompartment, double> weights,
  MuscleCompartment c,
) =>
    (weights[c] ?? 0) >= kMuscleFilterMinWeight;

/// Hedeflenen bölgeler (ağırlığa göre azalan).
List<MuscleRegion> targetRegions(Map<MuscleCompartment, double> weights) {
  final regions = [
    for (final r in MuscleRegion.values)
      if (targetsRegion(weights, r)) r,
  ];
  regions.sort((a, b) {
    final byWeight = regionWeight(weights, b).compareTo(regionWeight(weights, a));
    return byWeight != 0 ? byWeight : a.index.compareTo(b.index);
  });
  return regions;
}

/// Bölge filtresinde (Hareketler ekranı) bir hareketin o bölgeye "odaklı"
/// sayılması için gereken en düşük aktivasyon payı.
const double kRegionFocusMinShare = 0.20;

/// Bölge, hareketin en yüksek aktivasyonlu ilk [kRegionFocusTopRank] grubu
/// arasındaysa yine de listelenir; ancak payı bu değerin altındaysa ihmal
/// edilebilir stabilizatör kabul edilip elenir.
const double kRegionFocusTopRankMinShare = 0.15;

/// "En yüksek ilk N kas grubu" kuralındaki N.
const int kRegionFocusTopRank = 2;

/// Kayan nokta toplamlarında (0.12 + 0.08 = 0.19999…) eşiği kaçırmamak için.
const double _kShareEpsilon = 1e-9;

/// Bölgenin hareketteki toplam aktivasyon payı (0–1; ağırlık toplamına
/// normalize edilir, katalogda toplam zaten 1.00'dır).
double regionShare(
  Map<MuscleCompartment, double> weights,
  MuscleRegion region,
) {
  var total = 0.0;
  for (final w in weights.values) {
    total += w;
  }
  if (total <= 0) return 0;
  return regionWeight(weights, region) / total;
}

/// Hareket seçili bölgeye odaklı mı? (Hareketler ekranı bölge filtresi)
///
/// * Bölge payı ≥ [kRegionFocusMinShare] ise `true`, VEYA
/// * Bölge, aktivasyon sırasına göre ilk [kRegionFocusTopRank] grup içindeyse
///   `true` — ancak payı < [kRegionFocusTopRankMinShare] ise hariç.
///
/// Böylece şınav / barfiks gibi karnı yalnızca dengeleyici olarak kullanan
/// hareketler "Karın" filtresinde listelenmez.
bool isRegionFocus(
  Map<MuscleCompartment, double> weights,
  MuscleRegion region,
) {
  final share = regionShare(weights, region);
  if (share + _kShareEpsilon >= kRegionFocusMinShare) return true;
  if (share + _kShareEpsilon < kRegionFocusTopRankMinShare) return false;
  // Eşit paylar aynı sırayı paylaşır (yarışma sıralaması).
  final higher = MuscleRegion.values
      .where(
        (r) => r != region && regionShare(weights, r) > share + _kShareEpsilon,
      )
      .length;
  return higher < kRegionFocusTopRank;
}

/// Seçili bölgelerin hareketteki toplam aktivasyon payı (sıralama anahtarı).
double selectedRegionsShare(
  Map<MuscleCompartment, double> weights,
  Set<MuscleRegion> regions,
) {
  var sum = 0.0;
  for (final r in regions) {
    sum += regionShare(weights, r);
  }
  return sum;
}

/// Hareketler ekranı bölge filtresi: bölgeler [isRegionFocus] ile, alt
/// kompartımanlar [targetsCompartment] ile eşlenir; seçilen HER bölge /
/// kompartıman sağlanmalıdır.
bool matchesRegionFocusFilter(
  Map<MuscleCompartment, double> weights, {
  Set<MuscleRegion> regions = const {},
  Set<MuscleCompartment> compartments = const {},
}) {
  for (final r in regions) {
    if (!isRegionFocus(weights, r)) return false;
  }
  for (final c in compartments) {
    if (!targetsCompartment(weights, c)) return false;
  }
  return true;
}

/// Hareketleri seçili bölgelerin aktivasyon payına göre azalan sıralar.
/// Bölge seçili değilse liste olduğu gibi döner; eşit paylarda mevcut
/// (varsayılan) sıra korunur.
List<T> sortByRegionShare<T>(
  List<T> items,
  Set<MuscleRegion> regions,
  Map<MuscleCompartment, double> Function(T item) weightsOf,
) {
  if (regions.isEmpty) return List<T>.of(items);
  final indexed = [
    for (var i = 0; i < items.length; i++)
      (i, items[i], selectedRegionsShare(weightsOf(items[i]), regions)),
  ];
  indexed.sort((a, b) {
    final byShare = b.$3.compareTo(a.$3);
    return byShare != 0 ? byShare : a.$1.compareTo(b.$1);
  });
  return [for (final e in indexed) e.$2];
}

/// Seçili bölge ve kompartımanlara göre eşleme.
///
/// * Seçim yoksa her egzersiz eşleşir.
/// * [matchAll] `true` ise seçilen HER bölge/kompartıman hedeflenmelidir;
///   `false` ise herhangi biri yeterlidir.
bool matchesMuscleFilter(
  Map<MuscleCompartment, double> weights, {
  Set<MuscleRegion> regions = const {},
  Set<MuscleCompartment> compartments = const {},
  bool matchAll = true,
}) {
  if (regions.isEmpty && compartments.isEmpty) return true;
  final checks = [
    for (final r in regions) targetsRegion(weights, r),
    for (final c in compartments) targetsCompartment(weights, c),
  ];
  return matchAll ? checks.every((m) => m) : checks.any((m) => m);
}
