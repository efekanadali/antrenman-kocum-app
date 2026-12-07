// test/widgets/workout_library_filter_test.dart
//
// Hareketler ekranı: "Karın" bölge filtresi düşük core stabilizasyonlu göğüs
// hareketlerini eler ve sonucu karın aktivasyon payına göre sıralar.

import 'package:calisthenics_app/data/repositories/fake_exercise_repository.dart';
import 'package:calisthenics_app/domain/models/exercise.dart';
import 'package:calisthenics_app/presentation/providers/exercise_list_provider.dart';
import 'package:calisthenics_app/presentation/screens/workout_library_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

final List<Exercise> _catalog = FakeExerciseRepository.catalogExercises;

Future<void> _pump(WidgetTester tester) async {
  tester.view.physicalSize = const Size(1000, 9000);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  SharedPreferences.setMockInitialValues({});
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        exerciseListProvider.overrideWith((ref) async => _catalog),
      ],
      child: const MaterialApp(
        home: WorkoutLibraryScreen(showBottomNav: false),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('Karın filtresi Incline Push-up\'ı eler, karın hareketlerini '
      'aktivasyon payına göre sıralar', (tester) async {
    await _pump(tester);

    // Tümü: varsayılan sıra, Incline Push-up görünür.
    expect(find.text('Incline Push-up'), findsOneWidget);

    await tester.tap(find.text('Karın').first);
    await tester.pumpAndSettle();

    expect(find.text('Incline Push-up'), findsNothing);
    expect(find.text('Standard Push-up'), findsNothing);
    expect(find.text('Cable Crunch'), findsOneWidget);
    expect(find.text('Plank'), findsOneWidget);
    expect(find.text('Hollow Body Hold'), findsOneWidget);

    // Cable Crunch (karın payı 1.00) Plank'tan (0.78) önce gelir.
    final crunchY = tester.getTopLeft(find.text('Cable Crunch')).dy;
    final plankY = tester.getTopLeft(find.text('Plank')).dy;
    expect(crunchY < plankY, isTrue);
  });
}
