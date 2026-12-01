import 'package:calisthenics_app/core/utils/exercise_unit.dart';
import 'package:calisthenics_app/domain/data/program_templates.dart';
import 'package:calisthenics_app/domain/enums/exercise_type.dart';
import 'package:calisthenics_app/domain/models/exercise_database.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('hazır şablonlar yalnızca 80 hareketlik katalogdaki id\'leri kullanır',
      () {
    expect(programTemplates, isNotEmpty);
    for (final program in programTemplates) {
      expect(isProgramTemplate(program), isTrue);
      expect(program.days.length, program.daysCount);
      for (final day in program.days) {
        expect(day.exercises, isNotEmpty, reason: '${program.name} ${day.name}');
        for (final item in day.exercises) {
          final exercise = exerciseCatalog[item.exerciseId];
          expect(exercise, isNotNull, reason: item.exerciseId);
          expect(item.exerciseName, exercise!.name);
          expect(
            item.isTimed,
            isTimedExercise(
              exerciseName: exercise.name,
              exerciseId: item.exerciseId,
            ),
          );
          expect(item.sets, greaterThan(0));
          expect(item.value, greaterThan(0));
          // Vücut geliştirme hareketleri MLI için dış yük taşır.
          if (exercise.type == ExerciseType.bodybuilding) {
            expect(item.loadKg, isNotNull, reason: item.exerciseId);
          } else {
            expect(item.loadKg, isNull, reason: item.exerciseId);
          }
        }
      }
    }
  });

  test('şablon gün adları düzgün Türkçe karakter içerir', () {
    final names = [
      for (final program in programTemplates)
        for (final day in program.days) day.name,
    ];
    expect(names, contains('İtiş + Karın'));
    expect(names, contains('Çekiş + Sırt'));
  });
}
