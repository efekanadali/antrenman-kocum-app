// test/domain/program_generator_service_test.dart
//
// Seviye Testi & Akıllı Program Öneri: skor eşikleri, ekipman / seviye
// süzgeçleri, split üretimi, hedef reçeteleri ve denge önceliği.

import 'package:calisthenics_app/data/repositories/fake_exercise_repository.dart';
import 'package:calisthenics_app/domain/data/exercise_training_tags.dart';
import 'package:calisthenics_app/domain/enums/exercise_level.dart';
import 'package:calisthenics_app/domain/models/custom_program.dart';
import 'package:calisthenics_app/domain/models/exercise_database.dart';
import 'package:calisthenics_app/domain/models/user_training_profile.dart';
import 'package:calisthenics_app/domain/services/program_generator_service.dart';
import 'package:flutter_test/flutter_test.dart';

final _catalog = FakeExerciseRepository.catalogExercises;
final _service = ProgramGeneratorService(catalog: _catalog);
final _levelOf = {for (final e in _catalog) e.id: e.level};

UserTrainingProfile _profile({
  TrainingEnvironment env = TrainingEnvironment.gym,
  int days = 3,
  TrainingGoal goal = TrainingGoal.hypertrophy,
  TrainingRank push = TrainingRank.intermediate,
  TrainingRank pull = TrainingRank.intermediate,
  TrainingRank core = TrainingRank.intermediate,
  TrainingRank? overall,
}) => UserTrainingProfile(
  environment: env,
  daysPerWeek: days,
  goal: goal,
  pushLevel: push,
  pullLevel: pull,
  coreLegsLevel: core,
  overallRank: overall ?? ProgramGeneratorService.overallRankOf(push, pull, core),
);

Iterable<CustomProgramExercise> _all(CustomProgram p) =>
    p.days.expand((d) => d.exercises);

/// Tüm ortam × gün × hedef × derece kombinasyonları.
Iterable<UserTrainingProfile> _matrix() sync* {
  for (final env in TrainingEnvironment.values) {
    for (final days in kTrainingDaysOptions) {
      for (final goal in TrainingGoal.values) {
        for (final rank in TrainingRank.values) {
          yield _profile(
            env: env,
            days: days,
            goal: goal,
            push: rank,
            pull: rank,
            core: rank,
          );
        }
      }
    }
  }
}

const _bannedAtHome = {
  EquipmentTag.machine,
  EquipmentTag.cable,
  EquipmentTag.barbell,
  EquipmentTag.pullUpBar,
  EquipmentTag.parallelBars,
  EquipmentTag.dumbbell,
  EquipmentTag.abWheel,
};

