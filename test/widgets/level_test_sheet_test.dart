// test/widgets/level_test_sheet_test.dart
//
// Tek ekranlık Seviye Testi akışı: form → sonuç kartı → programı kaydet.

import 'dart:convert';

import 'package:calisthenics_app/domain/models/custom_program.dart';
import 'package:calisthenics_app/domain/models/user_training_profile.dart';
import 'package:calisthenics_app/data/repositories/fake_exercise_repository.dart';
import 'package:calisthenics_app/domain/models/workout_session_summary.dart';
import 'package:calisthenics_app/domain/services/exercise_mli_resolver.dart';
import 'package:calisthenics_app/presentation/providers/custom_program_provider.dart';
import 'package:calisthenics_app/presentation/providers/exercise_list_provider.dart';
import 'package:calisthenics_app/presentation/providers/muscle_recovery_provider.dart';
import 'package:calisthenics_app/presentation/providers/workout_history_provider.dart';
import 'package:calisthenics_app/presentation/screens/stats_screen.dart';
import 'package:calisthenics_app/presentation/providers/training_profile_provider.dart';
import 'package:calisthenics_app/presentation/theme/app_theme.dart';
import 'package:calisthenics_app/presentation/widgets/level_test_sheet.dart';
import 'package:calisthenics_app/presentation/widgets/training_level_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Bulut senkronizasyonu olmadan yerel listeyle çalışan notifier.
class _LocalNotifier extends CustomProgramNotifier {
  @override
  Future<List<CustomProgram>> build() async {
    // Yerel okuma gecikmesi: kayıt, yükleme bitmeden yapılmamalı.
    await Future<void>.delayed(const Duration(milliseconds: 50));
    return [_existing];
  }

  @override
  Future<void> addProgram(CustomProgram program) async {
    state = AsyncData([program, ...?state.value]);
  }
}

final _existing = CustomProgram(
  id: 'existing',
  name: 'Eski Plan',
  daysCount: 1,
  createdAt: DateTime(2026, 1, 1),
  days: const [CustomProgramDay(dayIndex: 1, name: 'Gün 1', exercises: [])],
);

