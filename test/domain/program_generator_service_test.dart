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
import 'package:calisthenics_app/presentation/providers/training_profile_provider.dart';
import 'package:flutter_test/flutter_test.dart';

final _catalog = FakeExerciseRepository.catalogExercises;
final _service = ProgramGeneratorService(catalog: _catalog);
final _levelOf = {for (final e in _catalog) e.id: e.level};

UserTrainingProfile _profile({
  TrainingEnvironment env = TrainingEnvironment.gym,
  int days = 3,
  TrainingGoal goal = TrainingGoal.hypertrophy,
  AthleteRank push = AthleteRank.intermediate,
  AthleteRank pull = AthleteRank.intermediate,
  AthleteRank core = AthleteRank.intermediate,
  AthleteRank? overall,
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
        for (final rank in AthleteRank.values) {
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

  group('skor eşikleri (6 kademe)', () {
    void check(
      AthleteRank Function(int) fn,
      Map<int, AthleteRank> cases,
      String unit,
    ) {
      cases.forEach((v, rank) {
        expect(fn(v), rank, reason: '$v $unit');
      });
    }

    test('şınav: 0–8 / 9–16 / 17–25 / 26–34 / 35–44 / 45+', () {
      check(ProgramGeneratorService.rankFromPushUps, const {
        0: AthleteRank.rookie,
        8: AthleteRank.rookie,
        9: AthleteRank.rising,
        16: AthleteRank.rising,
        17: AthleteRank.intermediate,
        25: AthleteRank.intermediate,
        26: AthleteRank.proficient,
        34: AthleteRank.proficient,
        35: AthleteRank.advanced,
        44: AthleteRank.advanced,
        45: AthleteRank.elite,
        90: AthleteRank.elite,
      }, 'şınav');
    });

    test('barfiks: 0–1 / 2–5 / 6–10 / 11–14 / 15–19 / 20+', () {
      check(ProgramGeneratorService.rankFromPullUps, const {
        0: AthleteRank.rookie,
        1: AthleteRank.rookie,
        2: AthleteRank.rising,
        5: AthleteRank.rising,
        6: AthleteRank.intermediate,
        10: AthleteRank.intermediate,
        11: AthleteRank.proficient,
        14: AthleteRank.proficient,
        15: AthleteRank.advanced,
        19: AthleteRank.advanced,
        20: AthleteRank.elite,
      }, 'barfiks');
    });

    test('plank: <40 / 40–65 / 66–90 / 91–125 / 126–160 / 161+ sn', () {
      check(ProgramGeneratorService.rankFromPlank, const {
        0: AthleteRank.rookie,
        39: AthleteRank.rookie,
        40: AthleteRank.rising,
        65: AthleteRank.rising,
        66: AthleteRank.intermediate,
        90: AthleteRank.intermediate,
        91: AthleteRank.proficient,
        125: AthleteRank.proficient,
        126: AthleteRank.advanced,
        160: AthleteRank.advanced,
        161: AthleteRank.elite,
      }, 'sn plank');
    });

    test('genel rütbe üç skorun ortalamasıdır', () {
      final a = ProgramGeneratorService.assess(
        pushUps: 30,
        pullUps: 0,
        plankSeconds: 70,
      );
      expect(a.push, AthleteRank.proficient);
      expect(a.pull, AthleteRank.rookie);
      expect(a.coreLegs, AthleteRank.intermediate);
      expect(a.overall, AthleteRank.intermediate); // (3 + 0 + 2) / 3 ≈ 1.67
      expect(a.weakPatterns, contains(MovementPattern.pull));
      expect(a.weakPatterns, isNot(contains(MovementPattern.push)));

      expect(
        ProgramGeneratorService.assess(
          pushUps: 5,
          pullUps: 0,
          plankSeconds: 20,
        ).overall,
        AthleteRank.rookie,
      );
      expect(
        ProgramGeneratorService.assess(
          pushUps: 50,
          pullUps: 25,
          plankSeconds: 200,
        ).overall,
        AthleteRank.elite,
      );
      expect(
        ProgramGeneratorService.assess(
          pushUps: 40,
          pullUps: 16,
          plankSeconds: 130,
        ).overall,
        AthleteRank.advanced,
      );
    });

    test('rütbe → hareket havuzu eşlemesi', () {
      final pool = ProgramGeneratorService.allowedLevelsFor;
      const b = ExerciseLevel.beginner;
      const i = ExerciseLevel.intermediate;
      expect(pool(AthleteRank.rookie), {b});
      expect(pool(AthleteRank.rising), {b});
      expect(pool(AthleteRank.intermediate), {b, i});
      expect(pool(AthleteRank.proficient), {b, i});
      expect(pool(AthleteRank.advanced), ExerciseLevel.values.toSet());
      expect(pool(AthleteRank.elite), ExerciseLevel.values.toSet());
    });

    test('sıradaki rütbeye ilerleme', () {
      final p = ProgramGeneratorService.progressToNext(TestMetric.pushUps, 13);
      expect(p.remaining, 4); // 17'de Orta
      expect(p.progress, closeTo(0.5, 1e-9)); // 9..17 bandının ortası
      expect(
        ProgramGeneratorService.progressToNext(TestMetric.pullUps, 25).progress,
        1,
      );
      final o = ProgramGeneratorService.overallProgress(
        pushUps: 13,
        pullUps: 3,
        plankSeconds: 50,
      );
      expect(o.current, AthleteRank.rising);
      expect(o.next, AthleteRank.intermediate);
      expect(o.progress, inInclusiveRange(0.0, 1.0));
      expect(o.focus, isNotNull);
      final top = ProgramGeneratorService.overallProgress(
        pushUps: 60,
        pullUps: 30,
        plankSeconds: 240,
      );
      expect(top.next, isNull);
      expect(top.progress, 1);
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

    test('Çaylak / Gelişen: yalnızca Başlangıç hareketleri; Muscle-up / HSPU '
        '/ 90° Şınav önerilmez', () {
      for (final profile in _matrix().where(
        (p) => p.overallRank.index <= AthleteRank.rising.index,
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

    test('Orta / Yetkin: Başlangıç + Orta, İleri hareket yok', () {
      for (final profile in _matrix().where(
        (p) =>
            p.overallRank == AthleteRank.intermediate ||
            p.overallRank == AthleteRank.proficient,
      )) {
        for (final e in _service.eligibleExercises(profile)) {
          expect(e.level, isNot(ExerciseLevel.advanced), reason: e.id);
        }
      }
    });

    test('İleri / Elit: tüm katalog açık', () {
      final ids = _service
          .eligibleExercises(_profile(
            push: AthleteRank.elite,
            pull: AthleteRank.elite,
            core: AthleteRank.elite,
          ))
          .map((e) => e.id)
          .toSet();
      expect(ids, containsAll(eliteMoves));
      expect(ids.length, 80);
      expect(
        ProgramGeneratorService.allowedLevelsFor(AthleteRank.advanced),
        ExerciseLevel.values.toSet(),
      );
    });

    test('elit çekiş seviyesinde ağır çekiş varyasyonları öne çıkar', () {
      final program = _service.generate(_profile(
        env: TrainingEnvironment.homeBasic,
        days: 3,
        goal: TrainingGoal.strengthSkill,
        push: AthleteRank.elite,
        pull: AthleteRank.elite,
        core: AthleteRank.elite,
      ));
      final ids = _all(program).map((e) => e.exerciseId).toSet();
      expect(ids.intersection(eliteMoves), isNotEmpty);
    });
  });

  group('split', () {
    test('gün sayısına göre split seçimi', () {
      expect(
        ProgramGeneratorService.splitFor(2, AthleteRank.advanced),
        ProgramSplit.fullBody,
      );
      expect(
        ProgramGeneratorService.splitFor(3, AthleteRank.rookie),
        ProgramSplit.fullBody,
      );
      expect(
        ProgramGeneratorService.splitFor(3, AthleteRank.rising),
        ProgramSplit.fullBody,
      );
      expect(
        ProgramGeneratorService.splitFor(3, AthleteRank.intermediate),
        ProgramSplit.pushPullLegs,
      );
      expect(
        ProgramGeneratorService.splitFor(4, AthleteRank.rookie),
        ProgramSplit.upperLower,
      );
      expect(
        ProgramGeneratorService.splitFor(5, AthleteRank.elite),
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
            profile.overallRank.index <= AthleteRank.rising.index)) {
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
        rank: AthleteRank.rising,
        exerciseLevel: ExerciseLevel.beginner,
        isTimed: true,
      );
      expect(rx.value, 30);
      expect(rx.sets, 3);
    });
  });

  group('elit hacim', () {
    test('Elit bir kademe alttan daha fazla set ve daha kısa dinlenme alır', () {
      for (final goal in [TrainingGoal.hypertrophy, TrainingGoal.generalFitness]) {
        SetPrescription rx(AthleteRank r) => ProgramGeneratorService.prescriptionFor(
          goal: goal,
          rank: r,
          exerciseLevel: ExerciseLevel.intermediate,
          isTimed: false,
        );
        expect(rx(AthleteRank.elite).sets, rx(AthleteRank.advanced).sets + 1);
        expect(
          rx(AthleteRank.elite).restSeconds,
          lessThan(rx(AthleteRank.advanced).restSeconds),
        );
      }
    });
  });

  group('denge önceliği', () {
    test('Çekiş < İtiş ise çekiş hareketi artar ve günün başına gelir', () {
      final balanced = _service.generate(_profile(
        days: 2,
        push: AthleteRank.advanced,
        pull: AthleteRank.advanced,
        core: AthleteRank.advanced,
      ));
      final weakPull = _service.generate(_profile(
        days: 2,
        push: AthleteRank.advanced,
        pull: AthleteRank.rookie,
        core: AthleteRank.advanced,
        overall: AthleteRank.advanced,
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
          AthleteRank.intermediate,
          AthleteRank.intermediate,
          AthleteRank.intermediate,
        ),
        isEmpty,
      );
      expect(
        ProgramGeneratorService.weakPatternsOf(
          AthleteRank.elite,
          AthleteRank.elite,
          AthleteRank.rookie,
        ),
        {MovementPattern.legs, MovementPattern.core},
      );
    });
  });

  group('eski 4 kademeli kayıt (geriye uyumluluk)', () {
    test('eski ad / index değerleri çökmeden 6 kademeye eşlenir', () {
      expect(athleteRankFromJson('beginner'), AthleteRank.rookie);
      expect(athleteRankFromJson('intermediate'), AthleteRank.intermediate);
      expect(athleteRankFromJson('advanced'), AthleteRank.advanced);
      expect(athleteRankFromJson('elite'), AthleteRank.elite);
      expect(athleteRankFromJson(0), AthleteRank.rookie);
      expect(athleteRankFromJson(1), AthleteRank.intermediate);
      expect(athleteRankFromJson(3), AthleteRank.elite);
      expect(athleteRankFromJson(99), AthleteRank.rookie);
      expect(athleteRankFromJson(null), AthleteRank.rookie);
      expect(athleteRankFromJson('proficient'), AthleteRank.proficient);
    });

    final legacyJson = <String, dynamic>{
      'environment': 'gym',
      'daysPerWeek': 4,
      'goal': 'hypertrophy',
      'pushLevel': 'intermediate',
      'pullLevel': 'beginner',
      'coreLegsLevel': 'intermediate',
      'overallRank': 'intermediate',
      'lastTestedAt': '2026-12-17T10:00:00.000',
      'pushUpReps': 12,
      'pullUpReps': 2,
      'plankSeconds': 70,
    };

    test('eski kayıt okunur ve eski ölçek olarak işaretlenir', () {
      final p = UserTrainingProfile.fromJson(legacyJson);
      expect(p.isLegacyRankScale, isTrue);
      expect(p.pullLevel, AthleteRank.rookie);
      expect(p.overallRank, AthleteRank.intermediate);
    });

    test('test değerleri olan eski kayıt yeni eşiklerle derecelendirilir', () {
      final migrated = migrateLegacyProfile(
        UserTrainingProfile.fromJson(legacyJson),
      );
      expect(migrated.isLegacyRankScale, isFalse);
      expect(migrated.pushLevel, AthleteRank.rising); // 12 şınav
      expect(migrated.pullLevel, AthleteRank.rising); // 2 barfiks
      expect(migrated.coreLegsLevel, AthleteRank.intermediate); // 70 sn
      expect(migrated.overallRank, AthleteRank.rising);
      expect(migrated.environment, TrainingEnvironment.gym);
      expect(migrated.lastTestedAt, DateTime(2026, 12, 17, 10));
      expect(migrated.toJson()['rankScale'], kAthleteRankScale);
    });

    test('elle seçilmiş eski kayıt ad eşlemesini korur', () {
      final json = Map<String, dynamic>.from(legacyJson)
        ..remove('pushUpReps')
        ..remove('pullUpReps')
        ..remove('plankSeconds')
        ..['overallRank'] = 'beginner';
      final migrated = migrateLegacyProfile(UserTrainingProfile.fromJson(json));
      expect(migrated.overallRank, AthleteRank.rookie);
      expect(migrated.isLegacyRankScale, isFalse);
      expect(migrated.hasSelfSelectedLevel, isTrue);
    });

    test('güncel kayıt olduğu gibi kalır', () {
      final current = _profile();
      expect(identical(migrateLegacyProfile(current), current), isTrue);
    });
  });

  group('kalıcılık modeli', () {
    test('UserTrainingProfile JSON gidiş-dönüş', () {
      final profile = UserTrainingProfile(
        environment: TrainingEnvironment.homeBasic,
        daysPerWeek: 4,
        goal: TrainingGoal.strengthSkill,
        pushLevel: AthleteRank.advanced,
        pullLevel: AthleteRank.intermediate,
        coreLegsLevel: AthleteRank.elite,
        overallRank: AthleteRank.advanced,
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
      expect(restored.overallRank, AthleteRank.rookie);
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
