// test/domain/exercise_level_overrides_test.dart
//
// Kaldıraç katsayısından türetilen seviyenin gerçek antrenman zorluğunu
// yansıtmadığı hareketler için elle düzeltilen seviye / zorluk değerleri.
// Biyomekanik katsayılar (leverageFactor) değişmez; yalnız etiket düzeltilir.

import 'package:calisthenics_app/data/repositories/fake_exercise_repository.dart';
import 'package:calisthenics_app/domain/enums/difficulty_level.dart';
import 'package:calisthenics_app/domain/enums/exercise_level.dart';
import 'package:calisthenics_app/domain/models/exercise.dart';
import 'package:calisthenics_app/domain/models/exercise_database.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final catalog = FakeExerciseRepository.catalogExercises;
  Exercise byId(String id) => catalog.firstWhere((e) => e.id == id);

  const expected = <String, (ExerciseLevel, DifficultyLevel)>{
    'muscle_up': (ExerciseLevel.advanced, DifficultyLevel.hard),
    'handstand_push_up': (ExerciseLevel.advanced, DifficultyLevel.hard),
    '90_degree_push_up': (ExerciseLevel.advanced, DifficultyLevel.hard),
    'one_arm_pull_up': (ExerciseLevel.advanced, DifficultyLevel.hard),
    'tuck_front_lever': (ExerciseLevel.intermediate, DifficultyLevel.medium),
    'hanging_leg_raise': (ExerciseLevel.intermediate, DifficultyLevel.medium),
  };

  test('düzeltilen hareketlerin seviye ve zorluğu', () {
    expected.forEach((id, value) {
      final e = byId(id);
      expect(e.level, value.$1, reason: '$id seviye');
      expect(e.difficulty, value.$2, reason: '$id zorluk');
    });
  });

  test('seviye düzeltmesi biyomekanik katsayıyı değiştirmez', () {
    expect(exerciseCatalog['muscle_up']!.leverageFactor, 1.35);
    expect(exerciseCatalog['handstand_push_up']!.leverageFactor, 1.25);
    expect(exerciseCatalog['90_degree_push_up']!.leverageFactor, 1.45);
    expect(exerciseCatalog['tuck_front_lever']!.leverageFactor, 0.90);
    expect(exerciseCatalog['hanging_leg_raise']!.leverageFactor, 0.95);
  });

  test('yalnız belirtilen kayıtlar elle düzeltilir', () {
    expect(
      FakeExerciseRepository.levelOverrides.keys.toSet(),
      expected.keys.toSet(),
    );
  });

  test('ileri seviyeye çıkan kalistenik hareketlerin ön koşulları var', () {
    for (final id in ['muscle_up', 'handstand_push_up', '90_degree_push_up']) {
      expect(byId(id).prerequisiteExercises, isNotEmpty, reason: id);
    }
  });
}
