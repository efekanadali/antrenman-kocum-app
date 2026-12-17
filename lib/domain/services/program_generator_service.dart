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

/// Mini testteki üç ölçüm.
enum TestMetric { pushUps, pullUps, plankSeconds }

/// Bir sonraki rütbeye ilerleme.
class RankProgress {
  const RankProgress({required this.progress, required this.remaining});

  /// Mevcut rütbe bandı içindeki konum (0–1); Elit'te 1.
  final double progress;

  /// Bir üst rütbe için eksik tekrar / saniye; Elit'te 0.
  final int remaining;
}

/// Genel rütbede bir üst kademeye ilerleme özeti.
class OverallRankProgress {
  const OverallRankProgress({
    required this.current,
    required this.next,
    required this.progress,
    this.focus,
    this.focusRemaining = 0,
  });

  final AthleteRank current;

  /// Elit'te `null`.
  final AthleteRank? next;

  /// 0–1; Elit'te 1.
  final double progress;

  /// Geliştirilmesi en çok kazandıracak ölçüm ve bir üst bandı için eksik.
  final TestMetric? focus;
  final int focusRemaining;
}

/// Mini test sonucu (bölgesel ve genel derece).
class LevelAssessment {
  const LevelAssessment({
    required this.push,
    required this.pull,
    required this.coreLegs,
    required this.overall,
  });

  final AthleteRank push;
  final AthleteRank pull;
  final AthleteRank coreLegs;
  final AthleteRank overall;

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

  /// Şınav (tek sette nizami tekrar): Çaylak 0–8, Gelişen 9–16, Orta 17–25,
  /// Yetkin 26–34, İleri 35–44, Elit 45+.
  static AthleteRank rankFromPushUps(int reps) {
    if (reps <= 8) return AthleteRank.rookie;
    if (reps <= 16) return AthleteRank.rising;
    if (reps <= 25) return AthleteRank.intermediate;
    if (reps <= 34) return AthleteRank.proficient;
    if (reps <= 44) return AthleteRank.advanced;
    return AthleteRank.elite;
  }

  /// Barfiks (tek sette nizami tekrar): Çaylak 0–1, Gelişen 2–5, Orta 6–10,
  /// Yetkin 11–14, İleri 15–19, Elit 20+.
  static AthleteRank rankFromPullUps(int reps) {
    if (reps <= 1) return AthleteRank.rookie;
    if (reps <= 5) return AthleteRank.rising;
    if (reps <= 10) return AthleteRank.intermediate;
    if (reps <= 14) return AthleteRank.proficient;
    if (reps <= 19) return AthleteRank.advanced;
    return AthleteRank.elite;
  }

  /// Plank (saniye): Çaylak < 40, Gelişen 40–65, Orta 66–90, Yetkin 91–125,
  /// İleri 126–160, Elit 161+.
  static AthleteRank rankFromPlank(int seconds) {
    if (seconds < 40) return AthleteRank.rookie;
    if (seconds <= 65) return AthleteRank.rising;
    if (seconds <= 90) return AthleteRank.intermediate;
    if (seconds <= 125) return AthleteRank.proficient;
    if (seconds <= 160) return AthleteRank.advanced;
    return AthleteRank.elite;
  }

  /// Bir sonraki rütbeye kalan ilerleme (0–1) ve eksik miktar; Elit'te
  /// `progress == 1`. [value] testteki ham değerdir.
  static RankProgress progressToNext(TestMetric metric, int value) {
    final bounds = switch (metric) {
      TestMetric.pushUps => const [0, 9, 17, 26, 35, 45],
      TestMetric.pullUps => const [0, 2, 6, 11, 15, 20],
      TestMetric.plankSeconds => const [0, 40, 66, 91, 126, 161],
    };
    var i = bounds.length - 1;
    while (i > 0 && value < bounds[i]) {
      i--;
    }
    if (i == bounds.length - 1) {
      return const RankProgress(progress: 1, remaining: 0);
    }
    final lo = bounds[i];
    final hi = bounds[i + 1];
    return RankProgress(
      progress: ((value - lo) / (hi - lo)).clamp(0.0, 1.0),
      remaining: hi - value,
    );
  }

  static AthleteRank rankFor(TestMetric metric, int value) => switch (metric) {
    TestMetric.pushUps => rankFromPushUps(value),
    TestMetric.pullUps => rankFromPullUps(value),
    TestMetric.plankSeconds => rankFromPlank(value),
  };

