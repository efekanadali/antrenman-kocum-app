// lib/domain/services/streak_stats.dart

import 'package:calisthenics_app/core/local_storage/workout_history_storage.dart';
import 'package:calisthenics_app/core/local_storage/workout_summary_storage.dart';
import 'package:calisthenics_app/domain/models/workout_session_summary.dart';

/// Seri ekranının gösterdiği tek bir kayıtlı antrenman.
class RecordedWorkout {
  const RecordedWorkout({
    required this.completedAt,
    this.name,
    this.durationSeconds = 0,
  });

  RecordedWorkout.fromSession(WorkoutSessionSummary s)
    : completedAt = s.completedAt,
      name = s.exercisesDone.join(', '),
      durationSeconds = s.durationSeconds;

  RecordedWorkout.fromHistory(WorkoutSessionEntry s)
    : completedAt = s.completedAt,
      name = s.exerciseName,
      durationSeconds = s.totalTimeSeconds;

  /// Yük özeti kayıtları ad taşımaz.
  RecordedWorkout.fromSummary(WorkoutSummaryEntry s)
    : completedAt = s.date,
      name = null,
      durationSeconds = s.duration;

  final DateTime completedAt;
  final String? name;
  final int durationSeconds;
}

/// Kayıtları tekilleştirir ve en yeni önce sıralar.
///
/// Aynı seans buluta ve cihazdaki iki dosyaya aynı `completedAt` ile yazılır;
/// tekrarlar zaman damgasından ayıklanır ve listede önce gelen korunur.
List<RecordedWorkout> mergeRecordedWorkouts(Iterable<RecordedWorkout> all) {
  final byTime = <int, RecordedWorkout>{};
  for (final w in all) {
    byTime.putIfAbsent(w.completedAt.millisecondsSinceEpoch, () => w);
  }
  return byTime.values.toList()
    ..sort((a, b) => b.completedAt.compareTo(a.completedAt));
}

/// Kayıtlı antrenman tarihlerinden türetilen seri istatistikleri.
class StreakStats {
  const StreakStats({
    required this.today,
    required this.current,
    required this.longest,
    required this.activeDays,
    required this.activeLast30,
  });

  factory StreakStats.fromDates(Iterable<DateTime> dates, {DateTime? now}) {
    final n = now ?? DateTime.now();
    final today = DateTime(n.year, n.month, n.day);
    final days = {for (final d in dates) DateTime(d.year, d.month, d.day)};
    final windowStart = DateTime(today.year, today.month, today.day - 29);

    var longest = 0;
    var run = 0;
    DateTime? previous;
    for (final day in days.toList()..sort()) {
      final p = previous;
      final follows =
          p != null && day == DateTime(p.year, p.month, p.day + 1);
      run = follows ? run + 1 : 1;
      if (run > longest) longest = run;
      previous = day;
    }

    return StreakStats(
      today: today,
      // Ana Sayfa ve antrenman özetiyle aynı hesap.
      current: calculateStreakFromDates(days.toList(), now: n),
      longest: longest,
      activeDays: days,
      activeLast30: days
          .where((d) => !d.isBefore(windowStart) && !d.isAfter(today))
          .length,
    );
  }

  final DateTime today;
  final int current;
  final int longest;

  /// Antrenman yapılan günler (saatsiz).
  final Set<DateTime> activeDays;

  /// Bugün dahil son 30 gündeki aktif gün sayısı.
  final int activeLast30;

  bool get isEmpty => activeDays.isEmpty;
  bool get trainedToday => activeDays.contains(today);

  int activeInMonth(DateTime month) => activeDays
      .where((d) => d.year == month.year && d.month == month.month)
      .length;
}
