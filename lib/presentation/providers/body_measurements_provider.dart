// lib/presentation/providers/body_measurements_provider.dart

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:calisthenics_app/data/services/firestore_service.dart';

/// Kullanıcının girdiği vücut çevresi ölçüleri (cm).
enum BodyMeasurement {
  waist('Bel Çevresi', 'profile_waist_cm', 'waistCm'),
  chest('Göğüs Çevresi', 'profile_chest_cm', 'chestCm'),
  shoulders('Omuz Çevresi', 'profile_shoulder_cm', 'shoulderCm'),
  arm('Kol Çevresi', 'profile_arm_cm', 'armCm'),
  thigh('Bacak / Uyluk Çevresi', 'profile_thigh_cm', 'thighCm');

  const BodyMeasurement(this.label, this.prefsKey, this.firestoreKey);

  /// Türkçe görünen ad.
  final String label;

  /// `SharedPreferences` anahtarı (double, cm).
  final String prefsKey;

  /// Firestore `users/{uid}` profil belgesindeki alan adı.
  final String firestoreKey;
}

/// Vücut çevresi ölçüleri: `SharedPreferences`'ta saklanır, Firestore profil
/// belgesine (varsa) `syncUserProfile` ile birleştirilir. Profil ve Sporcu
/// Profili ekranları aynı durumu izlediği için kayıt anında iki ekrana da
/// yansır. Girilmemiş ölçü haritada yer almaz.
class BodyMeasurementsNotifier extends Notifier<Map<BodyMeasurement, double>> {
  final Set<BodyMeasurement> _touched = {};

  @override
  Map<BodyMeasurement, double> build() {
    Future.microtask(_load);
    return const {};
  }

  Future<void> _load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final loaded = <BodyMeasurement, double>{};
      for (final m in BodyMeasurement.values) {
        final v = prefs.getDouble(m.prefsKey);
        if (v != null && v > 0) loaded[m] = v;
      }
      // Yükleme sırasında kullanıcı bir değer kaydettiyse onu ezme.
      final current = state;
      loaded.removeWhere((m, _) => _touched.contains(m));
      for (final m in _touched) {
        final v = current[m];
        if (v != null) loaded[m] = v;
      }
      state = loaded;
    } catch (_) {
      // Okuma hatası: ölçüler boş görünür.
    }
  }

  /// [value] `null` ise ölçü silinir.
  Future<void> set(BodyMeasurement m, double? value) async {
    _touched.add(m);
    final next = {...state};
    if (value == null) {
      next.remove(m);
    } else {
      next[m] = value;
    }
    state = next;
    try {
      final prefs = await SharedPreferences.getInstance();
      if (value == null) {
        await prefs.remove(m.prefsKey);
      } else {
        await prefs.setDouble(m.prefsKey, value);
      }
    } catch (_) {
      // Yazma hatası: değer bu oturum için bellekte kalır.
    }
    try {
      await ref.read(firestoreServiceProvider).syncUserProfile({
        m.firestoreKey: value,
      });
    } catch (_) {
      // Ağ veya Firestore hatasında yerel veri korunur.
    }
  }
}

final bodyMeasurementsProvider =
    NotifierProvider<BodyMeasurementsNotifier, Map<BodyMeasurement, double>>(
      BodyMeasurementsNotifier.new,
    );