void main() {
  group('katalog etiketleri', () {
    test('80 hareketin her biri tam olarak bir kez etiketli', () {
      expect(exerciseCatalog.length, 80);
      expect(
        exerciseTrainingTags.keys.toSet(),
        exerciseCatalog.keys.toSet(),
      );
      expect(_catalog.map((e) => e.id).toSet(), exerciseCatalog.keys.toSet());
    });

    test('her örüntüde her ortam için en az bir hareket var', () {
      for (final env in TrainingEnvironment.values) {
        for (final pattern in MovementPattern.values) {
          final ids = exerciseTrainingTags.entries
              .where(
                (e) =>
                    e.value.pattern == pattern &&
                    ProgramGeneratorService.isAvailableIn(e.key, env) &&
                    _levelOf[e.key] == ExerciseLevel.beginner,
              )
              .map((e) => e.key);
          expect(ids, isNotEmpty, reason: '$env / $pattern');
        }
      }
    });
  });

  group('skor eşikleri', () {
    test('şınav: 0–10 / 11–25 / 26–40 / 41+', () {
      const cases = {
        0: TrainingRank.beginner,
        10: TrainingRank.beginner,
        11: TrainingRank.intermediate,
        25: TrainingRank.intermediate,
        26: TrainingRank.advanced,
        40: TrainingRank.advanced,
        41: TrainingRank.elite,
        80: TrainingRank.elite,
      };
      cases.forEach((reps, rank) {
        expect(ProgramGeneratorService.rankFromPushUps(reps), rank,
            reason: '$reps şınav');
      });
    });

    test('barfiks: 0–2 / 3–10 / 11–18 / 19+', () {
      const cases = {
        0: TrainingRank.beginner,
        2: TrainingRank.beginner,
        3: TrainingRank.intermediate,
        10: TrainingRank.intermediate,
        11: TrainingRank.advanced,
        18: TrainingRank.advanced,
        19: TrainingRank.elite,
      };
      cases.forEach((reps, rank) {
        expect(ProgramGeneratorService.rankFromPullUps(reps), rank,
            reason: '$reps barfiks');
      });
    });

    test('plank: <45 / 45–90 / 91–150 / 151+ sn', () {
      const cases = {
        0: TrainingRank.beginner,
        44: TrainingRank.beginner,
        45: TrainingRank.intermediate,
        90: TrainingRank.intermediate,
        91: TrainingRank.advanced,
        150: TrainingRank.advanced,
        151: TrainingRank.elite,
      };
      cases.forEach((sec, rank) {
        expect(ProgramGeneratorService.rankFromPlank(sec), rank,
            reason: '$sec sn plank');
      });
    });

    test('genel derece üç skorun ortalamasıdır', () {
      final a = ProgramGeneratorService.assess(
        pushUps: 30,
        pullUps: 0,
        plankSeconds: 60,
      );
      expect(a.push, TrainingRank.advanced);
      expect(a.pull, TrainingRank.beginner);
      expect(a.coreLegs, TrainingRank.intermediate);
      expect(a.overall, TrainingRank.intermediate);
      expect(a.weakPatterns, contains(MovementPattern.pull));
      expect(a.weakPatterns, isNot(contains(MovementPattern.push)));

      expect(
        ProgramGeneratorService.assess(
          pushUps: 5,
          pullUps: 0,
          plankSeconds: 20,
        ).overall,
        TrainingRank.beginner,
      );
      expect(
        ProgramGeneratorService.assess(
          pushUps: 50,
          pullUps: 25,
          plankSeconds: 200,
        ).overall,
        TrainingRank.elite,
      );
      expect(
        ProgramGeneratorService.assess(
          pushUps: 50,
          pullUps: 15,
          plankSeconds: 100,
        ).overall,
        TrainingRank.advanced,
      );
    });
  });

  group('ortam süzgeci', () {
    test('Ev (ekipmansız): makine / kablo / halter / bar hareketi çıkmaz', () {
      for (final profile in _matrix().where(
        (p) => p.environment == TrainingEnvironment.homeNoEquipment,
      )) {
        final eligible = _service.eligibleExercises(profile);
        for (final e in eligible) {
          expect(
            _bannedAtHome,
            isNot(contains(exerciseTrainingTags[e.id]!.equipment)),
            reason: e.id,
          );
        }
        for (final item in _all(_service.generate(profile))) {
          final tag = exerciseTrainingTags[item.exerciseId]!;
          expect(_bannedAtHome, isNot(contains(tag.equipment)),
              reason: '${item.exerciseId} (${profile.overallRank})');
        }
      }
      for (final id in [
        'lat_pulldown',
        'leg_press',
        'barbell_bench_press',
        'seated_cable_row',
        'standard_pull_up',
        'muscle_up',
        'dips_parallel_bar',
      ]) {
        expect(
          ProgramGeneratorService.isAvailableIn(
            id,
            TrainingEnvironment.homeNoEquipment,
          ),
          isFalse,
          reason: id,
        );
      }
    });

    test('Ev (temel ekipman): makine / kablo / halter çıkmaz, bar açık', () {
      const banned = {
        EquipmentTag.machine,
        EquipmentTag.cable,
        EquipmentTag.barbell,
      };
      for (final profile in _matrix().where(
        (p) => p.environment == TrainingEnvironment.homeBasic,
      )) {
        for (final item in _all(_service.generate(profile))) {
          expect(
            banned,
            isNot(contains(exerciseTrainingTags[item.exerciseId]!.equipment)),
            reason: item.exerciseId,
          );
        }
      }
      expect(
        ProgramGeneratorService.isAvailableIn(
          'standard_pull_up',
          TrainingEnvironment.homeBasic,
        ),
        isTrue,
      );
    });
  });

  group('seviye süzgeci', () {
    const eliteMoves = {
      'muscle_up',
      'handstand_push_up',
      '90_degree_push_up',
      'one_arm_pull_up',
    };

    test('Başlangıç: yalnızca Başlangıç hareketleri; Muscle-up / HSPU / 90° '
        'Şınav önerilmez', () {
      for (final profile in _matrix().where(
        (p) => p.overallRank == TrainingRank.beginner,
      )) {
        final ids = _all(_service.generate(profile)).map((e) => e.exerciseId);
        for (final id in ids) {
          expect(_levelOf[id], ExerciseLevel.beginner, reason: id);
          expect(eliteMoves, isNot(contains(id)), reason: id);
        }
        final eligibleIds = _service
            .eligibleExercises(profile)
            .map((e) => e.id)
            .toSet();
        expect(eligibleIds.intersection(eliteMoves), isEmpty);
      }
    });

    test('Orta: Başlangıç + Orta, İleri hareket yok', () {
      for (final profile in _matrix().where(
        (p) => p.overallRank == TrainingRank.intermediate,
      )) {
        for (final e in _service.eligibleExercises(profile)) {
          expect(e.level, isNot(ExerciseLevel.advanced), reason: e.id);
        }
      }
    });

    test('İleri / Elit: tüm katalog açık', () {
      final ids = _service
          .eligibleExercises(_profile(
            push: TrainingRank.elite,
            pull: TrainingRank.elite,
            core: TrainingRank.elite,
          ))
          .map((e) => e.id)
          .toSet();
      expect(ids, containsAll(eliteMoves));
      expect(ids.length, 80);
      expect(
        ProgramGeneratorService.allowedLevelsFor(TrainingRank.advanced),
        ExerciseLevel.values.toSet(),
      );
    });

    test('elit çekiş seviyesinde ağır çekiş varyasyonları öne çıkar', () {
      final program = _service.generate(_profile(
        env: TrainingEnvironment.homeBasic,
        days: 3,
        goal: TrainingGoal.strengthSkill,
        push: TrainingRank.elite,
        pull: TrainingRank.elite,
        core: TrainingRank.elite,
      ));
      final ids = _all(program).map((e) => e.exerciseId).toSet();
      expect(ids.intersection(eliteMoves), isNotEmpty);
    });
  });

  group('split', () {
    test('gün sayısına göre split seçimi', () {
      expect(
        ProgramGeneratorService.splitFor(2, TrainingRank.advanced),
        ProgramSplit.fullBody,
      );
      expect(
        ProgramGeneratorService.splitFor(3, TrainingRank.beginner),
        ProgramSplit.fullBody,
      );
      expect(
        ProgramGeneratorService.splitFor(3, TrainingRank.intermediate),
        ProgramSplit.pushPullLegs,
      );
      expect(
        ProgramGeneratorService.splitFor(4, TrainingRank.beginner),
        ProgramSplit.upperLower,
      );
      expect(
        ProgramGeneratorService.splitFor(5, TrainingRank.elite),
        ProgramSplit.pplUpperLower,
      );
    });

    test('2, 3, 4, 5 gün: doğru gün sayısı ve adları, boş gün yok', () {
      const expectedNames = {
        2: ['Full Body A', 'Full Body B'],
        3: ['İtiş', 'Çekiş', 'Bacak & Core'],
        4: ['Üst Vücut A', 'Alt Vücut A', 'Üst Vücut B', 'Alt Vücut B'],
        5: ['İtiş', 'Çekiş', 'Bacak & Core', 'Üst Vücut', 'Alt Vücut'],
      };
      for (final profile in _matrix()) {
        final program = _service.generate(profile);
        expect(program.days.length, profile.daysPerWeek);
        expect(program.daysCount, profile.daysPerWeek);
        expect(
          program.days.map((d) => d.dayIndex),
          [for (var i = 1; i <= profile.daysPerWeek; i++) i],
        );
        if (!(profile.daysPerWeek == 3 &&
            profile.overallRank == TrainingRank.beginner)) {
          expect(
            program.days.map((d) => d.name),
            expectedNames[profile.daysPerWeek],
          );
        } else {
          expect(
            program.days.map((d) => d.name),
            ['Full Body A', 'Full Body B', 'Full Body C'],
          );
        }
        for (final day in program.days) {
          expect(day.exercises.length, greaterThanOrEqualTo(3),
              reason: '${profile.environment} ${day.name}');
          final ids = day.exercises.map((e) => e.exerciseId).toList();
          expect(ids.toSet().length, ids.length, reason: 'tekrarlı hareket');
          for (final e in day.exercises) {
            expect(e.sets, greaterThan(0));
            expect(e.value, greaterThan(0));
            expect(e.restSeconds, isNotNull);
          }
        }
      }
    });

    test('günler örüntüye uygun hareket içerir', () {
      final program = _service.generate(_profile(days: 5));
      MovementPattern patternOf(CustomProgramExercise e) =>
          exerciseTrainingTags[e.exerciseId]!.pattern;
      final push = program.days[0].exercises.map(patternOf).toSet();
      final pull = program.days[1].exercises.map(patternOf).toSet();
      final legs = program.days[2].exercises.map(patternOf).toSet();
      expect(push, {MovementPattern.push, MovementPattern.core});
      expect(pull, {MovementPattern.pull, MovementPattern.core});
      expect(legs, {MovementPattern.legs, MovementPattern.core});
    });

    test('üretim deterministiktir ve aktif program olur', () {
      final now = DateTime(2026, 12, 17, 9);
      final a = _service.generate(_profile(), now: now);
      final b = _service.generate(_profile(), now: now);
      expect(a.toJson(), b.toJson());
      expect(a.id, startsWith(kGeneratedProgramIdPrefix));
      expect(a.createdAt, now);
    });
  });

  group('hedef reçetesi', () {
    test('Kas Gelişimi 8–12, Genel Fitlik 12–15, Güç & Beceri düşük tekrar + '
        'uzun dinlenme', () {
      for (final goal in TrainingGoal.values) {
        final program = _service.generate(
          _profile(goal: goal, days: 4),
        );
        for (final e in _all(program).where((e) => !e.isTimed)) {
          switch (goal) {
            case TrainingGoal.hypertrophy:
              expect(e.value, inInclusiveRange(8, 12));
              expect(e.restSeconds, 90);
            case TrainingGoal.generalFitness:
              expect(e.value, inInclusiveRange(12, 15));
              expect(e.restSeconds, 60);
            case TrainingGoal.strengthSkill:
              if (kAccessoryExerciseIds.contains(e.exerciseId)) {
                expect(e.value, lessThanOrEqualTo(8));
              } else {
                expect(e.value, lessThanOrEqualTo(6));
                expect(e.restSeconds, greaterThanOrEqualTo(150));
              }
          }
        }
      }
    });

    test('süreli hareketler saniye hedefi alır', () {
      final rx = ProgramGeneratorService.prescriptionFor(
        goal: TrainingGoal.generalFitness,
        rank: TrainingRank.beginner,
        exerciseLevel: ExerciseLevel.beginner,
        isTimed: true,
      );
      expect(rx.value, 30);
      expect(rx.sets, 3);
    });
  });

  group('denge önceliği', () {
    test('Çekiş < İtiş ise çekiş hareketi artar ve günün başına gelir', () {
      final balanced = _service.generate(_profile(
        days: 2,
        push: TrainingRank.advanced,
        pull: TrainingRank.advanced,
        core: TrainingRank.advanced,
      ));
      final weakPull = _service.generate(_profile(
        days: 2,
        push: TrainingRank.advanced,
        pull: TrainingRank.beginner,
        core: TrainingRank.advanced,
        overall: TrainingRank.advanced,
      ));
      int pullCount(CustomProgramDay d) => d.exercises
          .where(
            (e) =>
                exerciseTrainingTags[e.exerciseId]!.pattern ==
                MovementPattern.pull,
          )
          .length;
      for (var i = 0; i < 2; i++) {
        expect(pullCount(weakPull.days[i]), pullCount(balanced.days[i]) + 1);
        expect(
          exerciseTrainingTags[weakPull.days[i].exercises.first.exerciseId]!
              .pattern,
          MovementPattern.pull,
        );
      }
    });

    test('dengeli profilde zayıf bölge yok', () {
      expect(
        ProgramGeneratorService.weakPatternsOf(
          TrainingRank.intermediate,
          TrainingRank.intermediate,
          TrainingRank.intermediate,
        ),
        isEmpty,
      );
      expect(
        ProgramGeneratorService.weakPatternsOf(
          TrainingRank.elite,
          TrainingRank.elite,
          TrainingRank.beginner,
        ),
        {MovementPattern.legs, MovementPattern.core},
      );
    });
  });

  group('kalıcılık modeli', () {
    test('UserTrainingProfile JSON gidiş-dönüş', () {
      final profile = UserTrainingProfile(
        environment: TrainingEnvironment.homeBasic,
        daysPerWeek: 4,
        goal: TrainingGoal.strengthSkill,
        pushLevel: TrainingRank.advanced,
        pullLevel: TrainingRank.intermediate,
        coreLegsLevel: TrainingRank.elite,
        overallRank: TrainingRank.advanced,
        lastTestedAt: DateTime(2026, 12, 17, 10, 30),
        pushUpReps: 30,
        pullUpReps: 8,
        plankSeconds: 160,
      );
      final restored = UserTrainingProfile.fromJson(profile.toJson());
      expect(restored.toJson(), profile.toJson());
      expect(restored.hasSelfSelectedLevel, isFalse);
    });

    test('bozuk / eksik alanlar güvenli varsayılana düşer', () {
      final restored = UserTrainingProfile.fromJson({
        'environment': 'mars',
        'daysPerWeek': 9,
        'goal': 42,
      });
      expect(restored.environment, TrainingEnvironment.homeNoEquipment);
      expect(restored.daysPerWeek, 5);
      expect(restored.goal, TrainingGoal.generalFitness);
      expect(restored.overallRank, TrainingRank.beginner);
      expect(restored.lastTestedAt, isNull);
      expect(restored.hasSelfSelectedLevel, isTrue);
    });

    test('CustomProgramExercise.restSeconds korunur; eski kayıtta null', () {
      const item = CustomProgramExercise(
        exerciseId: 'plank',
        exerciseName: 'Plank',
        sets: 3,
        value: 30,
        isTimed: true,
        restSeconds: 90,
      );
      final restored = CustomProgramExercise.fromJson(item.toJson());
      expect(restored.restSeconds, 90);
      expect(restored.copyWith(sets: 4).restSeconds, 90);
      expect(
        CustomProgramExercise.fromJson({
          'exerciseId': 'plank',
          'exerciseName': 'Plank',
          'sets': 3,
          'value': 30,
        }).restSeconds,
        isNull,
      );
      expect(
        const CustomProgramExercise(
          exerciseId: 'x',
          exerciseName: 'X',
          sets: 1,
          value: 1,
          isTimed: false,
        ).toJson().containsKey('restSeconds'),
        isFalse,
      );
    });
  });
}
