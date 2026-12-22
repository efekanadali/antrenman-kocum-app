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
    await _restore();
    try {
      ref.read(trainingProfileLoadedProvider.notifier).state = true;
    } catch (_) {
      // Yükleme bitmeden provider kapatıldı.
    }
  }

  Future<void> _restore() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(kTrainingProfileStorageKey);
      if (raw == null || _userChanged) return;
      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) return;
      final restored = UserTrainingProfile.fromJson(decoded);
      final migrated = migrateLegacyProfile(restored);
      state = migrated;
      if (!identical(migrated, restored)) {
        await prefs.setString(
          kTrainingProfileStorageKey,
          jsonEncode(migrated.toJson()),
        );
      }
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

/// Eski 4 kademeli kaydı 6 kademeye taşır: test değerleri varsa rütbeler
/// yeni eşiklerle yeniden hesaplanır, yoksa ad eşlemesi
/// ([athleteRankFromJson]) korunur. Güncel kayıt olduğu gibi döner.
UserTrainingProfile migrateLegacyProfile(UserTrainingProfile profile) {
  if (!profile.isLegacyRankScale) return profile;
  final push = profile.pushUpReps;
  final pull = profile.pullUpReps;
  final plank = profile.plankSeconds;
  if (push != null && pull != null && plank != null) {
    final a = ProgramGeneratorService.assess(
      pushUps: push,
      pullUps: pull,
      plankSeconds: plank,
    );
    return UserTrainingProfile(
      environment: profile.environment,
      daysPerWeek: profile.daysPerWeek,
      goal: profile.goal,
      pushLevel: a.push,
      pullLevel: a.pull,
      coreLegsLevel: a.coreLegs,
      overallRank: a.overall,
      lastTestedAt: profile.lastTestedAt,
      pushUpReps: push,
      pullUpReps: pull,
      plankSeconds: plank,
    );
  }
  return UserTrainingProfile(
    environment: profile.environment,
    daysPerWeek: profile.daysPerWeek,
    goal: profile.goal,
    pushLevel: profile.pushLevel,
    pullLevel: profile.pullLevel,
    coreLegsLevel: profile.coreLegsLevel,
    overallRank: profile.overallRank,
    lastTestedAt: profile.lastTestedAt,
  );
}

/// Kayıtlı profil okundu mu? Okunmadan "test yapılmadı" denmez.
final trainingProfileLoadedProvider = StateProvider<bool>((ref) => false);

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
