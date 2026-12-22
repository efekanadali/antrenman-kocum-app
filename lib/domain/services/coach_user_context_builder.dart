// lib/domain/services/coach_user_context_builder.dart

import 'package:calisthenics_app/core/local_storage/workout_summary_storage.dart';
import 'package:calisthenics_app/domain/enums/muscle_compartment.dart';
import 'package:calisthenics_app/domain/models/coach_user_context.dart';
import 'package:calisthenics_app/domain/models/custom_program.dart';
import 'package:calisthenics_app/domain/models/muscle_recovery_state.dart';
import 'package:calisthenics_app/domain/models/user_training_profile.dart';
import 'package:calisthenics_app/domain/models/workout_session_summary.dart';
import 'package:calisthenics_app/domain/services/coach_assistant_service.dart';
import 'package:calisthenics_app/domain/services/exercise_mli_resolver.dart';
import 'package:calisthenics_app/domain/services/program_editor.dart';

final ExerciseMliResolver _resolver = ExerciseMliResolver();

CoachProgramDaySummary _summarizeDay(CustomProgramDay day) {
  final shares = <MuscleCompartment, double>{};
  final totalSets = day.exercises.fold(0, (sum, e) => sum + e.sets);
  if (totalSets > 0) {
    for (final e in day.exercises) {
      _resolver.build(e).compartments.forEach((c, w) {
        shares[c] = (shares[c] ?? 0) + w * e.sets / totalSets;
      });
    }
  }
  final first = day.exercises.isEmpty ? null : day.exercises.first;
  return CoachProgramDaySummary(
    name: day.name,
    exerciseCount: day.exercises.length,
    firstExercise: first == null
        ? null
        : '${first.exerciseName}: ${first.sets} set × ${first.value} '
            '${first.isTimed ? 'sn' : 'tekrar'}',
    compartmentShares: shares,
  );
}

/// Uygulamanın dağınık verisinden (ad, seviye testi, programlar, antrenman
/// geçmişi, toparlanma, vücut ölçüleri) tek bir [CoachUserContext] kurar.
///
/// [streakDays] uygulamanın ortak serisidir (bulut + cihaz kayıtları);
/// verilmezse yalnızca [sessions]'tan hesaplanır.
CoachUserContext buildCoachUserContext({
  required String displayName,
  required DateTime now,
  UserTrainingProfile? trainingProfile,
  List<CustomProgram> programs = const [],
  List<WorkoutSessionSummary> sessions = const [],
  MuscleRecoveryState recovery = const MuscleRecoveryState(),
  double? heightCm,
  double? weightKg,
  int? streakDays,
}) {
  // Aktif program: Program sekmesi ve Ana Sayfa ile aynı kural (en yeni).
  CustomProgram? active;
  for (final p in programs) {
    if (active == null || p.createdAt.isAfter(active.createdAt)) active = p;
  }

  WorkoutSessionSummary? last;
  for (final s in sessions) {
    if (last == null || s.completedAt.isAfter(last.completedAt)) last = s;
  }
  final weekStart = now.subtract(const Duration(days: 7));
  final weekly = [
    for (final s in sessions)
      if (s.completedAt.isAfter(weekStart)) s,
  ];

  // Sıradaki gün: Ana Sayfa ve Program sekmesiyle aynı kural (bu hafta
  // antrenman yapılan gün sayısı).
  final today = DateTime(now.year, now.month, now.day);
  final monday = DateTime(now.year, now.month, now.day - (now.weekday - 1));
  final doneDays = {
    for (final s in sessions)
      DateTime(s.completedAt.year, s.completedAt.month, s.completedAt.day),
  }.where((d) => !d.isBefore(monday)).toSet();
  final trainedToday = doneDays.contains(today);
  final next = active == null ? null : nextProgramDay(active, doneDays.length);

  return CoachUserContext(
    displayName: displayName,
    trainingProfile: trainingProfile,
    activeProgram:
        active == null
            ? null
            : CoachProgramSummary(
                name: active.name,
                days: [for (final day in active.days) _summarizeDay(day)],
              ),
    nextDay: next == null ? null : _summarizeDay(next),
    trainedToday: trainedToday,
    weekPlanDone: active != null &&
        active.days.isNotEmpty &&
        !trainedToday &&
        doneDays.length >= active.days.length,
    programCount: programs.length,
    heightCm: (heightCm ?? 0) > 0 ? heightCm : null,
    weightKg: (weightKg ?? 0) > 0 ? weightKg : null,
    streakDays: streakDays ??
        calculateStreakFromDates([for (final s in sessions) s.completedAt]),
    totalWorkouts: sessions.length,
    lastWorkoutAt: last?.completedAt,
    lastWorkoutMli: last?.totalMliWorkload,
    weeklyWorkouts: weekly.length,
    weeklyMli: weekly.fold<double>(0, (sum, s) => sum + s.totalMliWorkload),
    regionReadiness: {
      for (final r in CoachAssistantService.regionReadiness(recovery, now))
        r.region: r.percent,
    },
    compartmentReadiness: {
      for (final c in MuscleCompartment.values)
        c: CoachAssistantService.compartmentPercent(recovery, c, now),
    },
    hasRecoveryData: !recovery.isEmpty,
  );
}
