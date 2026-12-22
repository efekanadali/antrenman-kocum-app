// test/widgets/rank_identity_test.dart
//
// Rütbe tek kaynaktan (seviye testi) gelir: Ana Sayfa, Profil, Sporcu Profili
// ve Seviye Testi kartı aynı rütbeyi gösterir; antrenman sayısı rütbe üretmez.

import 'dart:convert';
import 'dart:io';

import 'package:calisthenics_app/domain/models/custom_program.dart';
import 'package:calisthenics_app/domain/models/muscle_recovery_state.dart';
import 'package:calisthenics_app/domain/models/user_training_profile.dart';
import 'package:calisthenics_app/domain/models/workout_session_summary.dart';
import 'package:calisthenics_app/presentation/providers/custom_program_provider.dart';
import 'package:calisthenics_app/presentation/providers/muscle_recovery_provider.dart';
import 'package:calisthenics_app/presentation/providers/training_profile_provider.dart';
import 'package:calisthenics_app/presentation/providers/workout_history_provider.dart';
import 'package:calisthenics_app/presentation/routes/app_routes.dart';
import 'package:calisthenics_app/presentation/screens/athlete_profile_screen.dart';
import 'package:calisthenics_app/presentation/screens/home_screen.dart';
import 'package:calisthenics_app/presentation/screens/user_profile_screen.dart';
import 'package:calisthenics_app/presentation/widgets/level_test_sheet.dart';
import 'package:calisthenics_app/presentation/widgets/ui/ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _NoPrograms extends CustomProgramNotifier {
  @override
  Future<List<CustomProgram>> build() async => const [];
}

UserTrainingProfile _profile(AthleteRank rank) => UserTrainingProfile(
  environment: TrainingEnvironment.homeBasic,
  daysPerWeek: 3,
  goal: TrainingGoal.generalFitness,
  pushLevel: rank,
  pullLevel: rank,
  coreLegsLevel: rank,
  overallRank: rank,
);

/// Eski etikette "İleri Seviye" üreten antrenman sayısı.
final _manySessions = [
  for (var i = 0; i < 70; i++)
    WorkoutSessionSummary(
      id: '$i',
      completedAt: DateTime(2026, 1, 1).add(Duration(days: i)),
      durationSeconds: 600,
      exercisesDone: const ['x'],
      totalMliWorkload: 100,
    ),
];

Future<List<String?>> _pump(
  WidgetTester tester,
  Widget screen, {
  AthleteRank? rank,
  Size size = const Size(1000, 4000),
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  SharedPreferences.setMockInitialValues({
    if (rank != null)
      kTrainingProfileStorageKey: jsonEncode(_profile(rank).toJson()),
  });
  final pushed = <String?>[];
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        customProgramProvider.overrideWith(_NoPrograms.new),
        workoutHistoryProvider.overrideWith(
          (ref) => Stream.value(_manySessions),
        ),
        muscleRecoveryProvider.overrideWith(
          (ref) => Stream.value(const MuscleRecoveryState()),
        ),
      ],
      child: MaterialApp(
        home: screen,
        onGenerateRoute: (settings) {
          pushed.add(settings.name);
          return MaterialPageRoute(
            settings: settings,
            builder: (_) => const Scaffold(body: Text('açılan ekran')),
          );
        },
      ),
    ),
  );
  await tester.runAsync(() => Future<void>.delayed(Duration.zero));
  await tester.pumpAndSettle();
  return pushed;
}

void _expectChip(WidgetTester tester, String key, AthleteRank rank) {
  final chip = find.byKey(ValueKey(key));
  expect(chip, findsOneWidget);
  expect(
    tester
        .widget<RankBadge>(
          find.descendant(of: chip, matching: find.byType(RankBadge)),
        )
        .rank,
    rank,
  );
  expect(
    find.descendant(of: chip, matching: find.text(rank.label)),
    findsOneWidget,
  );
}

void _expectNoLegacyLevel() {
  for (final old in ['Başlangıç Seviyesi', 'Orta Seviye', 'İleri Seviye']) {
    expect(find.textContaining(old), findsNothing, reason: old);
  }
}

/// Varsayılan test fontu kare harfler çizer; genişlik denetimi uygulamanın
/// gerçek fontlarıyla yapılır.
Future<void> _loadAppFonts() async {
  for (final family in ['PlusJakartaSans', 'BarlowCondensed']) {
    final loader = FontLoader(family);
    for (final file in Directory('assets/fonts').listSync().whereType<File>()) {
      if (file.uri.pathSegments.last.startsWith('$family-')) {
        loader.addFont(
          Future.value(ByteData.sublistView(file.readAsBytesSync())),
        );
      }
    }
    await loader.load();
  }
}

const _home = HomeTodayScreen(showBottomNav: false);
const _userProfile = UserProfileScreen(showBottomNav: false);
final _homeRank = find.byKey(const ValueKey('home-rank'));

void main() {
  for (final rank in AthleteRank.values) {
    testWidgets('${rank.label}: tüm ekranlar aynı rütbeyi gösterir', (
      tester,
    ) async {
      await _pump(tester, _home, rank: rank);
      _expectChip(tester, 'home-rank', rank);
      _expectNoLegacyLevel();

      await _pump(tester, _userProfile, rank: rank);
      _expectChip(tester, 'profile-rank', rank);
      expect(
        tester
            .widget<Text>(find.byKey(const ValueKey('training-rank-label')))
            .data,
        rank.label,
      );
      _expectNoLegacyLevel();

      await _pump(tester, const AthleteProfileScreen(), rank: rank);
      _expectChip(tester, 'athlete-rank', rank);
      _expectNoLegacyLevel();
    });
  }

  testWidgets('Ana Sayfa rozeti Profil\'i açar', (tester) async {
    final pushed = await _pump(tester, _home, rank: AthleteRank.rising);
    await tester.tap(_homeRank);
    await tester.pumpAndSettle();
    expect(pushed, [AppRoutes.userProfile]);
  });

  testWidgets('test yapılmadıysa rütbe uydurmaz, seviye testini açar', (
    tester,
  ) async {
    await _pump(tester, _userProfile);
    expect(find.byType(RankBadge), findsNothing);
    _expectNoLegacyLevel();

    await _pump(tester, _home);
    expect(find.byType(RankBadge), findsNothing);
    expect(find.text('Rütbeni Öğren'), findsOneWidget);
    await tester.tap(_homeRank);
    await tester.pumpAndSettle();
    expect(find.byType(LevelTestSheet), findsOneWidget);
  });

  testWidgets('dar telefonda üst bölüm taşmaz', (tester) async {
    await tester.runAsync(_loadAppFonts);
    await _pump(
      tester,
      _home,
      rank: AthleteRank.rising,
      size: const Size(360, 740),
    );
    expect(tester.takeException(), isNull);
    expect(_homeRank.hitTestable(), findsOneWidget);
  });
}
