// test/domain/workout_streak_test.dart
//
// Seri (streak) birleştirme: buluttaki seri, son antrenman dünden eskiyse
// geri yüklenmez (kopmuş seri "1 Gün Seri" olarak takılı kalmaz).

import 'package:calisthenics_app/core/local_storage/workout_summary_storage.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final now = DateTime(2026, 12, 17, 14, 0);
  final today = DateTime(2026, 12, 17, 9, 0);
  final yesterday = DateTime(2026, 12, 16, 20, 0);
  final tenDaysAgo = DateTime(2026, 12, 7, 18, 0);

  group('resolveEffectiveStreak', () {
    test('10 gün önceki antrenmandan kalan bulut serisi sıfırlanır', () {
      expect(
        resolveEffectiveStreak(
          localStreak: 0,
          cloudStreak: 1,
          localLastWorkoutDate: tenDaysAgo,
          cloudLastWorkoutDate: tenDaysAgo,
          now: now,
        ),
        0,
      );
    });

    test('canlı yerel seri, eski bulut serisinden etkilenmez', () {
      expect(
        resolveEffectiveStreak(
          localStreak: 1,
          cloudStreak: 9,
          localLastWorkoutDate: today,
          cloudLastWorkoutDate: tenDaysAgo,
          now: now,
        ),
        1,
      );
    });

    test('dün antrenman yapılmışsa bulut serisi korunur (yeni cihaz)', () {
      expect(
        resolveEffectiveStreak(
          localStreak: 0,
          cloudStreak: 5,
          cloudLastWorkoutDate: yesterday,
          now: now,
        ),
        5,
      );
    });

    test('ikisi de canlıysa büyük olan seçilir', () {
      expect(
        resolveEffectiveStreak(
          localStreak: 3,
          cloudStreak: 2,
          localLastWorkoutDate: today,
          cloudLastWorkoutDate: today,
          now: now,
        ),
        3,
      );
    });

    test('hiç tarih bilgisi yoksa bulut değeri korunur', () {
      expect(resolveEffectiveStreak(cloudStreak: 4, now: now), 4);
    });

    test('bulutta tarih yoksa yerel son antrenman eskiyse yerel seri kullanılır',
        () {
      expect(
        resolveEffectiveStreak(
          localStreak: 0,
          cloudStreak: 4,
          localLastWorkoutDate: tenDaysAgo,
          now: now,
        ),
        0,
      );
    });
  });

  test('calculateStreakFromDates: dünden eski son antrenman 0 seri', () {
    expect(calculateStreakFromDates([tenDaysAgo]), 0);
  });
}
