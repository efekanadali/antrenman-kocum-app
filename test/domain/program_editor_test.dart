// test/domain/program_editor_test.dart

import 'package:calisthenics_app/data/repositories/fake_exercise_repository.dart';
import 'package:calisthenics_app/domain/models/custom_program.dart';
import 'package:calisthenics_app/domain/services/program_editor.dart';
import 'package:flutter_test/flutter_test.dart';

CustomProgramExercise _ex(String id, {int sets = 3, int value = 10}) =>
    CustomProgramExercise(
      exerciseId: id,
      exerciseName: id,
      sets: sets,
      value: value,
      isTimed: false,
    );

CustomProgram _program() => CustomProgram(
  id: 'p1',
  name: 'Plan',
  daysCount: 3,
  createdAt: DateTime(2026, 1, 1),
  days: [
    CustomProgramDay(
      dayIndex: 1,
      name: 'Gün 1',
      exercises: [_ex('a'), _ex('b')],
    ),
    CustomProgramDay(dayIndex: 2, name: 'Bacak Günü', exercises: [_ex('c')]),
    CustomProgramDay(dayIndex: 3, name: 'Gün 3', exercises: [_ex('d')]),
  ],
);

void main() {
  test('addExercisesToDay appends to the right day only', () {
    final next = addExercisesToDay(_program(), 2, [_ex('x'), _ex('y')]);
    expect(next.days[1].exercises.map((e) => e.exerciseId), ['c', 'x', 'y']);
    expect(next.days[0].exercises.length, 2);
    expect(next.totalExercises, 6);
  });

  test('removeExerciseFromDay removes by index and ignores bad index', () {
    final next = removeExerciseFromDay(_program(), 1, 0);
    expect(next.days[0].exercises.map((e) => e.exerciseId), ['b']);
    final same = removeExerciseFromDay(_program(), 1, 9);
    expect(same.days[0].exercises.length, 2);
  });

  test('updateExerciseInDay changes sets / reps', () {
    final program = _program();
    final updated = program.days[0].exercises[1].copyWith(sets: 5, value: 12);
    final next = updateExerciseInDay(program, 1, 1, updated);
    expect(next.days[0].exercises[1].sets, 5);
    expect(next.days[0].exercises[1].value, 12);
  });

  test('addProgramDay adds an empty "Gün N" and syncs daysCount', () {
    final next = addProgramDay(_program());
    expect(next.days.length, 4);
    expect(next.daysCount, 4);
    expect(next.days.last.name, 'Gün 4');
    expect(next.days.last.dayIndex, 4);
    expect(next.days.last.exercises, isEmpty);
  });

  test('removeProgramDay renumbers and keeps custom names', () {
    final next = removeProgramDay(_program(), 1);
    expect(next.days.length, 2);
    expect(next.daysCount, 2);
    expect(next.days.map((d) => d.dayIndex), [1, 2]);
    expect(next.days.map((d) => d.name), ['Bacak Günü', 'Gün 2']);
    expect(next.id, 'p1');
    expect(next.createdAt, DateTime(2026, 1, 1));
  });

  test('removeProgramDay never removes the last day', () {
    var program = _program();
    program = removeProgramDay(program, 1);
    program = removeProgramDay(program, 1);
    expect(program.days.length, 1);
    expect(canRemoveProgramDay(program), isFalse);
    final same = removeProgramDay(program, 1);
    expect(same.days.length, 1);
  });

  test('renameProgram ignores blank names', () {
    expect(renameProgram(_program(), '  ').name, 'Plan');
    expect(renameProgram(_program(), ' Yeni ').name, 'Yeni');
  });

  test('programExerciseFrom uses timed defaults for holds', () {
    final catalog = FakeExerciseRepository.catalogExercises;
    expect(catalog.length, 80);
    for (final exercise in catalog) {
      final item = programExerciseFrom(exercise);
      expect(item.sets, 3);
      expect(item.value, item.isTimed ? 30 : 10);
    }
  });
}
