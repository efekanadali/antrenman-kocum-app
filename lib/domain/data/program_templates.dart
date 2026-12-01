// lib/domain/data/program_templates.dart

import 'package:calisthenics_app/core/utils/exercise_unit.dart';
import 'package:calisthenics_app/domain/models/custom_program.dart';
import 'package:calisthenics_app/domain/models/exercise_database.dart';

/// Hazır şablonların id öneki; detay ekranı şablonu özel programdan ayırır.
const String kProgramTemplateIdPrefix = 'template_';

bool isProgramTemplate(CustomProgram program) =>
    program.id.startsWith(kProgramTemplateIdPrefix);

/// Şablon satırı: hareket adı ve süreli/tekrar bilgisi doğrudan
/// [exerciseCatalog]'dan (80 hareketlik hibrit katalog) okunur.
CustomProgramExercise _item(
  String exerciseId, {
  required int sets,
  required int value,
  double? loadKg,
}) {
  final exercise = exerciseCatalog[exerciseId];
  if (exercise == null) {
    throw ArgumentError.value(exerciseId, 'exerciseId', 'Katalogda yok');
  }
  return CustomProgramExercise(
    exerciseId: exerciseId,
    exerciseName: exercise.name,
    sets: sets,
    value: value,
    isTimed: isTimedExercise(
      exerciseName: exercise.name,
      exerciseId: exerciseId,
    ),
    loadKg: loadKg,
  );
}

final DateTime _templateDate = DateTime(2026, 1, 1);

/// Evde, ekipmansız 3 günlük vücut ağırlığı planı.
final CustomProgram homeProgramTemplate = CustomProgram(
  id: '${kProgramTemplateIdPrefix}home',
  name: 'Evde Antrenman',
  daysCount: 3,
  createdAt: _templateDate,
  days: [
    CustomProgramDay(
      dayIndex: 1,
      name: 'İtiş + Karın',
      exercises: [
        _item('knee_push_up', sets: 3, value: 12),
        _item('standard_push_up', sets: 3, value: 8),
        _item('pike_push_up', sets: 3, value: 8),
        _item('plank', sets: 3, value: 30),
      ],
    ),
    CustomProgramDay(
      dayIndex: 2,
      name: 'Bacak + Karın',
      exercises: [
        _item('standard_squat', sets: 3, value: 15),
        _item('lunge', sets: 3, value: 10),
        _item('glute_bridge', sets: 3, value: 15),
        _item('wall_sit', sets: 3, value: 40),
        _item('hollow_body_hold', sets: 3, value: 20),
      ],
    ),
    CustomProgramDay(
      dayIndex: 3,
      name: 'Çekiş + Sırt',
      exercises: [
        _item('australian_row', sets: 3, value: 10),
        _item('towel_dead_hang', sets: 3, value: 30),
        _item('arch_body_hold', sets: 3, value: 20),
        _item('side_plank', sets: 2, value: 20),
      ],
    ),
  ],
);

/// Spor salonunda barfiks/paralel bar ve serbest ağırlık birleşimi.
final CustomProgram gymProgramTemplate = CustomProgram(
  id: '${kProgramTemplateIdPrefix}gym',
  name: 'Spor Salonu',
  daysCount: 3,
  createdAt: _templateDate,
  days: [
    CustomProgramDay(
      dayIndex: 1,
      name: 'İtiş + Triseps',
      exercises: [
        _item('dips_parallel_bar', sets: 4, value: 8),
        _item('barbell_bench_press', sets: 4, value: 8, loadKg: 40),
        _item('seated_dumbbell_shoulder_press',
            sets: 3, value: 10, loadKg: 12),
        _item('triceps_pushdown', sets: 3, value: 12, loadKg: 20),
        _item('support_hold_parallel_bar', sets: 3, value: 20),
      ],
    ),
    CustomProgramDay(
      dayIndex: 2,
      name: 'Bacak + Karın',
      exercises: [
        _item('back_squat', sets: 4, value: 8, loadKg: 50),
        _item('romanian_deadlift', sets: 3, value: 10, loadKg: 40),
        _item('bulgarian_split_squat', sets: 3, value: 10),
        _item('standing_calf_raise', sets: 3, value: 15, loadKg: 30),
        _item('hollow_body_hold', sets: 3, value: 25),
      ],
    ),
    CustomProgramDay(
      dayIndex: 3,
      name: 'Çekiş + Biseps',
      exercises: [
        _item('standard_pull_up', sets: 4, value: 6),
        _item('lat_pulldown', sets: 3, value: 10, loadKg: 40),
        _item('seated_cable_row', sets: 3, value: 10, loadKg: 35),
        _item('face_pull', sets: 3, value: 15, loadKg: 15),
        _item('l_sit_hold', sets: 3, value: 15),
      ],
    ),
  ],
);

/// Program sekmesindeki "Hazır rutinler" listesi.
final List<CustomProgram> programTemplates = [
  homeProgramTemplate,
  gymProgramTemplate,
];
