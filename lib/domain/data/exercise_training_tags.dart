// lib/domain/data/exercise_training_tags.dart
//
// Program oluşturucunun (Seviye Testi & Akıllı Program Öneri) kullandığı
// ekipman ve hareket örüntüsü etiketleri. 80 hareketlik [exerciseCatalog]'un
// her id'si burada etiketlidir (`test/domain/program_generator_service_test`
// doğrular). Biyomekanik katsayılara dokunulmaz.

import 'package:calisthenics_app/domain/models/user_training_profile.dart';

/// Hareketin gerektirdiği en belirleyici ekipman.
enum EquipmentTag {
  /// Hiçbir ekipman (zemin / duvar).
  none,

  /// Ev eşyası: masa, sandalye, basamak, kanepe altı sabitleme.
  household,

  /// Barfiks barı.
  pullUpBar,

  /// Paralel bar / dips istasyonu.
  parallelBars,

  /// Dambıl (+ gerekiyorsa sehpa).
  dumbbell,

  /// Ab wheel gibi küçük ev aleti.
  abWheel,

  /// Halter (bar + plaka, sehpa / rack).
  barbell,

  /// Kablo istasyonu.
  cable,

  /// Ağırlık makinesi.
  machine,
}

/// Split günlerinin kurulduğu ana hareket örüntüsü.
enum MovementPattern {
  /// Göğüs / omuz / triseps (itiş).
  push,

  /// Sırt / biseps / arka omuz (çekiş).
  pull,

  /// Bacak ve kalça.
  legs,

  /// Karın / gövde stabilizasyonu.
  core,
}

/// Bir hareketin program oluşturucu etiketleri.
class ExerciseTrainingTag {
  const ExerciseTrainingTag(this.pattern, this.equipment);

  final MovementPattern pattern;
  final EquipmentTag equipment;
}

/// Ortamda erişilebilen ekipman kümesi.
Set<EquipmentTag> equipmentFor(TrainingEnvironment environment) =>
    switch (environment) {
      TrainingEnvironment.homeNoEquipment => const {
        EquipmentTag.none,
        EquipmentTag.household,
      },
      TrainingEnvironment.homeBasic => const {
        EquipmentTag.none,
        EquipmentTag.household,
        EquipmentTag.pullUpBar,
        EquipmentTag.parallelBars,
        EquipmentTag.dumbbell,
        EquipmentTag.abWheel,
      },
      TrainingEnvironment.gym => EquipmentTag.values.toSet(),
    };

const _push = MovementPattern.push;
const _pull = MovementPattern.pull;
const _legs = MovementPattern.legs;
const _core = MovementPattern.core;