  /// Genel rütbede bir üst kademeye ilerleme. Her ölçüm sürekli bir puana
  /// çevrilir (`rütbe index'i + bant içi ilerleme`); genel rütbe bu
  /// puanların ortalaması yarım kademeyi geçince yükselir.
  static OverallRankProgress overallProgress({
    required int pushUps,
    required int pullUps,
    required int plankSeconds,
  }) {
    final values = {
      TestMetric.pushUps: pushUps,
      TestMetric.pullUps: pullUps,
      TestMetric.plankSeconds: plankSeconds,
    };
    final ranks = {
      for (final e in values.entries) e.key: rankFor(e.key, e.value),
    };
    final current = overallRankOf(
      ranks[TestMetric.pushUps]!,
      ranks[TestMetric.pullUps]!,
      ranks[TestMetric.plankSeconds]!,
    );
    final next = current.index + 1 < AthleteRank.values.length
        ? AthleteRank.values[current.index + 1]
        : null;
    if (next == null) {
      return OverallRankProgress(current: current, next: null, progress: 1);
    }
    final scores = [
      for (final e in values.entries)
        ranks[e.key]!.index + progressToNext(e.key, e.value).progress,
    ];
    final mean = scores.reduce((a, b) => a + b) / scores.length;
    final lower = current.index == 0 ? 0.0 : current.index - 0.5;
    final upper = current.index + 0.5;
    // En zayıf ölçüm: en düşük puan → sıradaki rütbeye en hızlı yol.
    var focus = TestMetric.pushUps;
    var focusScore = double.infinity;
    for (final e in values.entries) {
      final score =
          ranks[e.key]!.index + progressToNext(e.key, e.value).progress;
      if (score < focusScore) {
        focus = e.key;
        focusScore = score;
      }
    }
    return OverallRankProgress(
      current: current,
      next: next,
      progress: ((mean - lower) / (upper - lower)).clamp(0.0, 1.0),
      focus: focus,
      focusRemaining: progressToNext(focus, values[focus]!).remaining,
    );
  }

  /// Üç bölgesel derecenin ortalaması (yarım değer yukarı yuvarlanır).
  static AthleteRank overallRankOf(
    AthleteRank push,
    AthleteRank pull,
    AthleteRank coreLegs,
  ) {
    final mean = (push.index + pull.index + coreLegs.index) / 3;
    final index = mean.round().clamp(0, AthleteRank.values.length - 1);
    return AthleteRank.values[index];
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
    AthleteRank push,
    AthleteRank pull,
    AthleteRank coreLegs,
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

  /// Seviye süzgeci (rütbe → hareket havuzu): Çaylak / Gelişen → yalnızca
  /// Başlangıç, Orta / Yetkin → Başlangıç + Orta, İleri / Elit → tümü.
  static Set<ExerciseLevel> allowedLevelsFor(AthleteRank rank) =>
      switch (rank) {
        AthleteRank.rookie ||
        AthleteRank.rising => const {ExerciseLevel.beginner},
        AthleteRank.intermediate || AthleteRank.proficient => const {
          ExerciseLevel.beginner,
          ExerciseLevel.intermediate,
        },
        AthleteRank.advanced || AthleteRank.elite => ExerciseLevel.values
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

  static ProgramSplit splitFor(int daysPerWeek, AthleteRank overall) {
    if (daysPerWeek <= 2) return ProgramSplit.fullBody;
    if (daysPerWeek == 3) {
      return overall.index <= AthleteRank.rising.index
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
    required AthleteRank rank,
    required ExerciseLevel exerciseLevel,
    required bool isTimed,
    bool isAccessory = false,
  }) {
    final holdScale = switch (rank) {
      AthleteRank.rookie => 0.6,
      AthleteRank.rising => 0.75,
      AthleteRank.intermediate => 1.0,
      AthleteRank.proficient => 1.15,
      AthleteRank.advanced => 1.3,
      AthleteRank.elite => 1.5,
    };
    final strong = rank.index >= AthleteRank.advanced.index;
    // Elit: yüksek hacim / yoğunluk (+1 set, daha kısa dinlenme).
    final elite = rank == AthleteRank.elite;
    final novice = rank.index <= AthleteRank.rising.index;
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
          restSeconds: elite ? 150 : 180,
        );
      case TrainingGoal.hypertrophy:
        return SetPrescription(
          sets: novice ? 3 : (elite ? 5 : 4),
          value: isTimed
              ? _round5(30 * holdScale)
              : switch (exerciseLevel) {
                  ExerciseLevel.beginner => 12,
                  ExerciseLevel.intermediate => 10,
                  ExerciseLevel.advanced => 8,
                },
          restSeconds: elite ? 75 : 90,
        );
      case TrainingGoal.generalFitness:
        return SetPrescription(
          sets: elite ? 4 : 3,
          value: isTimed
              ? _round5(40 * holdScale)
              : (exerciseLevel == ExerciseLevel.beginner ? 15 : 12),
          restSeconds: elite ? 45 : 60,
        );
    }
  }

  // ── Seçim ─────────────────────────────────────────────────────────────────

  /// Bölgesel dereceye uygun hedef kaldıraç (Lf) — güçlü bölge zor
  /// varyasyonlara, zayıf bölge kolay varyasyonlara yönlenir.
  static double _targetLeverage(AthleteRank rank) => switch (rank) {
    AthleteRank.rookie => 0.55,
    AthleteRank.rising => 0.7,
    AthleteRank.intermediate => 0.9,
    AthleteRank.proficient => 1.05,
    AthleteRank.advanced => 1.2,
    AthleteRank.elite => 1.4,
  };

  static AthleteRank _rankFor(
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
