// test/domain/coach_assistant_service_test.dart

import 'package:calisthenics_app/data/repositories/fake_exercise_repository.dart';
import 'package:calisthenics_app/domain/enums/exercise_level.dart';
import 'package:calisthenics_app/domain/enums/exercise_type.dart';
import 'package:calisthenics_app/domain/enums/muscle_compartment.dart';
import 'package:calisthenics_app/domain/models/muscle_recovery_state.dart';
import 'package:calisthenics_app/domain/services/coach_assistant_service.dart';
import 'package:calisthenics_app/domain/services/recovery_calculator.dart';
import 'package:flutter_test/flutter_test.dart';

/// [hoursAgo] saat önce, [fatigue] yorgunlukla, [hours] saatlik toparlanmayla
/// çalışılmış kompartıman kaydı.
CompartmentRecoveryRecord _record(
  MuscleCompartment c,
  DateTime now, {
  double hoursAgo = 1,
  double hours = 48,
  double fatigue = 1.0,
}) {
  return CompartmentRecoveryRecord(
    compartment: c,
    lastTrainedAt: now.subtract(Duration(minutes: (hoursAgo * 60).round())),
    recoveryHours: hours,
    averageRir: 2,
    load: 100,
    fatigue: fatigue,
    sufficientStimulus: true,
  );
}