/// 80 hareketin örüntü + ekipman etiketleri.
const Map<String, ExerciseTrainingTag> exerciseTrainingTags = {
  // ── Kalistenik: itiş ──────────────────────────────────────────────────────
  'incline_push_up': ExerciseTrainingTag(_push, EquipmentTag.household),
  'knee_push_up': ExerciseTrainingTag(_push, EquipmentTag.none),
  'standard_push_up': ExerciseTrainingTag(_push, EquipmentTag.none),
  'wide_push_up': ExerciseTrainingTag(_push, EquipmentTag.none),
  'diamond_push_up': ExerciseTrainingTag(_push, EquipmentTag.none),
  'decline_push_up': ExerciseTrainingTag(_push, EquipmentTag.household),
  'pike_push_up': ExerciseTrainingTag(_push, EquipmentTag.none),
  'dips_parallel_bar': ExerciseTrainingTag(_push, EquipmentTag.parallelBars),
  'pseudo_planche_push_up': ExerciseTrainingTag(_push, EquipmentTag.none),
  'handstand_push_up': ExerciseTrainingTag(_push, EquipmentTag.none),
  '90_degree_push_up': ExerciseTrainingTag(_push, EquipmentTag.none),
  'support_hold_parallel_bar': ExerciseTrainingTag(
    _push,
    EquipmentTag.parallelBars,
  ),
  'tuck_planche': ExerciseTrainingTag(_push, EquipmentTag.none),

  // ── Kalistenik: çekiş ─────────────────────────────────────────────────────
  'australian_row': ExerciseTrainingTag(_pull, EquipmentTag.household),
  'chin_up_hold_top': ExerciseTrainingTag(_pull, EquipmentTag.pullUpBar),
  'pull_up_hold_top': ExerciseTrainingTag(_pull, EquipmentTag.pullUpBar),
  'standard_pull_up': ExerciseTrainingTag(_pull, EquipmentTag.pullUpBar),
  'chin_up': ExerciseTrainingTag(_pull, EquipmentTag.pullUpBar),
  'wide_grip_pull_up': ExerciseTrainingTag(_pull, EquipmentTag.pullUpBar),
  'archer_pull_up': ExerciseTrainingTag(_pull, EquipmentTag.pullUpBar),
  'tuck_front_lever': ExerciseTrainingTag(_pull, EquipmentTag.pullUpBar),
  'front_lever_raise': ExerciseTrainingTag(_pull, EquipmentTag.pullUpBar),
  'muscle_up': ExerciseTrainingTag(_pull, EquipmentTag.pullUpBar),
  'one_arm_pull_up': ExerciseTrainingTag(_pull, EquipmentTag.pullUpBar),
  'towel_dead_hang': ExerciseTrainingTag(_pull, EquipmentTag.pullUpBar),
  'arch_body_hold': ExerciseTrainingTag(_pull, EquipmentTag.none),

  // ── Kalistenik: bacak ─────────────────────────────────────────────────────
  'wall_sit': ExerciseTrainingTag(_legs, EquipmentTag.none),
  'glute_bridge': ExerciseTrainingTag(_legs, EquipmentTag.none),
  'calf_raise': ExerciseTrainingTag(_legs, EquipmentTag.none),
  'standard_squat': ExerciseTrainingTag(_legs, EquipmentTag.none),
  'lunge': ExerciseTrainingTag(_legs, EquipmentTag.none),
  'bulgarian_split_squat': ExerciseTrainingTag(_legs, EquipmentTag.household),
  'box_jump': ExerciseTrainingTag(_legs, EquipmentTag.household),
  'nordic_curl': ExerciseTrainingTag(_legs, EquipmentTag.household),
  'shrimp_squat': ExerciseTrainingTag(_legs, EquipmentTag.none),
  'pistol_squat': ExerciseTrainingTag(_legs, EquipmentTag.none),

  // ── Kalistenik: core ──────────────────────────────────────────────────────
  'plank': ExerciseTrainingTag(_core, EquipmentTag.none),
  'side_plank': ExerciseTrainingTag(_core, EquipmentTag.none),
  'hollow_body_hold': ExerciseTrainingTag(_core, EquipmentTag.none),
  'l_sit_hold': ExerciseTrainingTag(_core, EquipmentTag.parallelBars),

  // ── Vücut geliştirme: itiş ────────────────────────────────────────────────
  'barbell_bench_press': ExerciseTrainingTag(_push, EquipmentTag.barbell),
  'incline_dumbbell_press': ExerciseTrainingTag(_push, EquipmentTag.dumbbell),
  'decline_bench_press': ExerciseTrainingTag(_push, EquipmentTag.barbell),
  'high_to_low_cable_fly': ExerciseTrainingTag(_push, EquipmentTag.cable),
  'low_to_high_cable_fly': ExerciseTrainingTag(_push, EquipmentTag.cable),
  'machine_chest_press': ExerciseTrainingTag(_push, EquipmentTag.machine),
  'overhead_press': ExerciseTrainingTag(_push, EquipmentTag.barbell),
  'seated_dumbbell_shoulder_press': ExerciseTrainingTag(
    _push,
    EquipmentTag.dumbbell,
  ),
  'lateral_raise': ExerciseTrainingTag(_push, EquipmentTag.dumbbell),
  'upright_row': ExerciseTrainingTag(_push, EquipmentTag.barbell),
  'triceps_pushdown': ExerciseTrainingTag(_push, EquipmentTag.cable),
  'skull_crusher': ExerciseTrainingTag(_push, EquipmentTag.barbell),
  'overhead_triceps_extension': ExerciseTrainingTag(
    _push,
    EquipmentTag.dumbbell,
  ),

  // ── Vücut geliştirme: çekiş ───────────────────────────────────────────────
  'rear_delt_fly': ExerciseTrainingTag(_pull, EquipmentTag.dumbbell),
  'face_pull': ExerciseTrainingTag(_pull, EquipmentTag.cable),
  'barbell_row': ExerciseTrainingTag(_pull, EquipmentTag.barbell),
  'lat_pulldown': ExerciseTrainingTag(_pull, EquipmentTag.cable),
  'seated_cable_row': ExerciseTrainingTag(_pull, EquipmentTag.cable),
  'single_arm_dumbbell_row': ExerciseTrainingTag(_pull, EquipmentTag.dumbbell),
  'barbell_shrug': ExerciseTrainingTag(_pull, EquipmentTag.barbell),
  'barbell_curl': ExerciseTrainingTag(_pull, EquipmentTag.barbell),
  'hammer_curl': ExerciseTrainingTag(_pull, EquipmentTag.dumbbell),
  'incline_dumbbell_curl': ExerciseTrainingTag(_pull, EquipmentTag.dumbbell),
  'wrist_curl': ExerciseTrainingTag(_pull, EquipmentTag.dumbbell),

  // ── Vücut geliştirme: bacak ───────────────────────────────────────────────
  'deadlift': ExerciseTrainingTag(_legs, EquipmentTag.barbell),
  'back_extension': ExerciseTrainingTag(_legs, EquipmentTag.machine),
  'back_squat': ExerciseTrainingTag(_legs, EquipmentTag.barbell),
  'front_squat': ExerciseTrainingTag(_legs, EquipmentTag.barbell),
  'leg_press': ExerciseTrainingTag(_legs, EquipmentTag.machine),
  'romanian_deadlift': ExerciseTrainingTag(_legs, EquipmentTag.barbell),
  'hip_thrust': ExerciseTrainingTag(_legs, EquipmentTag.barbell),
  'lying_leg_curl': ExerciseTrainingTag(_legs, EquipmentTag.machine),
  'leg_extension': ExerciseTrainingTag(_legs, EquipmentTag.machine),
  'standing_calf_raise': ExerciseTrainingTag(_legs, EquipmentTag.machine),
  'seated_calf_raise': ExerciseTrainingTag(_legs, EquipmentTag.machine),
  'walking_lunge': ExerciseTrainingTag(_legs, EquipmentTag.dumbbell),

  // ── Vücut geliştirme: core ────────────────────────────────────────────────
  'cable_crunch': ExerciseTrainingTag(_core, EquipmentTag.cable),
  'hanging_leg_raise': ExerciseTrainingTag(_core, EquipmentTag.pullUpBar),
  'ab_wheel_rollout': ExerciseTrainingTag(_core, EquipmentTag.abWheel),
  'pallof_press': ExerciseTrainingTag(_core, EquipmentTag.cable),
};

/// Tek eklemli / yardımcı (aksesuar) hareketler: program oluşturucu önce
/// çok eklemli hareketleri seçer, bunlar günün sonunu tamamlar. Güç & Beceri
/// hedefinde düşük tekrar yerine orta tekrarla yazılır.
const Set<String> kAccessoryExerciseIds = {
  'lateral_raise',
  'rear_delt_fly',
  'face_pull',
  'upright_row',
  'barbell_shrug',
  'barbell_curl',
  'hammer_curl',
  'incline_dumbbell_curl',
  'wrist_curl',
  'triceps_pushdown',
  'skull_crusher',
  'overhead_triceps_extension',
  'high_to_low_cable_fly',
  'low_to_high_cable_fly',
  'leg_extension',
  'lying_leg_curl',
  'standing_calf_raise',
  'seated_calf_raise',
  'calf_raise',
  'back_extension',
  'towel_dead_hang',
};
