// lib/domain/enums/muscle_compartment.dart

/// Toparlanma ve analizde kullanılan 6 ana kas bölgesi.
///
/// Sıra, eski `RecoveryMuscle` ile birebir aynıdır (UI `values` üzerinde
/// iterasyon yapar, Firestore doküman id'leri `name` alanını kullanır).
enum MuscleRegion {
  chest('Göğüs'),
  back('Sırt'),
  shoulders('Omuz'),
  arms('Kol'),
  core('Karın'),
  legs('Bacak');

  const MuscleRegion(this.label);

  /// Türkçe görünen ad.
  final String label;
}

/// 18 kas kompartımanı (biyomekanik alt bölge; 6 ana grup altında).
///
/// Sıra ve `firestoreKey` değerleri kalıcı veride kullanılır; yeni
/// kompartımanlar yalnızca sona eklenir.
enum MuscleCompartment {
  upperChest(
    region: MuscleRegion.chest,
    firestoreKey: 'upper_chest',
    label: 'Üst Göğüs',
  ),
  midChest(
    region: MuscleRegion.chest,
    firestoreKey: 'mid_chest',
    label: 'Orta Göğüs',
  ),
  lowerChest(
    region: MuscleRegion.chest,
    firestoreKey: 'lower_chest',
    label: 'Alt Göğüs',
  ),
  anteriorDeltoid(
    region: MuscleRegion.shoulders,
    firestoreKey: 'anterior_deltoid',
    label: 'Ön Omuz',
  ),
  lateralDeltoid(
    region: MuscleRegion.shoulders,
    firestoreKey: 'lateral_deltoid',
    label: 'Yan Omuz',
  ),
  posteriorDeltoid(
    region: MuscleRegion.shoulders,
    firestoreKey: 'posterior_deltoid',
    label: 'Arka Omuz',
  ),
  lats(
    region: MuscleRegion.back,
    firestoreKey: 'lats',
    label: 'Kanat (Lats)',
  ),
  upperBackTraps(
    region: MuscleRegion.back,
    firestoreKey: 'upper_back_traps',
    label: 'Üst Sırt / Trapez',
  ),
  lowerBack(
    region: MuscleRegion.back,
    firestoreKey: 'lower_back',
    label: 'Bel',
  ),
  biceps(
    region: MuscleRegion.arms,
    firestoreKey: 'biceps',
    label: 'Biseps',
  ),
  triceps(
    region: MuscleRegion.arms,
    firestoreKey: 'triceps',
    label: 'Triseps',
  ),
  forearms(
    region: MuscleRegion.arms,
    firestoreKey: 'forearms',
    label: 'Ön Kol',
  ),
  quads(
    region: MuscleRegion.legs,
    firestoreKey: 'quads',
    label: 'Quadriceps',
  ),
  hamstrings(
    region: MuscleRegion.legs,
    firestoreKey: 'hamstrings',
    label: 'Hamstrings',
  ),
  glutes(
    region: MuscleRegion.legs,
    firestoreKey: 'glutes',
    label: 'Kalça',
  ),
  calves(
    region: MuscleRegion.legs,
    firestoreKey: 'calves',
    label: 'Baldır',
  ),
  core(
    region: MuscleRegion.core,
    firestoreKey: 'core',
    label: 'Karın',
  ),

  /// Biyomekanik Yük ve Toparlanma Modeli ile eklendi: lateral fleksiyon /
  /// anti-rotasyon torkları sagital karından (`core`) ayrı izlenir.
  obliques(
    region: MuscleRegion.core,
    firestoreKey: 'obliques',
    label: 'Oblik',
  );

  const MuscleCompartment({
    required this.region,
    required this.firestoreKey,
    required this.label,
  });

  /// Bağlı olduğu ana bölge.
  final MuscleRegion region;

  /// Firestore / kalıcı veri anahtarı (snake_case). Değiştirilmemelidir.
  final String firestoreKey;

  /// Türkçe görünen ad.
  final String label;

  // Kompartımana özgü MEV / doyum / temel toparlanma süresi eşikleri:
  // `lib/domain/data/compartment_thresholds.dart` (`threshold` uzantısı).

  static final Map<String, MuscleCompartment> _byFirestoreKey = {
    for (final c in MuscleCompartment.values) c.firestoreKey: c,
  };

  /// `firestoreKey`'den kompartımana çevirir; bilinmeyen anahtar için `null`.
  static MuscleCompartment? fromFirestoreKey(String key) =>
      _byFirestoreKey[key];
}

extension MuscleRegionCompartments on MuscleRegion {
  /// Bu bölgeye ait kompartımanlar (`MuscleCompartment.values` sırasıyla).
  List<MuscleCompartment> get compartments => [
        for (final c in MuscleCompartment.values)
          if (c.region == this) c,
      ];
}
