// lib/domain/services/program_generator_service.dart
//
// Seviye Testi & Akıllı Program Öneri: 3 soruluk mini testi derecelendirir
// ve 80 hareketlik katalogdan ortam, seviye, gün sayısı ve hedefe göre
// haftalık bir [CustomProgram] üretir. Saf (yan etkisiz) ve deterministiktir;
// kalıcılık provider katmanındadır.

import 'package:calisthenics_app/core/utils/exercise_unit.dart';
import 'package:calisthenics_app/domain/data/exercise_training_tags.dart';
import 'package:calisthenics_app/domain/enums/exercise_level.dart';
import 'package:calisthenics_app/domain/enums/exercise_type.dart';
import 'package:calisthenics_app/domain/enums/muscle_compartment.dart';
import 'package:calisthenics_app/domain/models/custom_program.dart';
import 'package:calisthenics_app/domain/models/exercise.dart';
import 'package:calisthenics_app/domain/models/exercise_database.dart';
import 'package:calisthenics_app/domain/models/user_training_profile.dart';

/// Üretilen programların id öneki.
const String kGeneratedProgramIdPrefix = 'generated_';

/// Gün sayısına göre seçilen split.
enum ProgramSplit {
  /// Her gün tüm vücut (2 gün; 3 günde Başlangıç).
  fullBody,

  /// İtiş / Çekiş / Bacak (3 gün, Orta ve üstü).
  pushPullLegs,

  /// Üst / Alt × 2 (4 gün).
  upperLower,

  /// İtiş / Çekiş / Bacak + Üst / Alt (5 gün).
  pplUpperLower,
}

extension ProgramSplitLabel on ProgramSplit {
  String get label => switch (this) {
    ProgramSplit.fullBody => 'Full Body',
    ProgramSplit.pushPullLegs => 'İtiş / Çekiş / Bacak',
    ProgramSplit.upperLower => 'Üst / Alt',
    ProgramSplit.pplUpperLower => 'PPL + Üst / Alt',
  };
}

/// Bir split gününün şablonu: ad ve örüntü başına hareket sayısı.
class _DayPlan {
  const _DayPlan(this.name, this.slots);

  final String name;
  final Map<MovementPattern, int> slots;
}

/// Hedefe göre set / tekrar / süre / dinlenme reçetesi.
class SetPrescription {
  const SetPrescription({
    required this.sets,
    required this.value,
    required this.restSeconds,
  });

  final int sets;

  /// Tekrar veya (süreli harekette) saniye.
  final int value;
  final int restSeconds;
}

/// Mini test sonucu (bölgesel ve genel derece).
class LevelAssessment {
  const LevelAssessment({
    required this.push,
    required this.pull,
    required this.coreLegs,
    required this.overall,
  });

  final TrainingRank push;
  final TrainingRank pull;
  final TrainingRank coreLegs;
  final TrainingRank overall;

  /// En güçlü bölgenin gerisinde kalan örüntüler (denge önceliği).
  Set<MovementPattern> get weakPatterns =>
      ProgramGeneratorService.weakPatternsOf(push, pull, coreLegs);
}

/// Seviye hesaplama + program öneri servisi.
class ProgramGeneratorService {
  /// [catalog]: alan modeline çevrilmiş 80 hareketlik katalog (seviye
  /// bilgisi dahil), ör. `FakeExerciseRepository.catalogExercises`.
  const ProgramGeneratorService({required List<Exercise> catalog})
    : _catalog = catalog;

  final List<Exercise> _catalog;

  // ── Skorlama ──────────────────────────────────────────────────────────────

  /// Şınav (tek sette nizami tekrar): 0–10 / 11–25 / 26–40 / 41+.
  static TrainingRank rankFromPushUps(int reps) {
    if (reps <= 10) return TrainingRank.beginner;
    if (reps <= 25) return TrainingRank.intermediate;
    if (reps <= 40) return TrainingRank.advanced;
    return TrainingRank.elite;
  }

  /// Barfiks (tek sette nizami tekrar): 0–2 / 3–10 / 11–18 / 19+.
  static TrainingRank rankFromPullUps(int reps) {
    if (reps <= 2) return TrainingRank.beginner;
    if (reps <= 10) return TrainingRank.intermediate;
    if (reps <= 18) return TrainingRank.advanced;
    return TrainingRank.elite;
  }

  /// Plank (saniye): < 45 / 45–90 / 91–150 / 151+.
  static TrainingRank rankFromPlank(int seconds) {
    if (seconds < 45) return TrainingRank.beginner;
    if (seconds <= 90) return TrainingRank.intermediate;
    if (seconds <= 150) return TrainingRank.advanced;
    return TrainingRank.elite;
  }