void main() {
  final service = CoachAssistantService(
    catalog: FakeExerciseRepository.catalogExercises,
  );
  final now = DateTime(2026, 12, 2, 18);

  test('catalog has 80 exercises', () {
    expect(FakeExerciseRepository.catalogExercises, hasLength(80));
  });

  group('normalizeTurkish', () {
    test('lowercases Turkish letters and strips punctuation', () {
      expect(normalizeTurkish('GÖĞÜS İçin Şınav?'), 'gogus icin sinav');
      expect(normalizeTurkish('Toparlanma oranım neden %0 değil?'),
          'toparlanma oranim neden %0 degil');
    });
  });

  group('intent detection', () {
    test('quick question chips map to their intents', () {
      expect(service.detectIntent(kCoachQuickQuestions[0]),
          CoachIntent.beginnerProgram);
      expect(service.detectIntent(kCoachQuickQuestions[1]),
          CoachIntent.recoveryToday);
      expect(service.detectIntent(kCoachQuickQuestions[2]), CoachIntent.terms);
      expect(service.detectIntent(kCoachQuickQuestions[3]),
          CoachIntent.beginnerProgram);
      expect(service.detectIntent(kCoachQuickQuestions[4]),
          CoachIntent.recoveryExplanation);
    });

    test('free text phrasings', () {
      expect(service.detectIntent('bugün ne çalışayım'),
          CoachIntent.recoveryToday);
      expect(service.detectIntent('hangi bölge dinlenmiş'),
          CoachIntent.recoveryToday);
      expect(service.detectIntent('yorgun muyum?'), CoachIntent.recoveryToday);
      expect(service.detectIntent('Göğsümü nasıl büyütürüm'),
          CoachIntent.regionExercises);
      expect(service.detectIntent('kas ağrısı normal mi'), CoachIntent.terms);
      expect(service.detectIntent('MEV ne demek'), CoachIntent.terms);
      expect(service.detectIntent('selam'), CoachIntent.greeting);
      expect(service.detectIntent('hava nasıl olacak'), CoachIntent.fallback);
      expect(service.detectIntent('   '), CoachIntent.fallback);
    });

    test('region keywords with Turkish suffixes', () {
      expect(service.detectRegion('göğüs'), MuscleRegion.chest);
      expect(service.detectRegion('sırtım için'), MuscleRegion.back);
      expect(service.detectRegion('omuzlarım'), MuscleRegion.shoulders);
      expect(service.detectRegion('kollarımı'), MuscleRegion.arms);
      expect(service.detectRegion('bacak günü'), MuscleRegion.legs);
      expect(service.detectRegion('karnım'), MuscleRegion.core);
      expect(service.detectRegion('kolay bir hareket'), isNull);
    });
  });

  group('live recovery analysis', () {
    test('lists regions >= 80% (Antrenmana Hazır) and recommends 3 exercises', () {
      // Göğüs, omuz ve kol yeni çalışıldı (≈%2); diğer bölgeler hazır.
      final recovery = MuscleRecoveryState(compartments: {
        for (final c in [
          ...MuscleRegion.chest.compartments,
          ...MuscleRegion.shoulders.compartments,
          ...MuscleRegion.arms.compartments,
        ])
          c: _record(c, now),
      });

      final reply = service.reply(
        'Bugün hangi bölgeyi çalışmalıyım?',
        recovery: recovery,
        now: now,
      );

      expect(reply.intent, CoachIntent.recoveryToday);
      expect(reply.regions, hasLength(6));
      final byRegion = {for (final r in reply.regions) r.region: r.percent};
      expect(byRegion[MuscleRegion.chest], lessThan(kCoachRestedThreshold));
      expect(byRegion[MuscleRegion.legs], 100);
      expect(byRegion[MuscleRegion.back], 100);
      expect(kCoachRestedThreshold, 80);
      expect(reply.text, contains('Antrenmana Hazır (%80+)'));
      expect(reply.text, contains('Bacak %100'));
      expect(reply.text, contains('Sırt %100'));
      expect(reply.text, contains('Göğüs'));

      expect(reply.exercises, hasLength(3));
      for (final s in reply.exercises) {
        final region = CoachAssistantService.primaryRegion(s.exercise);
        expect(
          [MuscleRegion.back, MuscleRegion.legs, MuscleRegion.core],
          contains(region),
          reason: s.exercise.name,
        );
        expect(s.exercise.level, isNot(ExerciseLevel.advanced));
      }
      // Farklı ana bölgelerden seçilir.
      expect(
        reply.exercises
            .map((s) => CoachAssistantService.primaryRegion(s.exercise))
            .toSet(),
        hasLength(3),
      );
    });

    test('compartment percent follows the dose-dependent recovery model', () {
      final c = MuscleCompartment.quads;
      final recovery = MuscleRecoveryState(compartments: {
        c: _record(c, now, hoursAgo: 12, hours: 24, fatigue: 0.6),
      });
      final expected = recoveryPercentAt(
        fatigue: 0.6,
        requiredHours: 24,
        elapsedHours: 12,
      ).round();
      expect(CoachAssistantService.compartmentPercent(recovery, c, now),
          expected);
      // Concave eğri: 100 × (1 − 0.6 × 0.5^1.8) ≈ 82.8 (doğrusal: 70).
      expect(expected, 83);
    });

    test('no history: everything ready', () {
      final reply = service.recoveryToday(const MuscleRecoveryState(), now);
      expect(reply.regions.every((r) => r.percent == 100), isTrue);
      expect(reply.exercises, hasLength(3));
      expect(reply.text, contains('%100'));
    });

    test('everything tired: still suggests least fatigued exercises', () {
      final recovery = MuscleRecoveryState(compartments: {
        for (final c in MuscleCompartment.values) c: _record(c, now),
      });
      final reply = service.recoveryToday(recovery, now);
      expect(reply.text, contains('toparlanıyor'));
      expect(reply.exercises, isNotEmpty);
    });

    test('why not 0%: explains model with the user\'s live data', () {
      final c = MuscleCompartment.midChest;
      final recovery = MuscleRecoveryState(compartments: {
        c: _record(c, now, hoursAgo: 2, hours: 24, fatigue: 0.4),
      });
      final reply = service.reply(
        'Toparlanma oranım neden %0 değil?',
        recovery: recovery,
        now: now,
      );
      expect(reply.intent, CoachIntent.recoveryExplanation);
      expect(reply.text, contains('100 × (1 − F)'));
      expect(reply.text, contains('Orta Göğüs'));
      expect(reply.text, contains('F = 0.40'));
    });
  });

  group('beginner program', () {
    test('recommends the 4 foundational calisthenics moves with reasons', () {
      final reply = service.reply(
        'Hiç bilgim yok, nasıl başlamalıyım?',
        recovery: const MuscleRecoveryState(),
        now: now,
      );
      expect(reply.intent, CoachIntent.beginnerProgram);
      expect(reply.action, CoachActionType.applyBeginnerProgram);
      expect(reply.exercises.map((s) => s.exercise.id), [
        'incline_push_up',
        'australian_row',
        'standard_squat',
        'plank',
      ]);
      for (final s in reply.exercises) {
        expect(s.exercise.type, ExerciseType.calisthenics);
        expect(s.exercise.level, ExerciseLevel.beginner, reason: s.exercise.id);
        expect(s.reason, isNotEmpty);
      }
      expect(reply.text, contains('Plank: 3 set × 30 sn'));
    });

    test('home / no-equipment phrasing gets the same program', () {
      final reply = service.reply(
        'Evde ekipmansız program öner',
        recovery: const MuscleRecoveryState(),
        now: now,
      );
      expect(reply.intent, CoachIntent.beginnerProgram);
      expect(reply.text, contains('Evde'));
      expect(reply.exercises, hasLength(4));
    });

    test('builds a 3-day saveable program with timed plank', () {
      final program = service.buildBeginnerProgram(now);
      expect(program.id, kCoachBeginnerProgramId);
      expect(program.days, hasLength(3));
      expect(program.daysCount, 3);
      final plank =
          program.days.first.exercises.firstWhere((e) => e.exerciseId == 'plank');
      expect(plank.isTimed, isTrue);
      expect(program.days.first.exercises, hasLength(4));
    });
  });

  group('terms', () {
    test('RIR and MLI are explained together', () {
      final reply = service.reply(
        'RIR ve MLI nedir?',
        recovery: const MuscleRecoveryState(),
        now: now,
      );
      expect(reply.intent, CoachIntent.terms);
      expect(reply.text, contains('RIR (Reps in Reserve'));
      expect(reply.text, contains('MLI (Kas Yük İndeksi)'));
      expect(reply.text, isNot(contains('MEV (')));
    });

    test('MEV, MRV and soreness', () {
      final reply = service.explainTerms('MEV ve MRV nedir, kas ağrısı?');
      expect(reply.text, contains('MEV (Minimum Etkili Hacim)'));
      expect(reply.text, contains('MRV (Maksimum Toparlanabilir Hacim)'));
      expect(reply.text, contains('Kas ağrısı (DOMS)'));
    });
  });

  group('region exercises', () {
    test('filters the 80-exercise catalog by region and level', () {
      for (final region in MuscleRegion.values) {
        final list = service.exercisesForRegion(region);
        expect(list, isNotEmpty, reason: region.name);
        expect(list.length, lessThanOrEqualTo(6));
        for (final e in list) {
          expect(e.level, isNot(ExerciseLevel.advanced));
          expect(
            CoachAssistantService.regionShares(e)[region] ?? 0,
            greaterThanOrEqualTo(0.45),
            reason: '${region.name}: ${e.name}',
          );
        }
        // Başlangıç seviyesi önce gelir.
        final levels = list.map((e) => e.level.index).toList();
        expect(levels, orderedEquals([...levels]..sort()));
      }
    });

    test('chest message returns chest moves; "evde" keeps bodyweight only', () {
      final reply = service.reply(
        'evde göğüs çalışmak istiyorum',
        recovery: const MuscleRecoveryState(),
        now: now,
      );
      expect(reply.intent, CoachIntent.regionExercises);
      expect(reply.exercises, isNotEmpty);
      expect(
        reply.exercises.every(
          (s) => s.exercise.type == ExerciseType.calisthenics,
        ),
        isTrue,
      );
      expect(reply.exercises.map((s) => s.exercise.id),
          contains('incline_push_up'));
    });

    test('catalog includes bodybuilding moves when not restricted', () {
      final legs = service.exercisesForRegion(MuscleRegion.legs, limit: 40);
      expect(legs.any((e) => e.type == ExerciseType.bodybuilding), isTrue);
    });
  });

  test('fallback offers the quick questions', () {
    final reply = service.reply(
      'hava nasıl olacak',
      recovery: const MuscleRecoveryState(),
      now: now,
    );
    expect(reply.intent, CoachIntent.fallback);
    expect(reply.suggestions, kCoachQuickQuestions);
    expect(reply.text, contains('RIR, MLI'));
  });
}
