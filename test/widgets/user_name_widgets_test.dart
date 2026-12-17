// test/widgets/user_name_widgets_test.dart
//
// Kayıtlı ad Ana Sayfa, Profil ve Koç Asistanı'nda hitap olarak kullanılır;
// ad yoksa güvenli "Sporcu" varsayılanına düşülür.

import 'dart:convert';

import 'package:calisthenics_app/data/repositories/fake_exercise_repository.dart';
import 'package:calisthenics_app/domain/models/custom_program.dart';
import 'package:calisthenics_app/domain/models/muscle_recovery_state.dart';
import 'package:calisthenics_app/domain/models/user_training_profile.dart';
import 'package:calisthenics_app/domain/models/workout_session_summary.dart';
import 'package:calisthenics_app/domain/services/exercise_mli_resolver.dart';
import 'package:calisthenics_app/presentation/providers/coach_assistant_provider.dart';
import 'package:calisthenics_app/presentation/providers/custom_program_provider.dart';
import 'package:calisthenics_app/presentation/providers/exercise_list_provider.dart';
import 'package:calisthenics_app/presentation/providers/muscle_recovery_provider.dart';
import 'package:calisthenics_app/presentation/providers/training_profile_provider.dart';
import 'package:calisthenics_app/presentation/providers/user_name_provider.dart';
import 'package:calisthenics_app/presentation/providers/workout_history_provider.dart';
import 'package:calisthenics_app/presentation/screens/coach_chat_screen.dart';
import 'package:calisthenics_app/presentation/screens/home_screen.dart';
import 'package:calisthenics_app/presentation/screens/user_profile_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _LocalPrograms extends CustomProgramNotifier {
  _LocalPrograms(this.programs);

  final List<CustomProgram> programs;

  @override
  Future<List<CustomProgram>> build() async => programs;
}

final _program = CustomProgram(
  id: 'generated_1',
  name: 'Bana Özel · Üst / Alt',
  daysCount: 2,
  createdAt: DateTime(2026, 12, 10),
  days: const [
    CustomProgramDay(
      dayIndex: 1,
      name: 'Üst Vücut',
      exercises: [
        CustomProgramExercise(
          exerciseId: 'push_up',
          exerciseName: 'Push-up',
          sets: 3,
          value: 12,
          isTimed: false,
        ),
        CustomProgramExercise(
          exerciseId: 'pull_up',
          exerciseName: 'Pull-up',
          sets: 3,
          value: 6,
          isTimed: false,
        ),
      ],
    ),
    CustomProgramDay(dayIndex: 2, name: 'Alt Vücut', exercises: []),
  ],
);

const _profile = UserTrainingProfile(
  environment: TrainingEnvironment.homeBasic,
  daysPerWeek: 2,
  goal: TrainingGoal.strengthSkill,
  pushLevel: AthleteRank.intermediate,
  pullLevel: AthleteRank.rising,
  coreLegsLevel: AthleteRank.intermediate,
  overallRank: AthleteRank.intermediate,
  pushUpReps: 22,
  pullUpReps: 4,
  plankSeconds: 70,
);

Future<ProviderContainer> _pump(
  WidgetTester tester,
  Widget screen, {
  String? storedName,
  bool withContext = false,
}) async {
  tester.view.physicalSize = const Size(1000, 3000);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  SharedPreferences.setMockInitialValues({
    kUserDisplayNameKey: ?storedName,
    if (withContext)
      kTrainingProfileStorageKey: jsonEncode(_profile.toJson()),
  });
  final catalog = FakeExerciseRepository.catalogExercises;
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        customProgramProvider.overrideWith(
          () => _LocalPrograms(withContext ? [_program] : const []),
        ),
        workoutHistoryProvider.overrideWith(
          (ref) => Stream.value(const <WorkoutSessionSummary>[]),
        ),
        muscleRecoveryProvider.overrideWith(
          (ref) => Stream.value(const MuscleRecoveryState()),
        ),
        exerciseListProvider.overrideWith((ref) async => catalog),
        exerciseMliResolverProvider.overrideWith(
          (ref) async => ExerciseMliResolver(catalog: catalog),
        ),
      ],
      child: MaterialApp(home: screen),
    ),
  );
  final container = ProviderScope.containerOf(
    tester.element(find.byWidget(screen)),
  );
  // Ad ve profil `SharedPreferences`'tan mikro görevde yüklenir.
  container.read(userNameProvider);
  container.read(trainingProfileProvider);
  await tester.runAsync(() => Future<void>.delayed(Duration.zero));
  await tester.pumpAndSettle();
  return container;
}

String _text(WidgetTester tester, String key) =>
    tester.widget<Text>(find.byKey(ValueKey(key))).data!;

