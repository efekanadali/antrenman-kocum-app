// test/widgets/profile_consistency_test.dart
//
// Girilmemiş ölçüler "Girilmedi" görünür ve hiçbir yerde uydurulmaz; Ana
// Sayfa, Profil ve Seri ekranı aynı seriyi gösterir.

import 'dart:async';

import 'package:calisthenics_app/core/local_storage/workout_history_storage.dart';
import 'package:calisthenics_app/core/local_storage/workout_summary_storage.dart';
import 'package:calisthenics_app/data/services/firestore_service.dart';
import 'package:calisthenics_app/domain/models/coach_user_context.dart';
import 'package:calisthenics_app/domain/models/custom_program.dart';
import 'package:calisthenics_app/domain/models/muscle_recovery_state.dart';
import 'package:calisthenics_app/domain/models/workout_session_summary.dart';
import 'package:calisthenics_app/presentation/providers/coach_assistant_provider.dart';
import 'package:calisthenics_app/presentation/providers/custom_program_provider.dart';
import 'package:calisthenics_app/presentation/providers/muscle_recovery_provider.dart';
import 'package:calisthenics_app/presentation/providers/workout_history_provider.dart';
import 'package:calisthenics_app/presentation/screens/athlete_profile_screen.dart';
import 'package:calisthenics_app/presentation/screens/home_screen.dart';
import 'package:calisthenics_app/presentation/screens/streak_details_screen.dart';
import 'package:calisthenics_app/presentation/screens/user_profile_screen.dart';
import 'package:calisthenics_app/presentation/widgets/set_effort_sheet.dart';
import 'package:calisthenics_app/presentation/widgets/ui/ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _NoPrograms extends CustomProgramNotifier {
  @override
  Future<List<CustomProgram>> build() async => const [];
}

class _History extends WorkoutHistoryStorage {
  _History(this.dates);
  final List<DateTime> dates;
  @override
  Future<List<WorkoutSessionEntry>> loadSessions() async => [
    for (final d in dates)
      WorkoutSessionEntry(
        exerciseName: 'Plank',
        totalTimeSeconds: 60,
        setsCompleted: 1,
        totalSets: 1,
        completedAt: d,
      ),
  ];
}

class _Summaries extends WorkoutSummaryStorage {
  @override
  Future<List<WorkoutSummaryEntry>> loadSummaries() async => const [];
}

/// Profil yazımlarını kaydeder; diğer çağrılar yanıtsız kalır (çevrimdışı).
class _Firestore implements FirestoreService {
  final List<Map<String, dynamic>> profileWrites = [];

  @override
  Future<void> syncUserProfile(Map<String, dynamic> profileData) async =>
      profileWrites.add(profileData);

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      invocation.memberName == #syncUserStreakAndWorkouts
      ? Completer<Map<String, int>>().future
      : Completer<void>().future;
}

DateTime _ago(int days) {
  final n = DateTime.now();
  return DateTime(n.year, n.month, n.day - days);
}

Future<_Firestore> _pump(
  WidgetTester tester,
  Widget screen, {
  Map<String, Object> prefs = const {},
  List<DateTime> cloud = const [],
  List<DateTime> local = const [],
}) async {
  tester.view.physicalSize = const Size(1000, 4000);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  SharedPreferences.setMockInitialValues(prefs);
  final firestore = _Firestore();
  await tester.pumpWidget(
    ProviderScope(
      key: UniqueKey(),
      overrides: [
        firestoreServiceProvider.overrideWithValue(firestore),
        customProgramProvider.overrideWith(_NoPrograms.new),
        muscleRecoveryProvider.overrideWith(
          (ref) => Stream.value(const MuscleRecoveryState()),
        ),
        workoutHistoryProvider.overrideWith(
          (ref) => Stream.value([
            for (final d in cloud)
              WorkoutSessionSummary(
                id: '$d',
                completedAt: d,
                durationSeconds: 600,
                exercisesDone: const ['x'],
                totalMliWorkload: 10,
              ),
          ]),
        ),
        workoutHistoryStorageProvider.overrideWithValue(_History(local)),
        workoutSummaryStorageProvider.overrideWithValue(_Summaries()),
      ],
      child: MaterialApp(home: screen),
    ),
  );
  await tester.pumpAndSettle();
  return firestore;
}

Finder _inRow(String key, String text) =>
    find.descendant(of: find.byKey(ValueKey(key)), matching: find.text(text));

