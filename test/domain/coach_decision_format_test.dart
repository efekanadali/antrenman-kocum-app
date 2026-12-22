// test/domain/coach_decision_format_test.dart
//
// Koç yanıt biçimi: önce tek cümlelik karar, sonra en fazla 3 kısa madde;
// kararlar bugünkü program gününe ve o günün kaslarının toparlanmasına dayanır.

import 'package:calisthenics_app/data/repositories/fake_exercise_repository.dart';
import 'package:calisthenics_app/domain/enums/muscle_compartment.dart';
import 'package:calisthenics_app/domain/models/coach_user_context.dart';
import 'package:calisthenics_app/domain/models/custom_program.dart';
import 'package:calisthenics_app/domain/models/muscle_recovery_state.dart';
import 'package:calisthenics_app/domain/models/user_training_profile.dart';
import 'package:calisthenics_app/domain/models/workout_session_summary.dart';
import 'package:calisthenics_app/domain/services/coach_assistant_service.dart';
import 'package:calisthenics_app/domain/services/coach_user_context_builder.dart';
import 'package:calisthenics_app/domain/services/recovery_calculator.dart';
import 'package:flutter_test/flutter_test.dart';

CustomProgramDay _day(int index, String name, List<String> ids) =>
    CustomProgramDay(
      dayIndex: index,
      name: name,
      exercises: [
        for (final id in ids)
          CustomProgramExercise(
            exerciseId: id,
            exerciseName: FakeExerciseRepository.catalogExercises
                .firstWhere((e) => e.id == id)
                .name,
            sets: 3,
            value: 8,
            isTimed: false,
          ),
      ],
    );

final _program = CustomProgram(
  id: 'p',
  name: 'Haftalık Plan',
  daysCount: 2,
  createdAt: DateTime(2026, 1, 1),
  days: [
    _day(1, 'Çekiş Günü', ['standard_pull_up']),
    _day(2, 'Bacak Günü', ['standard_squat']),
  ],
);

UserTrainingProfile _profile(AthleteRank rank) => UserTrainingProfile(
      environment: TrainingEnvironment.gym,
      daysPerWeek: 2,
      goal: TrainingGoal.hypertrophy,
      pushLevel: rank,
      pullLevel: rank,
      coreLegsLevel: rank,
      overallRank: rank,
      lastTestedAt: DateTime(2026, 1, 1),
      pushUpReps: 30,
      pullUpReps: 12,
      plankSeconds: 80,
    );

