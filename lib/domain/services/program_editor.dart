// lib/domain/services/program_editor.dart
//
// Kayıtlı bir özel programı düzenleyen saf (yan etkisiz) işlemler. Her
// işlem yeni bir [CustomProgram] döner; kalıcılık provider katmanındadır.

import 'package:calisthenics_app/core/utils/exercise_unit.dart';
import 'package:calisthenics_app/domain/models/custom_program.dart';
import 'package:calisthenics_app/domain/models/exercise.dart';

/// Bir programda kalması gereken en az antrenman günü.
const int kMinProgramDays = 1;

/// Varsayılan gün adı (`Gün 3`) kalıbı; yeniden numaralandırmada yalnızca
/// bu kalıptaki adlar güncellenir, kullanıcının verdiği özel adlar korunur.
final RegExp _defaultDayName = RegExp(r'^Gün \d+$');

/// Katalogdaki bir hareketi varsayılan hedefle program öğesine çevirir
/// (3 set × 10 tekrar, süreli hareketlerde 3 set × 30 sn).
CustomProgramExercise programExerciseFrom(Exercise exercise) {
  final timed = isTimedExercise(
    exerciseId: exercise.id,
    exerciseName: exercise.name,
  );
  return CustomProgramExercise(
    exerciseId: exercise.id,
    exerciseName: exercise.name,
    sets: 3,
    value: timed ? 30 : 10,
    isTimed: timed,
  );
}

/// Bu hafta [doneThisWeek] gün antrenman yapıldıysa sıradaki program günü
/// (haftalık günler bitince başa döner). Program günsüzse `null`.
CustomProgramDay? nextProgramDay(CustomProgram program, int doneThisWeek) {
  if (program.days.isEmpty) return null;
  return program.days[doneThisWeek % program.days.length];
}

CustomProgram _mapDay(
  CustomProgram program,
  int dayIndex,
  CustomProgramDay Function(CustomProgramDay day) update,
) {
  return program.copyWith(
    days: [
      for (final day in program.days)
        if (day.dayIndex == dayIndex) update(day) else day,
    ],
  );
}

/// [dayIndex] gününün sonuna [items] hareketlerini ekler.
CustomProgram addExercisesToDay(
  CustomProgram program,
  int dayIndex,
  Iterable<CustomProgramExercise> items,
) {
  if (items.isEmpty) return program;
  return _mapDay(
    program,
    dayIndex,
    (day) => day.copyWith(exercises: [...day.exercises, ...items]),
  );
}

/// [dayIndex] günündeki [exerciseIndex] sıradaki hareketi çıkarır.
CustomProgram removeExerciseFromDay(
  CustomProgram program,
  int dayIndex,
  int exerciseIndex,
) {
  return _mapDay(program, dayIndex, (day) {
    if (exerciseIndex < 0 || exerciseIndex >= day.exercises.length) {
      return day;
    }
    return day.copyWith(exercises: [...day.exercises]..removeAt(exerciseIndex));
  });
}

/// [dayIndex] günündeki [exerciseIndex] sıradaki hareketi [updated] ile
/// değiştirir (set / tekrar / süre / yük güncellemesi).
CustomProgram updateExerciseInDay(
  CustomProgram program,
  int dayIndex,
  int exerciseIndex,
  CustomProgramExercise updated,
) {
  return _mapDay(program, dayIndex, (day) {
    if (exerciseIndex < 0 || exerciseIndex >= day.exercises.length) {
      return day;
    }
    final next = [...day.exercises];
    next[exerciseIndex] = updated;
    return day.copyWith(exercises: next);
  });
}

/// Programın sonuna boş bir antrenman günü (`Gün N`) ekler.
CustomProgram addProgramDay(CustomProgram program) {
  final nextIndex = program.days.length + 1;
  return program.copyWith(
    days: [
      ...program.days,
      CustomProgramDay(
        dayIndex: nextIndex,
        name: 'Gün $nextIndex',
        exercises: const [],
      ),
    ],
  );
}

/// Bir gün silinebilir mi? (en az [kMinProgramDays] gün kalmalı)
bool canRemoveProgramDay(CustomProgram program) =>
    program.days.length > kMinProgramDays;

/// [dayIndex] gününü siler ve kalan günleri 1'den yeniden numaralandırır.
/// Son kalan gün silinmez; program olduğu gibi döner.
CustomProgram removeProgramDay(CustomProgram program, int dayIndex) {
  if (!canRemoveProgramDay(program)) return program;
  final remaining = [
    for (final day in program.days)
      if (day.dayIndex != dayIndex) day,
  ];
  if (remaining.length == program.days.length) return program;
  return program.copyWith(
    days: [
      for (var i = 0; i < remaining.length; i++)
        remaining[i].copyWith(
          dayIndex: i + 1,
          name: _defaultDayName.hasMatch(remaining[i].name)
              ? 'Gün ${i + 1}'
              : remaining[i].name,
        ),
    ],
  );
}

/// Programın adını değiştirir; boş ad yok sayılır.
CustomProgram renameProgram(CustomProgram program, String name) {
  final trimmed = name.trim();
  if (trimmed.isEmpty || trimmed == program.name) return program;
  return program.copyWith(name: trimmed);
}