  /// Üç bölgesel derecenin ortalaması (yarım değer yukarı yuvarlanır).
  static TrainingRank overallRankOf(
    TrainingRank push,
    TrainingRank pull,
    TrainingRank coreLegs,
  ) {
    final mean = (push.index + pull.index + coreLegs.index) / 3;
    final index = mean.round().clamp(0, TrainingRank.values.length - 1);
    return TrainingRank.values[index];
  }

  static LevelAssessment assess({
    required int pushUps,
    required int pullUps,
    required int plankSeconds,
  }) {
    final push = rankFromPushUps(pushUps);
    final pull = rankFromPullUps(pullUps);
    final core = rankFromPlank(plankSeconds);
    return LevelAssessment(
      push: push,
      pull: pull,
      coreLegs: core,
      overall: overallRankOf(push, pull, core),
    );
  }

  /// En güçlü bölgeden düşük kalan örüntüler. Core/Bacak zayıfsa hem bacak
  /// hem core günlerine denge hareketi eklenir.
  static Set<MovementPattern> weakPatternsOf(
    TrainingRank push,
    TrainingRank pull,
    TrainingRank coreLegs,
  ) {
    final best = [push, pull, coreLegs]
        .map((r) => r.index)
        .reduce((a, b) => a > b ? a : b);
    return {
      if (push.index < best) MovementPattern.push,
      if (pull.index < best) MovementPattern.pull,
      if (coreLegs.index < best) ...{MovementPattern.legs, MovementPattern.core},
    };
  }

  // ── Katalog süzgeçleri ────────────────────────────────────────────────────

  /// Ortam ekipmanıyla yapılabilen hareket mi? Etiketsiz hareketler elenir.
  static bool isAvailableIn(String exerciseId, TrainingEnvironment env) {
    final tag = exerciseTrainingTags[exerciseId];
    return tag != null && equipmentFor(env).contains(tag.equipment);
  }

  /// Seviye süzgeci: Başlangıç → yalnızca Başlangıç, Orta → Başlangıç + Orta,
  /// İleri / Elit → tümü.
  static Set<ExerciseLevel> allowedLevelsFor(TrainingRank rank) =>
      switch (rank) {
        TrainingRank.beginner => const {ExerciseLevel.beginner},
        TrainingRank.intermediate => const {
          ExerciseLevel.beginner,
          ExerciseLevel.intermediate,
        },
        TrainingRank.advanced || TrainingRank.elite => ExerciseLevel.values
            .toSet(),
      };

  /// Ortam + seviye süzgecinden geçen hareketler (katalog sırası korunur).
  List<Exercise> eligibleExercises(UserTrainingProfile profile) {
    final levels = allowedLevelsFor(profile.overallRank);
    return [
      for (final e in _catalog)
        if (isAvailableIn(e.id, profile.environment) &&
            levels.contains(e.level))
          e,
    ];
  }

  // ── Split ─────────────────────────────────────────────────────────────────

  static ProgramSplit splitFor(int daysPerWeek, TrainingRank overall) {
    if (daysPerWeek <= 2) return ProgramSplit.fullBody;
    if (daysPerWeek == 3) {
      return overall == TrainingRank.beginner
          ? ProgramSplit.fullBody
          : ProgramSplit.pushPullLegs;
    }
    if (daysPerWeek == 4) return ProgramSplit.upperLower;
    return ProgramSplit.pplUpperLower;
  }

  static const _fullBodySlots = {
    MovementPattern.push: 2,
    MovementPattern.pull: 2,
    MovementPattern.legs: 2,
    MovementPattern.core: 1,
  };
  static const _pushSlots = {MovementPattern.push: 4, MovementPattern.core: 1};
  static const _pullSlots = {MovementPattern.pull: 4, MovementPattern.core: 1};
  static const _legsSlots = {MovementPattern.legs: 4, MovementPattern.core: 2};
  static const _upperSlots = {MovementPattern.push: 3, MovementPattern.pull: 3};
  static const _lowerSlots = {MovementPattern.legs: 4, MovementPattern.core: 2};

