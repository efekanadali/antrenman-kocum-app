// lib/domain/services/coach_user_context_builder.dart

import 'package:calisthenics_app/core/local_storage/workout_summary_storage.dart';
import 'package:calisthenics_app/domain/models/coach_user_context.dart';
import 'package:calisthenics_app/domain/models/custom_program.dart';
import 'package:calisthenics_app/domain/models/muscle_recovery_state.dart';
import 'package:calisthenics_app/domain/models/user_training_profile.dart';
import 'package:calisthenics_app/domain/models/workout_session_summary.dart';
import 'package:calisthenics_app/domain/services/coach_assistant_service.dart';

/// Uygulamanın dağınık verisinden (ad, seviye testi, programlar, antrenman
/// geçmişi, toparlanma, vücut ölçüleri) tek bir [CoachUserContext] kurar.
CoachUserContext buildCoachUserContext({
  required String displayName,
  required DateTime now,
  UserTrainingProfile? trainingProfile,
  List<CustomProgram> programs = const [],
  List<WorkoutSessionSummary> sessions = const [],
  MuscleRecoveryState recovery = const MuscleRecoveryState(),
  double? heightCm,
  double? weightKg,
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

  return CoachUserContext(
    displayName: displayName,
    trainingProfile: trainingProfile,
    activeProgram:
        active == null ? null : CoachProgramSummary.fromProgram(active),
    programCount: programs.length,
    heightCm: (heightCm ?? 0) > 0 ? heightCm : null,
    weightKg: (weightKg ?? 0) > 0 ? weightKg : null,
    streakDays: calculateStreakFromDates([
      for (final s in sessions) s.completedAt,
    ]),
    totalWorkouts: sessions.length,
    lastWorkoutAt: last?.completedAt,
    lastWorkoutMli: last?.totalMliWorkload,
    weeklyWorkouts: weekly.length,
    weeklyMli: weekly.fold<double>(0, (sum, s) => sum + s.totalMliWorkload),
    regionReadiness: {
      for (final r in CoachAssistantService.regionReadiness(recovery, now))
        r.region: r.percent,
    },
    hasRecoveryData: !recovery.isEmpty,
  );
}
