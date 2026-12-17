// test/domain/coach_user_context_test.dart
//
// Kullanıcı adı çözümlemesi ve Koç Asistanı'nın kullanıcı bağlamı.

import 'package:calisthenics_app/data/repositories/fake_exercise_repository.dart';
import 'package:calisthenics_app/domain/enums/exercise_type.dart';
import 'package:calisthenics_app/domain/enums/muscle_compartment.dart';
import 'package:calisthenics_app/domain/models/coach_user_context.dart';
import 'package:calisthenics_app/domain/models/custom_program.dart';
import 'package:calisthenics_app/domain/models/muscle_recovery_state.dart';
import 'package:calisthenics_app/domain/models/user_training_profile.dart';
import 'package:calisthenics_app/domain/models/workout_session_summary.dart';
import 'package:calisthenics_app/domain/services/coach_assistant_service.dart';
import 'package:calisthenics_app/domain/services/coach_user_context_builder.dart';
import 'package:calisthenics_app/domain/services/recovery_calculator.dart';
import 'package:calisthenics_app/presentation/providers/user_name_provider.dart';
import 'package:flutter_test/flutter_test.dart';

CustomProgramExercise _ex(String id) => CustomProgramExercise(
      exerciseId: id,
      exerciseName: id,
      sets: 3,
      value: 10,
      isTimed: false,
    );

final _program = CustomProgram(
  id: 'generated_1',
  name: 'Bana Özel · Push / Pull / Legs',
  daysCount: 3,
  createdAt: DateTime(2026, 12, 10),
  days: [
    CustomProgramDay(
      dayIndex: 1,
      name: 'İtiş Günü',
      exercises: [_ex('a'), _ex('b'), _ex('c'), _ex('d'), _ex('e')],
    ),
    CustomProgramDay(
      dayIndex: 2,
      name: 'Çekiş Günü',
      exercises: [_ex('f'), _ex('g'), _ex('h'), _ex('i')],
    ),
    CustomProgramDay(
      dayIndex: 3,
      name: 'Bacak Günü',
      exercises: [_ex('j'), _ex('k'), _ex('l')],
    ),
  ],
);

final _olderProgram = CustomProgram(
  id: 'old',
  name: 'Eski Plan',
  daysCount: 1,
  createdAt: DateTime(2026, 1, 1),
  days: const [CustomProgramDay(dayIndex: 1, name: 'Gün 1', exercises: [])],
);

final _profile = UserTrainingProfile(
  environment: TrainingEnvironment.gym,
  daysPerWeek: 4,
  goal: TrainingGoal.hypertrophy,
  pushLevel: AthleteRank.advanced,
  pullLevel: AthleteRank.proficient,
  coreLegsLevel: AthleteRank.intermediate,
  overallRank: AthleteRank.proficient,
  lastTestedAt: DateTime(2026, 12, 9),
  pushUpReps: 38,
  pullUpReps: 12,
  plankSeconds: 80,
);

WorkoutSessionSummary _session(String id, DateTime at, double mli) =>
    WorkoutSessionSummary(
      id: id,
      completedAt: at,
      durationSeconds: 1800,
      exercisesDone: const ['push_up'],
      totalMliWorkload: mli,
    );