Future<ProviderContainer> _pump(WidgetTester tester) async {
  tester.view.physicalSize = const Size(1000, 2400);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [customProgramProvider.overrideWith(_LocalNotifier.new)],
      child: const MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(child: TrainingLevelCard()),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return ProviderScope.containerOf(
    tester.element(find.byType(TrainingLevelCard)),
  );
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('mini test → sonuç kartı → program kaydı ve profil kalıcılığı',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    final container = await _pump(tester);

    expect(find.byKey(const ValueKey('training-level-empty')), findsOneWidget);
    await _tap(tester, find.byKey(const ValueKey('training-level-start')));
    expect(find.byType(LevelTestSheet), findsOneWidget);

    // Ortam çipleri kısa etiketle tek satırda görünür.
    expect(find.text('Temel Set'), findsOneWidget);
    expect(find.text('Temel Ekipman'), findsNothing);
    await _tap(tester, find.byKey(const ValueKey('level-env-gym')));
    await _tap(tester, find.byKey(const ValueKey('level-days-4')));
    await _tap(tester, find.byKey(const ValueKey('level-goal-hypertrophy')));
    Text rankText(String id) =>
        tester.widget<Text>(find.byKey(ValueKey('level-test-$id-rank')));

    // Varsayılan 10 şınav = Gelişen (gümüş).
    expect(rankText('push').data, 'Gelişen');
    expect(rankText('push').style!.color, AppColors.rankText(1));
    // 8 şınav → Çaylak: metin ve küçük arma bronza döner.
    await _tap(tester, find.byKey(const ValueKey('level-test-push-minus')));
    await _tap(tester, find.byKey(const ValueKey('level-test-push-minus')));
    expect(rankText('push').data, 'Çaylak');
    expect(rankText('push').style!.color, AppColors.rankText(0));
    expect(
      find.byKey(const ValueKey('level-test-push-badge-rookie')),
      findsOneWidget,
    );
    // Şınav 8 → 17, barfiks 2 → 6, plank 45 → 70: hepsi Orta (zümrüt).
    for (var i = 0; i < 9; i++) {
      await _tap(tester, find.byKey(const ValueKey('level-test-push-plus')));
    }
    for (var i = 0; i < 4; i++) {
      await _tap(tester, find.byKey(const ValueKey('level-test-pull-plus')));
    }
    for (var i = 0; i < 5; i++) {
      await _tap(tester, find.byKey(const ValueKey('level-test-plank-plus')));
    }
    for (final id in ['push', 'pull', 'plank']) {
      expect(rankText(id).data, 'Orta', reason: id);
      expect(rankText(id).style!.color, AppColors.rankText(2), reason: id);
    }

    await _tap(tester, find.byKey(const ValueKey('level-calculate')));
    expect(find.byKey(const ValueKey('level-result-card')), findsOneWidget);
    expect(find.byKey(const ValueKey('training-rank-badge')), findsOneWidget);
    final title = tester.widget<Text>(
      find.byKey(const ValueKey('training-rank-label')),
    );
    expect(title.data, 'Orta');
    expect(title.style!.color, AppColors.rankText(2));
    expect(find.text('Bana Özel · Üst / Alt'), findsOneWidget);

    await _tap(tester, find.byKey(const ValueKey('level-save-program')));
    expect(find.byType(LevelTestSheet), findsNothing);

    // Mevcut program korunur; yeni program en yeni (aktif) olarak eklenir.
    final programs = container.read(customProgramProvider).value!;
    expect(programs.map((p) => p.id), [programs.first.id, 'existing']);
    expect(programs.first.days, hasLength(4));
    expect(programs.first.createdAt.isAfter(_existing.createdAt), isTrue);

    final profile = container.read(trainingProfileProvider)!;
    expect(profile.environment, TrainingEnvironment.gym);
    expect(profile.daysPerWeek, 4);
    expect(profile.goal, TrainingGoal.hypertrophy);
    expect(profile.overallRank, AthleteRank.intermediate);
    expect(profile.pushUpReps, 17);
    expect(profile.lastTestedAt, isNotNull);

    final prefs = await SharedPreferences.getInstance();
    final stored = jsonDecode(prefs.getString(kTrainingProfileStorageKey)!);
    expect(stored['overallRank'], 'intermediate');
    expect(stored['rankScale'], kAthleteRankScale);

    // Profil kartı derece özetine ve "Testi Yenile"ye döner.
    expect(find.byKey(const ValueKey('training-level-summary')), findsOneWidget);
    expect(find.byKey(const ValueKey('training-level-retest')), findsOneWidget);
    expect(
      find.byKey(const ValueKey('training-level-next-rank')),
      findsOneWidget,
    );
    expect(find.text('Sıradaki rütbe: Yetkin'), findsOneWidget);
  });

  testWidgets('"Seviyemi kendim seçeyim" testi atlar', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final container = await _pump(tester);

    await _tap(tester, find.byKey(const ValueKey('training-level-start')));
    await _tap(tester, find.byKey(const ValueKey('level-self-select-toggle')));
    expect(find.byKey(const ValueKey('level-test-push')), findsNothing);
    await _tap(tester, find.byKey(const ValueKey('level-rank-advanced')));
    await _tap(tester, find.byKey(const ValueKey('level-calculate')));
    expect(find.text('İleri'), findsWidgets);

    // Geri dönülünce form korunur.
    await _tap(tester, find.byKey(const ValueKey('level-back')));
    expect(find.byKey(const ValueKey('level-rank-advanced')), findsOneWidget);
    await _tap(tester, find.byKey(const ValueKey('level-calculate')));
    await _tap(tester, find.byKey(const ValueKey('level-save-program')));

    final profile = container.read(trainingProfileProvider)!;
    expect(profile.overallRank, AthleteRank.advanced);
    expect(profile.pullLevel, AthleteRank.advanced);
    expect(profile.hasSelfSelectedLevel, isTrue);
  });

  testWidgets('kayıtlı profil açılışta geri yüklenir', (tester) async {
    SharedPreferences.setMockInitialValues({
      kTrainingProfileStorageKey: jsonEncode(
        const UserTrainingProfile(
          environment: TrainingEnvironment.homeBasic,
          daysPerWeek: 5,
          goal: TrainingGoal.strengthSkill,
          pushLevel: AthleteRank.elite,
          pullLevel: AthleteRank.advanced,
          coreLegsLevel: AthleteRank.advanced,
          overallRank: AthleteRank.advanced,
        ).toJson(),
      ),
    });
    await _pump(tester);
    expect(find.byKey(const ValueKey('training-level-summary')), findsOneWidget);
    expect(find.text('Elit'), findsOneWidget);
    expect(find.textContaining('Ev - Temel Ekipman'), findsOneWidget);
  });

  testWidgets('eski 4 kademeli kayıt çökmeden yeni rütbelere taşınır',
      (tester) async {
    SharedPreferences.setMockInitialValues({
      kTrainingProfileStorageKey: jsonEncode({
        'environment': 'homeNoEquipment',
        'daysPerWeek': 3,
        'goal': 'generalFitness',
        'pushLevel': 'beginner',
        'pullLevel': 'beginner',
        'coreLegsLevel': 'intermediate',
        'overallRank': 'beginner',
        'pushUpReps': 5,
        'pullUpReps': 0,
        'plankSeconds': 70,
      }),
    });
    await _pump(tester);
    expect(find.byKey(const ValueKey('training-level-summary')), findsOneWidget);
    expect(
      tester.widget<Text>(find.byKey(const ValueKey('training-rank-label'))).data,
      // Yeni eşiklerle: Çaylak + Çaylak + Orta → (0 + 0 + 2) / 3 ≈ 0.67.
      'Gelişen',
    );
    final prefs = await SharedPreferences.getInstance();
    final stored = jsonDecode(prefs.getString(kTrainingProfileStorageKey)!);
    expect(stored['rankScale'], kAthleteRankScale);
    expect(stored['pushLevel'], 'rookie');
    expect(stored['coreLegsLevel'], 'intermediate');
  });

  group('Hazır rutin kartları seviye testini ortam ön seçili açar', () {
    final catalog = FakeExerciseRepository.catalogExercises;

    Future<ProviderContainer> pumpStats(WidgetTester tester) async {
      tester.view.physicalSize = const Size(1000, 3000);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      // Kayıtlı profil "Temel Ekipman"; kart seçimi bunun önüne geçmeli.
      SharedPreferences.setMockInitialValues({
        kTrainingProfileStorageKey: jsonEncode(
          const UserTrainingProfile(
            environment: TrainingEnvironment.homeBasic,
            daysPerWeek: 3,
            goal: TrainingGoal.generalFitness,
            pushLevel: AthleteRank.rookie,
            pullLevel: AthleteRank.rookie,
            coreLegsLevel: AthleteRank.rookie,
            overallRank: AthleteRank.rookie,
          ).toJson(),
        ),
      });
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            customProgramProvider.overrideWith(_LocalNotifier.new),
            workoutHistoryProvider.overrideWith(
              (ref) => Stream.value(const <WorkoutSessionSummary>[]),
            ),
            exerciseListProvider.overrideWith((ref) async => catalog),
            exerciseMliResolverProvider.overrideWith(
              (ref) async => ExerciseMliResolver(catalog: catalog),
            ),
          ],
          child: const MaterialApp(home: StatsScreen(showBottomNav: false)),
        ),
      );
      await tester.pumpAndSettle();
      return ProviderScope.containerOf(
        tester.element(find.byType(StatsScreen)),
      );
    }

    for (final (key, env) in [
      ('routine-showcase-home', TrainingEnvironment.homeNoEquipment),
      ('routine-showcase-gym', TrainingEnvironment.gym),
    ]) {
      testWidgets('$key → ${env.name}', (tester) async {
        final container = await pumpStats(tester);
        // Profil yerelden yüklenir (açılışta geri yükleme).
        container.read(trainingProfileProvider);
        await tester.runAsync(() => Future<void>.delayed(Duration.zero));
        await tester.pumpAndSettle();
        expect(container.read(trainingProfileProvider)?.environment,
            TrainingEnvironment.homeBasic);
        await _tap(tester, find.byKey(ValueKey(key)));
        expect(find.byType(LevelTestSheet), findsOneWidget);
        await _tap(tester, find.byKey(const ValueKey('level-calculate')));
        await _tap(tester, find.byKey(const ValueKey('level-save-program')));
        expect(container.read(trainingProfileProvider)!.environment, env);
      });
    }

    testWidgets('Spor Salonu açıklaması kısa metinle gösterilir', (tester) async {
      await pumpStats(tester);
      expect(
        find.text('Barfiks, paralel bar ve serbest ağırlık planı.'),
        findsOneWidget,
      );
      expect(find.textContaining('birleşimi'), findsNothing);
    });
  });
}