void main() {
  const athlete = AthleteProfileScreen();

  group('Sporcu Profili ölçüleri', () {
    testWidgets('girilmemişse "Girilmedi", türetilen değerler "—"', (
      tester,
    ) async {
      await _pump(tester, athlete);

      for (final key in ['height', 'weight', 'goal-weight']) {
        expect(_inRow('athlete-edit-$key', 'Girilmedi'), findsOneWidget);
      }
      expect(find.text('Kilo: Girilmedi'), findsOneWidget);
      expect(find.text('Boy: Girilmedi'), findsOneWidget);
      for (final fake in ['175', '70.0', '68.0', '22.9']) {
        expect(find.textContaining(fake), findsNothing, reason: fake);
      }
    });

    testWidgets('kayıtlı ölçüler ve türetilen değerler gösterilir', (
      tester,
    ) async {
      await _pump(
        tester,
        athlete,
        prefs: {
          'profile_height_cm': 180.0,
          'profile_weight_kg': 81.0,
          'profile_goal_weight_kg': 78.0,
        },
      );
      expect(_inRow('athlete-edit-height', '180 cm'), findsOneWidget);
      expect(_inRow('athlete-edit-weight', '81.0 kg'), findsOneWidget);
      expect(find.text('25.0'), findsOneWidget);
      expect(find.text('−3.0 kg'), findsOneWidget);
      expect(find.textContaining('Girilmedi'), findsNothing);
    });

    testWidgets('kilo girilir, silinince yeniden "Girilmedi" olur', (
      tester,
    ) async {
      final firestore = await _pump(tester, athlete);
      final row = find.byKey(const ValueKey('athlete-edit-weight'));

      await tester.tap(row);
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), '82');
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('body-measurement-save')));
      await tester.pumpAndSettle();
      expect(_inRow('athlete-edit-weight', '82.0 kg'), findsOneWidget);
      expect(await loadProfileBodyWeightKg(), 82);

      await tester.tap(row);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Ölçüyü sil'));
      await tester.pumpAndSettle();
      expect(_inRow('athlete-edit-weight', 'Girilmedi'), findsOneWidget);
      // Setler yine kendi referans kilosuna düşer.
      expect(await loadProfileBodyWeightKg(), isNull);
      expect(firestore.profileWrites, [
        {'weightKg': 82.0},
        {'weightKg': null},
      ]);
    });
  });

  testWidgets('haftalık hedefi kaydetmek sahte ölçü yazmaz', (tester) async {
    final firestore = await _pump(
      tester,
      const UserProfileScreen(showBottomNav: false),
    );
    await tester.tap(find.byKey(const ValueKey('profile-weekly-target')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '5');
    await tester.tap(find.text('Kaydet'));
    await tester.pumpAndSettle();

    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getInt('profile_target_workouts_weekly'), 5);
    expect(prefs.getDouble('profile_height_cm'), isNull);
    expect(prefs.getDouble('profile_weight_kg'), isNull);
    expect(prefs.getDouble('profile_goal_weight_kg'), isNull);
    expect(firestore.profileWrites, [
      {'targetWorkoutsPerWeek': 5},
    ]);
  });

  testWidgets('seri rozeti ve Koç cihazdaki antrenmanları da sayar', (
    tester,
  ) async {
    double opacityOf(String badge) => tester
        .widget<Opacity>(
          find
              .ancestor(of: find.text(badge), matching: find.byType(Opacity))
              .first,
        )
        .opacity;
    CoachUserContext coach() => ProviderScope.containerOf(
      tester.element(find.byType(AthleteProfileScreen)),
    ).read(coachUserContextProvider);

    // Bulutta 6 gün: rozet kazanılmamış.
    final cloud = [for (var d = 1; d <= 6; d++) _ago(d)];
    await _pump(tester, athlete, cloud: cloud);
    expect(opacityOf('7 gün seri'), lessThan(1));
    expect(coach().streakDays, 6);

    // Bugünkü antrenman yalnızca cihazda: seri 7.
    await _pump(tester, athlete, cloud: cloud, local: [_ago(0)]);
    expect(opacityOf('7 gün seri'), 1);
    expect(opacityOf('30 gün seri'), lessThan(1));
    expect(coach().streakDays, 7);
    expect(coach().toSystemPrompt(DateTime.now()), contains('7 günlük seri'));
  });

  testWidgets('yalnız cihazdaki antrenman üç ekranda aynı seriyi verir', (
    tester,
  ) async {
    // Bulutta dün ve önceki gün; bugünkü antrenman henüz buluta ulaşmadı.
    final cloud = [_ago(1), _ago(2)];
    final local = [_ago(0), _ago(1)];

    await _pump(
      tester,
      const HomeTodayScreen(showBottomNav: false),
      cloud: cloud,
      local: local,
    );
    expect(find.text('3 gün seri'), findsOneWidget);

    await _pump(
      tester,
      const UserProfileScreen(showBottomNav: false),
      cloud: cloud,
      local: local,
    );
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('profile-metric-streak')),
        matching: find.textContaining('3', findRichText: true),
      ),
      findsWidgets,
    );

    await _pump(
      tester,
      const StreakDetailsScreen(),
      cloud: cloud,
      local: local,
    );
    expect(
      tester
          .widget<MetricValue>(find.byKey(const ValueKey('streak-current')))
          .value,
      '3',
    );
  });
}