void main() {
  group('Ana Sayfa', () {
    testWidgets('kayıtlı adla selamlar, "Sporcu" görünmez', (tester) async {
      await _pump(
        tester,
        const HomeTodayScreen(showBottomNav: false),
        storedName: 'Efekan Adalı',
      );
      expect(_text(tester, 'home-greeting'), 'Merhaba Efekan');
      expect(find.textContaining('Sporcu'), findsNothing);
    });

    testWidgets('ad yoksa "Sporcu" varsayılanına düşer', (tester) async {
      await _pump(tester, const HomeTodayScreen(showBottomNav: false));
      expect(_text(tester, 'home-greeting'), 'Merhaba Sporcu');
    });

    testWidgets('yalnızca boşluktan oluşan ad da "Sporcu" olur',
        (tester) async {
      await _pump(
        tester,
        const HomeTodayScreen(showBottomNav: false),
        storedName: '   ',
      );
      expect(_text(tester, 'home-greeting'), 'Merhaba Sporcu');
    });
  });

  group('Profil', () {
    testWidgets('kayıtlı adı gösterir, sabit "Sporcu" hitabı yok',
        (tester) async {
      await _pump(tester, const UserProfileScreen(), storedName: 'Efekan');
      expect(_text(tester, 'profile-name'), 'Efekan');
      expect(find.text('Sporcu'), findsNothing);
    });

    testWidgets('ad düzenlenir, kalıcı saklanır ve temizlenince "Sporcu"',
        (tester) async {
      final container = await _pump(tester, const UserProfileScreen());
      expect(_text(tester, 'profile-name'), 'Sporcu');

      await tester.tap(find.byKey(const ValueKey('profile-name-edit')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('profile-name-field')),
        '  Efekan   Adalı ',
      );
      await tester.tap(find.byKey(const ValueKey('profile-name-save')));
      await tester.runAsync(() => Future<void>.delayed(Duration.zero));
      await tester.pumpAndSettle();

      expect(_text(tester, 'profile-name'), 'Efekan Adalı');
      expect(container.read(currentUserFirstNameProvider), 'Efekan');
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString(kUserDisplayNameKey), 'Efekan Adalı');

      await tester.tap(find.byKey(const ValueKey('profile-name-edit')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('profile-name-clear')));
      await tester.runAsync(() => Future<void>.delayed(Duration.zero));
      await tester.pumpAndSettle();

      expect(_text(tester, 'profile-name'), 'Sporcu');
      expect(prefs.getString(kUserDisplayNameKey), isNull);
    });
  });

  group('Koç Asistanı', () {
    testWidgets('açılış mesajı adla hitap eder', (tester) async {
      await _pump(tester, const CoachChatScreen(), storedName: 'Efekan');
      expect(
        find.textContaining('Merhaba Efekan, ben koç asistanın.'),
        findsOneWidget,
      );
      expect(find.textContaining('Sporcu'), findsNothing);
    });

    testWidgets('ad yoksa "Sporcu" diye karşılar', (tester) async {
      await _pump(tester, const CoachChatScreen());
      expect(
        find.textContaining('Merhaba Sporcu, ben koç asistanın.'),
        findsOneWidget,
      );
    });

    testWidgets('bağlam rütbe, ortam, hedef ve programı içerir',
        (tester) async {
      final container = await _pump(
        tester,
        const CoachChatScreen(),
        storedName: 'Efekan',
        withContext: true,
      );
      // Program listesi asenkron yüklenir.
      await tester.runAsync(() => Future<void>.delayed(Duration.zero));
      await tester.pumpAndSettle();

      final ctx = container.read(coachUserContextProvider);
      expect(ctx.displayName, 'Efekan');
      expect(ctx.rank, AthleteRank.intermediate);
      expect(ctx.environment, TrainingEnvironment.homeBasic);
      expect(ctx.goal, TrainingGoal.strengthSkill);
      expect(ctx.activeProgram?.name, _program.name);

      final prompt = container.read(coachSystemPromptProvider);
      for (final part in [
        'Ad: Efekan',
        'Sporcu rütbesi: Orta',
        'İtiş Orta, 22 şınav',
        'Çekiş Gelişen, 4 barfiks',
        'Plank Orta, 70 sn',
        'Antrenman ortamı: Ev - Temel Ekipman',
        'Haftalık gün: 2',
        'Ana hedef: Güç & Beceri',
        'Üst Vücut (2 hareket), Alt Vücut (0 hareket)',
      ]) {
        expect(prompt, contains(part), reason: part);
      }

      // Karşılama bağlamı anar; profil sorusu özeti gösterir.
      expect(find.textContaining('Orta rütbesindesin'), findsOneWidget);
      container.read(coachChatProvider.notifier).send('Profilim');
      await tester.pumpAndSettle();
      expect(
        find.textContaining('Efekan, senin hakkında bildiklerim'),
        findsOneWidget,
      );
      expect(find.textContaining('Ana hedef: Güç & Beceri'), findsOneWidget);
    });
  });
}