  static List<_DayPlan> _dayPlans(ProgramSplit split, int days) {
    switch (split) {
      case ProgramSplit.fullBody:
        const names = ['Full Body A', 'Full Body B', 'Full Body C'];
        return [
          for (var i = 0; i < days; i++)
            _DayPlan(names[i % names.length], _fullBodySlots),
        ];
      case ProgramSplit.pushPullLegs:
        return const [
          _DayPlan('İtiş', _pushSlots),
          _DayPlan('Çekiş', _pullSlots),
          _DayPlan('Bacak & Core', _legsSlots),
        ];
      case ProgramSplit.upperLower:
        return const [
          _DayPlan('Üst Vücut A', _upperSlots),
          _DayPlan('Alt Vücut A', _lowerSlots),
          _DayPlan('Üst Vücut B', _upperSlots),
          _DayPlan('Alt Vücut B', _lowerSlots),
        ];
      case ProgramSplit.pplUpperLower:
        return const [
          _DayPlan('İtiş', _pushSlots),
          _DayPlan('Çekiş', _pullSlots),
          _DayPlan('Bacak & Core', _legsSlots),
          _DayPlan('Üst Vücut', _upperSlots),
          _DayPlan('Alt Vücut', _lowerSlots),
        ];
    }
  }

  // ── Reçete ────────────────────────────────────────────────────────────────

  static int _round5(double v) => ((v / 5).round() * 5).clamp(10, 120);

  /// Hedefe göre set / tekrar / dinlenme: Güç & Beceri düşük tekrar + uzun
  /// dinlenme, Kas Gelişimi 8–12, Genel Fitlik 12–15.
  static SetPrescription prescriptionFor({
    required TrainingGoal goal,
    required TrainingRank rank,
    required ExerciseLevel exerciseLevel,
    required bool isTimed,
    bool isAccessory = false,
  }) {
    final holdScale = switch (rank) {
      TrainingRank.beginner => 0.75,
      TrainingRank.intermediate => 1.0,
      TrainingRank.advanced => 1.25,
      TrainingRank.elite => 1.5,
    };
    final strong = rank.index >= TrainingRank.advanced.index;
    switch (goal) {
      case TrainingGoal.strengthSkill:
        // Aksesuar hareketler kuvvet gününde orta tekrarla tamamlanır.
        if (isAccessory && !isTimed) {
          return const SetPrescription(sets: 3, value: 8, restSeconds: 90);
        }
        return SetPrescription(
          sets: strong ? 5 : 4,
          value: isTimed
              ? _round5(15 * holdScale)
              : switch (exerciseLevel) {
                  ExerciseLevel.beginner => 6,
                  ExerciseLevel.intermediate => 5,
                  ExerciseLevel.advanced => 4,
                },
          restSeconds: 180,
        );
      case TrainingGoal.hypertrophy:
        return SetPrescription(
          sets: rank == TrainingRank.beginner ? 3 : 4,
          value: isTimed
              ? _round5(30 * holdScale)
              : switch (exerciseLevel) {
                  ExerciseLevel.beginner => 12,
                  ExerciseLevel.intermediate => 10,
                  ExerciseLevel.advanced => 8,
                },
          restSeconds: 90,
        );
      case TrainingGoal.generalFitness:
        return SetPrescription(
          sets: 3,
          value: isTimed
              ? _round5(40 * holdScale)
              : (exerciseLevel == ExerciseLevel.beginner ? 15 : 12),
          restSeconds: 60,
        );
    }
  }

  // ── Seçim ─────────────────────────────────────────────────────────────────

  /// Bölgesel dereceye uygun hedef kaldıraç (Lf) — güçlü bölge zor
  /// varyasyonlara, zayıf bölge kolay varyasyonlara yönlenir.
  static double _targetLeverage(TrainingRank rank) => switch (rank) {
    TrainingRank.beginner => 0.6,
    TrainingRank.intermediate => 0.9,
    TrainingRank.advanced => 1.15,
    TrainingRank.elite => 1.35,
  };

  static TrainingRank _rankFor(
    MovementPattern pattern,
    UserTrainingProfile profile,
  ) => switch (pattern) {
    MovementPattern.push => profile.pushLevel,
    MovementPattern.pull => profile.pullLevel,
    MovementPattern.legs || MovementPattern.core => profile.coreLegsLevel,
  };

  static MuscleCompartment? _primaryCompartment(Exercise e) {
    MuscleCompartment? best;
    var bestWeight = -1.0;
    for (final entry in e.compartmentWeights.entries) {
      if (entry.value > bestWeight) {
        best = entry.key;
        bestWeight = entry.value;
      }
    }
    return best;
  }