void main() {
  final service = CoachAssistantService(
    catalog: FakeExerciseRepository.catalogExercises,
  );
  // Çarşamba.
  final now = DateTime(2026, 12, 2, 18);

  /// [percents]: kompartıman → o anki toparlanma yüzdesi.
  MuscleRecoveryState recoveryOf(Map<MuscleCompartment, int> percents) =>
      MuscleRecoveryState(compartments: {
        for (final MapEntry(key: c, value: p) in percents.entries)
          c: CompartmentRecoveryRecord(
            compartment: c,
            lastTrainedAt: now,
            recoveryHours: 48,
            averageRir: 2,
            load: 100,
            fatigue: 1 - p / 100,
            sufficientStimulus: true,
          ),
      });

  WorkoutSessionSummary session(DateTime at) => WorkoutSessionSummary(
        id: '$at',
        completedAt: at,
        durationSeconds: 600,
        exercisesDone: const ['x'],
        totalMliWorkload: 100,
      );

  CoachReply ask(
    String message, {
    Map<MuscleCompartment, int> percents = const {},
    CustomProgram? program,
    AthleteRank? rank = AthleteRank.proficient,
    List<DateTime> done = const [],
    bool anonymous = false,
  }) {
    final recovery = recoveryOf(percents);
    final CoachUserContext? user = anonymous
        ? null
        : buildCoachUserContext(
            displayName: 'Efekan Adalı',
            now: now,
            trainingProfile: rank == null ? null : _profile(rank),
            programs: [?program],
            sessions: done.map(session).toList(),
            recovery: recovery,
          );
    return service.reply(message, recovery: recovery, now: now, user: user);
  }

  const today = 'Bugün hangi bölgeyi çalışmalıyım?';

  test('her yanıt tek cümlelik karar + en fazla 3 maddedir', () {
    const questions = [
      ...kCoachQuickQuestions,
      'göğüs',
      'evde sırt',
      'MEV, MRV, RIR, MLI ve kas ağrısı nedir',
      'toparlanma nedir',
      'omzum ağrıyor',
      'dizim ağrıyor',
      'barfikste takıldım',
      'rütbem ne',
      'hava nasıl olacak',
    ];
    final states = <Map<MuscleCompartment, int>>[
      {},
      {MuscleCompartment.lats: 30, MuscleCompartment.midChest: 60},
      {for (final c in MuscleCompartment.values) c: 20},
    ];
    for (final q in questions) {
      for (final percents in states) {
        for (final program in [null, _program]) {
          for (final rank in [null, AthleteRank.rookie, AthleteRank.elite]) {
            for (final anonymous in [true, false]) {
              final reply = ask(q,
                  percents: percents,
                  program: program,
                  rank: rank,
                  anonymous: anonymous);
              final reason = '$q → ${reply.text}';
              expect(reply.decision, endsWith('.'), reason: reason);
              expect(
                RegExp(r'[.!?](\s|$)').allMatches(reply.decision).length,
                1,
                reason: reason,
              );
              expect(reply.decision.length, lessThan(130), reason: reason);
              expect(reply.points.length, lessThanOrEqualTo(kCoachMaxPoints),
                  reason: reason);
              expect(reply.text, startsWith(reply.decision));
            }
          }
        }
      }
    }
  });

  group('bugünün kararı', () {
    test('hazırsa programdaki seansa yönlendirir, ilk hareketi ve RIR verir',
        () {
      final reply = ask(today,
          percents: {MuscleCompartment.lats: 85}, program: _program);
      expect(
        reply.decision,
        'Efekan, bugün sırtın %85 hazır, Çekiş Günü seansına doğrudan '
        'girebilirsin.',
      );
      expect(reply.points.first,
          'İlk adım: Standard Pull-up: 3 set × 8 tekrar.');
      expect(reply.points.last, contains('Yetkin rütbesi için'));
      expect(reply.points.last, contains('RIR 1–2'));
      // Seçim kullanıcıya bırakılmaz.
      expect(reply.regions, isEmpty);
      expect(reply.exercises, isEmpty);
    });

    test('RIR hedefi rütbeye göre değişir', () {
      final reply = ask(today, program: _program, rank: AthleteRank.rookie);
      expect(reply.points.last, contains('Çaylak rütbesi için'));
      expect(reply.points.last, contains('RIR 2–3'));
    });

    test('o gün çalışmayan yorgun kas kararı değiştirmez', () {
      final reply = ask(today, percents: {
        MuscleCompartment.lowerBack: 10,
        MuscleCompartment.midChest: 10,
      }, program: _program);
      expect(reply.decision, contains('sırtın %100 hazır'));
    });

    test('kısmi toparlanmada seansı hafifletir', () {
      final reply = ask(today,
          percents: {MuscleCompartment.lats: 60}, program: _program);
      expect(reply.decision,
          'Efekan, bugün Çekiş Günü seansını hafif yap, sırtın henüz %60 hazır.');
    });

    test('kas yorgunsa hazır olan başka güne geçirir, yoksa dinlendirir', () {
      final swap = ask(today,
          percents: {MuscleCompartment.lats: 30}, program: _program);
      expect(swap.decision, contains('Çekiş Günü yerine Bacak Günü'));
      expect(swap.points.first, contains('Squat'));

      final rest = ask(today,
          percents: {for (final c in MuscleCompartment.values) c: 30},
          program: _program);
      expect(rest.decision, startsWith('Efekan, bugün dinlen'));
    });

    test('sıradaki gün bu hafta yapılan antrenman sayısına göredir', () {
      final reply =
          ask(today, program: _program, done: [DateTime(2026, 11, 30, 12)]);
      expect(reply.decision, contains('Bacak Günü'));
    });

    test('bugün antrenman yapıldıysa ya da hafta bittiyse dinlendirir', () {
      expect(ask(today, program: _program, done: [now]).decision,
          contains('antrenmanını zaten yaptın'));
      expect(
        ask(today, program: _program, done: [
          DateTime(2026, 11, 30, 12),
          DateTime(2026, 12, 1, 12),
        ]).decision,
        contains('2 günlük planını tamamladın'),
      );
    });

    test('program yoksa tek bölge ve ilk hareket seçer', () {
      final reply = ask(today, percents: {
        for (final c in MuscleRegion.chest.compartments) c: 20,
      });
      expect(reply.decision, matches(r'^Efekan, bugün \S+ çalıştır, %100'));
      expect(reply.points.first,
          contains(reply.exercises.first.exercise.name));
    });
  });

  group('sorun bildirimi', () {
    test('bölgesel ağrıda o bölgeyi dinlendirir', () {
      expect(service.detectIntent('omzum ağrıyor'), CoachIntent.pain);
      final reply = ask('omzum ağrıyor');
      expect(reply.decision, contains('omuzlarını zorlama'));
      expect(reply.points.join(), contains('fizyoterapiste'));
      expect(reply.points.first, isNot(contains('omuz')));
    });

    test('eklem ağrısında başka bölge önermez, göğüste acil uyarısı verir', () {
      final knee = ask('dizim ağrıyor');
      expect(knee.decision, contains('dizini zorlama'));
      expect(knee.points.first, isNot(contains('devam et')));
      expect(ask('göğsüm ağrıyor').points.last, contains('112'));
    });

    test('genel kas ağrısı terim açıklaması olarak kalır', () {
      expect(service.detectIntent('belki kas ağrısı normaldir'),
          CoachIntent.terms);
    });

    test('takılmada test değerine göre somut set verir', () {
      final reply = ask('Barfikste takıldım');
      expect(reply.intent, CoachIntent.plateau);
      expect(reply.decision, startsWith('Efekan, barfikste'));
      expect(reply.points.first, contains('5 set × 6 tekrar'));
    });
  });

  test('bölge sorusunda yorgun kas için çalışma önermez', () {
    final reply = ask('göğüs', percents: {MuscleCompartment.midChest: 30});
    expect(reply.decision, contains('göğsün yalnızca %30 hazır'));
    expect(reply.decision, contains('dinlendir'));
  });

  test('system prompt karar biçimini ve bugünkü günü taşır', () {
    final prompt = buildCoachUserContext(
      displayName: 'Efekan',
      now: now,
      programs: [_program],
      recovery: recoveryOf({MuscleCompartment.lats: 85}),
    ).toSystemPrompt(now);
    expect(prompt, contains('tek cümlelik net karar'));
    expect(prompt, contains('en fazla 3 kısa madde'));
    expect(prompt, contains('Sıradaki program günü: Çekiş Günü (bugün)'));
    expect(prompt, contains('Sırt %85'));
  });
}
