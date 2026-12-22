// lib/presentation/providers/workout_history_provider.dart

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:calisthenics_app/core/local_storage/workout_history_storage.dart';
import 'package:calisthenics_app/core/local_storage/workout_summary_storage.dart';
import 'package:calisthenics_app/data/services/firestore_service.dart';
import 'package:calisthenics_app/domain/models/workout_session_summary.dart';
import 'package:calisthenics_app/domain/services/streak_stats.dart';

/// Tamamlanan seansların cihazdaki kayıtları (çevrimdışı-öncelikli).
final workoutHistoryStorageProvider = Provider<WorkoutHistoryStorage>(
  (ref) => WorkoutHistoryStorage(),
);
final workoutSummaryStorageProvider = Provider<WorkoutSummaryStorage>(
  (ref) => WorkoutSummaryStorage(),
);

/// Bu provider, Firestore'daki `users/{uid}/workout_sessions` koleksiyonunu
/// tarihe göre azalan (en yeniden en eskiye) canlı bir Stream olarak dinler.
final workoutHistoryProvider =
    StreamProvider<List<WorkoutSessionSummary>>((ref) {
  final firestoreService = ref.watch(firestoreServiceProvider);
  return firestoreService.getWorkoutSessionsStream();
});

/// Yalnızca cihazdaki kayıtlar. Bulut geçmişi her değiştiğinde yeniden okunur;
/// okunamayan dosya boş kabul edilir.
final localWorkoutsProvider =
    FutureProvider.autoDispose<List<RecordedWorkout>>((ref) async {
  ref.watch(workoutHistoryProvider);
  final historyStorage = ref.watch(workoutHistoryStorageProvider);
  final summaryStorage = ref.watch(workoutSummaryStorageProvider);

  Future<List<T>> read<T>(Future<List<T>> Function() load) async {
    try {
      return await load();
    } catch (_) {
      return const [];
    }
  }

  return [
    ...(await read(historyStorage.loadSessions))
        .map(RecordedWorkout.fromHistory),
    ...(await read(summaryStorage.loadSummaries))
        .map(RecordedWorkout.fromSummary),
  ];
});

/// Bulut + cihaz: kayıtlı tüm antrenmanlar, en yeni önce. Profil'deki seri ve
/// Seri ekranı aynı listeyi kullanır.
///
/// Gösterilecek kayıt varken bulut beklenmez; hiç kayıt yokken bulut hâlâ
/// yükleniyorsa ya da hata verdiyse bu durum aynen iletilir (yanlışlıkla
/// "antrenman yok" denmez).
final recordedWorkoutsProvider =
    Provider.autoDispose<AsyncValue<List<RecordedWorkout>>>((ref) {
  final cloud = ref.watch(workoutHistoryProvider);
  final local = ref.watch(localWorkoutsProvider);
  if (!local.hasValue && !local.hasError) return const AsyncValue.loading();

  final merged = mergeRecordedWorkouts([
    ...?cloud.valueOrNull?.map(RecordedWorkout.fromSession),
    ...?local.valueOrNull,
  ]);
  if (merged.isEmpty && !cloud.hasValue) {
    return cloud.hasError
        ? AsyncValue.error(cloud.error!, cloud.stackTrace ?? StackTrace.empty)
        : const AsyncValue.loading();
  }
  return AsyncValue.data(merged);
});

/// Ana Sayfa ve Profil'in gösterdiği güncel seri (kayıt yoksa 0).
final currentStreakProvider = Provider.autoDispose<int>((ref) {
  final workouts = ref.watch(recordedWorkoutsProvider).valueOrNull ?? const [];
  return calculateStreakFromDates([for (final w in workouts) w.completedAt]);
});
