// test/domain/streak_stats_test.dart
//
// Seri istatistikleri yalnızca kayıtlı antrenman tarihlerinden hesaplanır.

import 'package:calisthenics_app/core/local_storage/workout_history_storage.dart';
import 'package:calisthenics_app/core/local_storage/workout_summary_storage.dart';
import 'package:calisthenics_app/domain/models/workout_session_summary.dart';
import 'package:calisthenics_app/domain/services/streak_stats.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final now = DateTime(2026, 3, 2, 14);
  DateTime ago(int days, [int hour = 9]) =>
      DateTime(now.year, now.month, now.day - days, hour);
  StreakStats stats(List<DateTime> dates) =>
      StreakStats.fromDates(dates, now: now);

  test('antrenman yoksa her değer 0', () {
    final s = stats(const []);
    expect(s.isEmpty, isTrue);
    expect(s.current, 0);
    expect(s.longest, 0);
    expect(s.activeLast30, 0);
    expect(s.activeDays, isEmpty);
    expect(s.trainedToday, isFalse);
  });

  test('güncel ve en uzun seri ayrı hesaplanır, ay sınırını aşar', () {
    // Güncel: 28 Şub, 1 Mar, 2 Mar. Eski ve daha uzun: 5 gün.
    final s = stats([
      for (final d in [0, 1, 2, 10, 11, 12, 13, 14]) ago(d),
    ]);
    expect(s.current, 3);
    expect(s.longest, 5);
    expect(s.trainedToday, isTrue);
    expect(s.activeInMonth(DateTime(2026, 3)), 2);
    expect(s.activeInMonth(DateTime(2026, 2)), 6);
  });

  test('aynı gündeki antrenmanlar tek gün sayılır', () {
    final s = stats([ago(0, 8), ago(0, 13), ago(1, 23)]);
    expect(s.current, 2);
    expect(s.longest, 2);
    expect(s.activeDays, hasLength(2));
  });

  test('dün biten seri sürer, önceki gün biten kopar', () {
    expect(stats([ago(1), ago(2)]).current, 2);
    final broken = stats([ago(2), ago(3)]);
    expect(broken.current, 0);
    expect(broken.longest, 2);
  });

  test('son 30 gün bugünü kapsar, 30 gün öncesini kapsamaz', () {
    expect(stats([ago(0), ago(29), ago(30)]).activeLast30, 2);
  });

  test('aynı seansın bulut ve cihaz kopyaları tek kayda iner', () {
    final at = DateTime(2026, 3, 1, 18, 30, 5, 120, 7);
    final merged = mergeRecordedWorkouts([
      RecordedWorkout.fromSession(
        WorkoutSessionSummary(
          id: 'a',
          completedAt: at,
          durationSeconds: 600,
          exercisesDone: const ['Çekiş Günü'],
          totalMliWorkload: 10,
        ),
      ),
      RecordedWorkout.fromHistory(
        WorkoutSessionEntry(
          exerciseName: 'Çekiş Günü',
          totalTimeSeconds: 600,
          setsCompleted: 1,
          totalSets: 1,
          completedAt: at,
        ),
      ),
      RecordedWorkout.fromSummary(
        WorkoutSummaryEntry(
          date: at,
          totalLoad: 10,
          muscleLoad: const {},
          duration: 600,
        ),
      ),
      RecordedWorkout(completedAt: ago(0), name: 'Yeni'),
    ]);
    expect(merged.map((w) => w.name), ['Yeni', 'Çekiş Günü']);
  });
}