  double _baseScore(Exercise e, UserTrainingProfile profile) {
    final tag = exerciseTrainingTags[e.id]!;
    final lf = exerciseCatalog[e.id]?.leverageFactor ?? 1.0;
    var score =
        1.0 - (lf - _targetLeverage(_rankFor(tag.pattern, profile))).abs();
    final isBodybuilding = e.type == ExerciseType.bodybuilding;
    final timed = isTimedExercise(exerciseName: e.name, exerciseId: e.id);

    // Çok eklemli hareketler önce; aksesuarlar günü tamamlar.
    if (kAccessoryExerciseIds.contains(e.id)) score -= 0.35;
    // Core dışı izometrik tutuşlar tekrar bazlı hareketlerin gerisinde kalır.
    if (timed && tag.pattern != MovementPattern.core) score -= 0.2;

    switch (profile.goal) {
      case TrainingGoal.hypertrophy:
        if (isBodybuilding) score += 0.35;
        if (timed && tag.pattern != MovementPattern.core) score -= 0.2;
      case TrainingGoal.strengthSkill:
        if (!isBodybuilding) score += 0.3;
      case TrainingGoal.generalFitness:
        if (isBodybuilding) score += 0.1;
    }
    // Temel ekipmanı olan ev kullanıcısı barını / dambılını kullansın.
    if (profile.environment == TrainingEnvironment.homeBasic &&
        tag.equipment != EquipmentTag.none &&
        tag.equipment != EquipmentTag.household) {
      score += 0.1;
    }
    return score;
  }

  /// Profilden haftalık program üretir. [now] test edilebilirlik içindir.
  CustomProgram generate(UserTrainingProfile profile, {DateTime? now}) {
    final createdAt = now ?? DateTime.now();
    final split = splitFor(profile.daysPerWeek, profile.overallRank);
    final plans = _dayPlans(split, profile.daysPerWeek);
    final weak = weakPatternsOf(
      profile.pushLevel,
      profile.pullLevel,
      profile.coreLegsLevel,
    );

    final byPattern = <MovementPattern, List<Exercise>>{
      for (final p in MovementPattern.values) p: <Exercise>[],
    };
    for (final e in eligibleExercises(profile)) {
      byPattern[exerciseTrainingTags[e.id]!.pattern]!.add(e);
    }
    final baseScores = {
      for (final list in byPattern.values)
        for (final e in list) e.id: _baseScore(e, profile),
    };

    final weeklyUse = <String, int>{};
    final days = <CustomProgramDay>[];
    for (var d = 0; d < plans.length; d++) {
      final plan = plans[d];
      final chosen = <Exercise>[];
      final usedCompartments = <MuscleCompartment>{};

      // Zayıf örüntüler güne önce girer (taze kasla, denge önceliği); core
      // her zaman günün sonundadır.
      int order(MovementPattern p) {
        if (p == MovementPattern.core) return 2;
        return weak.contains(p) ? 0 : 1;
      }

      final patterns = plan.slots.keys.toList()
        ..sort((a, b) {
          final oa = order(a);
          final ob = order(b);
          return oa != ob ? oa - ob : a.index - b.index;
        });

      for (final pattern in patterns) {
        final count = plan.slots[pattern]! + (weak.contains(pattern) ? 1 : 0);
        final pool = byPattern[pattern]!;
        for (var k = 0; k < count; k++) {
          Exercise? best;
          var bestScore = double.negativeInfinity;
          for (final e in pool) {
            if (chosen.contains(e)) continue;
            var score = baseScores[e.id]!;
            score -= 0.5 * (weeklyUse[e.id] ?? 0);
            final primary = _primaryCompartment(e);
            if (primary != null && usedCompartments.contains(primary)) {
              score -= 0.4;
            }
            if (score > bestScore ||
                (score == bestScore && best != null && e.id.compareTo(best.id) < 0)) {
              best = e;
              bestScore = score;
            }
          }
          if (best == null) break;
          chosen.add(best);
          weeklyUse[best.id] = (weeklyUse[best.id] ?? 0) + 1;
          final primary = _primaryCompartment(best);
          if (primary != null) usedCompartments.add(primary);
        }
      }

      days.add(
        CustomProgramDay(
          dayIndex: d + 1,
          name: plan.name,
          exercises: [
            for (final e in chosen) _toProgramExercise(e, profile),
          ],
        ),
      );
    }

    return CustomProgram(
      id: '$kGeneratedProgramIdPrefix${createdAt.microsecondsSinceEpoch}',
      name: 'Bana Özel · ${split.label}',
      daysCount: days.length,
      days: days,
      createdAt: createdAt,
    );
  }

  CustomProgramExercise _toProgramExercise(
    Exercise e,
    UserTrainingProfile profile,
  ) {
    final timed = isTimedExercise(exerciseName: e.name, exerciseId: e.id);
    final rx = prescriptionFor(
      goal: profile.goal,
      rank: _rankFor(exerciseTrainingTags[e.id]!.pattern, profile),
      exerciseLevel: e.level,
      isTimed: timed,
      isAccessory: kAccessoryExerciseIds.contains(e.id),
    );
    return CustomProgramExercise(
      exerciseId: e.id,
      exerciseName: e.name,
      sets: rx.sets,
      value: rx.value,
      isTimed: timed,
      restSeconds: rx.restSeconds,
    );
  }
}