void main() {
  // Seri hesabı gerçek saate göre yapıldığı için zaman bugüne bağlıdır.
  final now = DateTime.now();

  group('Kullanıcı adı çözümlemesi', () {
    test('kayıtlı ad önceliklidir ve temizlenir', () {
      expect(resolveDisplayName(stored: '  Efekan   Adalı ', linkedName: 'X'),
          'Efekan Adalı');
      expect(firstNameOf('Efekan Adalı'), 'Efekan');
    });

    test('kayıt yoksa Google adı, o da yoksa "Sporcu"', () {
      expect(resolveDisplayName(stored: null, linkedName: 'Ayşe Kaya'),
          'Ayşe Kaya');
      expect(resolveDisplayName(stored: '   ', linkedName: null), 'Sporcu');
      expect(resolveDisplayName(), kFallbackUserName);
      expect(firstNameOf(''), 'Sporcu');
      expect(normalizeUserName('   '), isNull);
    });

    test('çok uzun ad sınırda kesilir', () {
      final long = 'A' * 80;
      expect(normalizeUserName(long), hasLength(kMaxUserNameLength));
    });
  });

  group('CoachUserContext', () {
    CoachUserContext build() => buildCoachUserContext(
          displayName: 'Efekan Adalı',
          now: now,
          trainingProfile: _profile,
          programs: [_olderProgram, _program],
          sessions: [
            _session('s1', now, 420),
            _session('s2', now.subtract(const Duration(days: 1)), 380),
            _session('s3', now.subtract(const Duration(days: 16)), 300),
          ],
          recovery: MuscleRecoveryState(
            compartments: {
              MuscleCompartment.midChest: CompartmentRecoveryRecord(
                compartment: MuscleCompartment.midChest,
                lastTrainedAt: now.subtract(const Duration(hours: 2)),
                recoveryHours: 48,
                averageRir: 2,
                load: 100,
                fatigue: 1.0,
                sufficientStimulus: true,
              ),
            },
          ),
          heightCm: 180,
          weightKg: 78.5,
        );

    test('rütbe, ortam, hedef, program ve geçmişi eksiksiz içerir', () {
      final ctx = build();
      expect(ctx.firstName, 'Efekan');
      expect(ctx.rank, AthleteRank.proficient);
      expect(ctx.activeProgram?.name, _program.name, reason: 'en yeni program');
      expect(ctx.programCount, 2);
      expect(ctx.totalWorkouts, 3);
      expect(ctx.streakDays, 2);
      expect(ctx.weeklyWorkouts, 2);
      expect(ctx.weeklyMli, 800);
      expect(ctx.lastWorkoutMli, 420);
      expect(ctx.hasRecoveryData, isTrue);
      expect(ctx.regionReadiness[MuscleRegion.chest], lessThan(80));
      expect(ctx.regionReadiness[MuscleRegion.legs], 100);

      final summary = ctx.toSummary(now);
      for (final part in [
        'Ad: Efekan Adalı',
        'Sporcu rütbesi: Yetkin (4. kademe / 6)',
        'İtiş İleri, 38 şınav',
        'Çekiş Yetkin, 12 barfiks',
        'Plank Orta, 80 sn',
        'Son test: 09.12.2026',
        'Antrenman ortamı: Spor Salonu',
        'Haftalık gün: 4',
        'Ana hedef: Kas Gelişimi',
        'Aktif program: Bana Özel · Push / Pull / Legs · 3 gün, 12 hareket',
        'İtiş Günü (5 hareket), Çekiş Günü (4 hareket), Bacak Günü (3 hareket)',
        'Boy 180 cm · Kilo 78.5 kg',
        'toplam 3 antrenman, 2 günlük seri',
        'Son antrenman: Bugün (MLI 420)',
        'Haftalık kas yükü: MLI 800',
        'Kas toparlanması: Göğüs %',
      ]) {
        expect(summary, contains(part), reason: part);
      }
    });

    test('system prompt adı ve tüm bağlamı taşır', () {
      final prompt = build().toSystemPrompt(now);
      expect(prompt, contains('adıyla (Efekan)'));
      expect(prompt, contains('KULLANICI BAĞLAMI'));
      expect(prompt, contains('Antrenman ortamı: Spor Salonu'));
      expect(prompt, contains('Aktif program: Bana Özel'));
    });

    test('bilinmeyen bilgiler güvenli şekilde atlanır', () {
      final ctx = buildCoachUserContext(displayName: 'Sporcu', now: now);
      final summary = ctx.toSummary(now);
      expect(summary, contains('Seviye testi: henüz yapılmadı'));
      expect(summary, contains('Aktif program: yok'));
      expect(summary, isNot(contains('Boy')));
      expect(summary, contains('kayıtlı yük yok'));
      expect(ctx.bmi, isNull);
    });
  });

  group('Kişiselleştirilmiş koç yanıtları', () {
    final service = CoachAssistantService(
      catalog: FakeExerciseRepository.catalogExercises,
    );
    final ctx = buildCoachUserContext(
      displayName: 'Efekan Adalı',
      now: now,
      trainingProfile: _profile,
      programs: [_program],
    );
    CoachReply ask(String m, {CoachUserContext? user}) => service.reply(
          m,
          recovery: const MuscleRecoveryState(),
          now: now,
          user: user ?? ctx,
        );

    test('selam ve karşılama adla hitap eder, bağlamı anar', () {
      final reply = ask('selam');
      expect(reply.intent, CoachIntent.greeting);
      expect(reply.text, startsWith('Merhaba Efekan, ben koç asistanın.'));
      expect(reply.text, contains('Yetkin rütbesindesin'));
      expect(reply.text, contains('spor salonunda haftada 4 gün'));
      expect(reply.text, contains('Aktif programın: Bana Özel'));
      expect(reply.text, isNot(contains('Sporcu')));
    });

    test('profil sorusu tüm özeti döner', () {
      for (final q in ['profilim', 'rütbem ne?', 'beni tanıyor musun']) {
        expect(service.detectIntent(q), CoachIntent.profileSummary, reason: q);
      }
      final reply = ask('Rütbem ne?');
      expect(reply.text, startsWith('Efekan, senin hakkında bildiklerim'));
      expect(reply.text, contains('Yetkin'));
      expect(reply.text, contains('Spor Salonu'));
      expect(reply.text, contains('Kas Gelişimi'));
      expect(reply.text, contains('İtiş Günü (5 hareket)'));
    });

    test('bugün sorusu adla başlar ve aktif programı anar', () {
      final reply = ask('Bugün hangi bölgeyi çalışmalıyım?');
      expect(reply.intent, CoachIntent.recoveryToday);
      expect(reply.text, startsWith('Efekan, bugünkü durumun:'));
      expect(reply.text, contains('Aktif programın Bana Özel'));
    });

    test('ekipmansız kullanıcıya bölge önerisi yalnızca vücut ağırlığı', () {
      final home = buildCoachUserContext(
        displayName: 'Efekan',
        now: now,
        trainingProfile:
            _profile.copyWith(environment: TrainingEnvironment.homeNoEquipment),
      );
      final reply = ask('göğüs', user: home);
      expect(reply.text, contains('ekipmansız çalıştığın için'));
      expect(reply.exercises, isNotEmpty);
      for (final s in reply.exercises) {
        expect(s.exercise.type, ExerciseType.calisthenics);
      }
    });

    test('ileri rütbeye başlangıç planında kişisel programa yönlendirir', () {
      final reply = ask('Hiç bilgim yok, nasıl başlamalıyım?');
      expect(reply.intent, CoachIntent.beginnerProgram);
      expect(reply.text, contains('Yetkin rütbesindesin'));
      expect(reply.text, contains('Bana Özel Program'));
    });

    test('bağlam yoksa yanıtlar eskisi gibi kalır', () {
      final plain = service.reply('selam',
          recovery: const MuscleRecoveryState(), now: now);
      expect(plain.text, startsWith('Merhaba! Ben koç asistanın.'));
      final generic = ask('selam',
          user: buildCoachUserContext(displayName: 'Sporcu', now: now));
      expect(generic.text, startsWith('Merhaba Sporcu, ben koç asistanın.'));
    });
  });
}
