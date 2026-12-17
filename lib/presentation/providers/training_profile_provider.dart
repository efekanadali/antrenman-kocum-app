// lib/presentation/providers/training_profile_provider.dart

import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:calisthenics_app/data/repositories/fake_exercise_repository.dart';
import 'package:calisthenics_app/domain/models/user_training_profile.dart';
import 'package:calisthenics_app/domain/services/program_generator_service.dart';

/// `SharedPreferences` anahtarı (JSON).
const String kTrainingProfileStorageKey = 'user_training_profile';

/// Seviye testi profili. Test yapılmadıysa `null`. Açılışta yerelden geri
/// yüklenir (offline-first); provider uygulama boyunca canlı kalır.
class TrainingProfileNotifier extends Notifier<UserTrainingProfile?> {
  bool _userChanged = false;

  @override
  UserTrainingProfile? build() {
    Future.microtask(_loadFromStorage);
    return null;
  }

  Future<void> _loadFromStorage() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(kTrainingProfileStorageKey);
      if (raw == null || _userChanged) return;
      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) return;
      state = UserTrainingProfile.fromJson(decoded);
    } catch (_) {
      // Bozuk kayıt: profil yokmuş gibi devam edilir.
    }
  }

  Future<void> save(UserTrainingProfile profile) async {
    _userChanged = true;
    state = profile;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        kTrainingProfileStorageKey,
        jsonEncode(profile.toJson()),
      );
    } catch (_) {
      // Yazma hatası: profil bu oturum için bellekte kalır.
    }
  }
}

final trainingProfileProvider =
    NotifierProvider<TrainingProfileNotifier, UserTrainingProfile?>(
      TrainingProfileNotifier.new,
    );

/// 80 hareketlik katalog üzerinde çalışan program oluşturucu.
final programGeneratorProvider = Provider<ProgramGeneratorService>(
  (ref) => ProgramGeneratorService(
    catalog: FakeExerciseRepository.catalogExercises,
  ),
);
