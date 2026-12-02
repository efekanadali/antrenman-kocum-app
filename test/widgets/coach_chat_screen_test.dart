// test/widgets/coach_chat_screen_test.dart

import 'package:calisthenics_app/domain/enums/muscle_compartment.dart';
import 'package:calisthenics_app/domain/models/exercise.dart';
import 'package:calisthenics_app/domain/models/muscle_recovery_state.dart';
import 'package:calisthenics_app/domain/services/coach_assistant_service.dart';
import 'package:calisthenics_app/domain/services/recovery_calculator.dart';
import 'package:calisthenics_app/presentation/providers/muscle_recovery_provider.dart';
import 'package:calisthenics_app/presentation/routes/app_routes.dart';
import 'package:calisthenics_app/presentation/screens/coach_chat_screen.dart';
import 'package:calisthenics_app/presentation/widgets/scientific_model_sheet.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

Future<List<RouteSettings>> _pump(
  WidgetTester tester, {
  MuscleRecoveryState state = const MuscleRecoveryState(),
}) async {
  tester.view.physicalSize = const Size(1000, 3000);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  final pushed = <RouteSettings>[];
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        muscleRecoveryProvider.overrideWith((ref) => Stream.value(state)),
      ],
      child: MaterialApp(
        home: const CoachChatScreen(),
        onGenerateRoute: (settings) {
          pushed.add(settings);
          return MaterialPageRoute(
            settings: settings,
            builder: (_) => const Scaffold(body: Text('pushed')),
          );
        },
      ),
    ),
  );
  await tester.pump();
  return pushed;
}

/// Üstteki yatay kaydırılabilir çip satırındaki soruya dokunur.
Future<void> _tapChip(WidgetTester tester, String label) async {
  final chip = find.descendant(
    of: find.byKey(const ValueKey('coach-quick-questions')),
    matching: find.text(label),
  );
  await tester.ensureVisible(chip);
  await tester.pumpAndSettle();
  await tester.tap(chip);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('shows intro and the 5 quick question chips', (tester) async {
    await _pump(tester);
    expect(find.text('Koç Asistanı'), findsOneWidget);
    expect(find.textContaining('ben koç asistanın'), findsOneWidget);
    for (final q in kCoachQuickQuestions) {
      expect(find.text(q), findsWidgets, reason: q);
    }
  });

  testWidgets('shows physiological reference note under the header',
      (tester) async {
    await _pump(tester);
    expect(find.byKey(const ValueKey('coach-reference-note')), findsOneWidget);
    expect(find.text(kCoachReferenceNote), findsOneWidget);
  });

  testWidgets('chip sends the question and shows RIR/MLI answer',
      (tester) async {
    await _pump(tester);
    await _tapChip(tester, 'RIR ve MLI nedir?');
    expect(find.textContaining('RIR (Reps in Reserve'), findsOneWidget);
    expect(find.textContaining('MLI (Kas Yük İndeksi)'), findsOneWidget);
  });

  testWidgets('beginner chip shows program with apply action', (tester) async {
    await _pump(tester);
    await _tapChip(tester, 'Hiç bilgim yok, nasıl başlamalıyım?');
    expect(find.text('Bu Başlangıç Programını Uygula'), findsOneWidget);
    expect(find.text('Incline Push-up'), findsOneWidget);
    expect(find.text('Plank'), findsOneWidget);
  });

  testWidgets('live recovery: tired chest is shown as recovering',
      (tester) async {
    final now = DateTime.now();
    final state = MuscleRecoveryState(compartments: {
      for (final c in MuscleRegion.chest.compartments)
        c: CompartmentRecoveryRecord(
          compartment: c,
          lastTrainedAt: now.subtract(const Duration(hours: 1)),
          recoveryHours: 48,
          averageRir: 2,
          load: 120,
        ),
    });
    await _pump(tester, state: state);
    await _tapChip(tester, 'Bugün hangi bölgeyi çalışmalıyım?');
    expect(find.text('CANLI TOPARLANMA'), findsOneWidget);
    expect(find.textContaining('Hâlâ toparlanan: Göğüs'), findsOneWidget);
    expect(find.text('%100'), findsNWidgets(5));
  });

  testWidgets('typed region question opens exercise form preview',
      (tester) async {
    final pushed = await _pump(tester);
    await tester.enterText(find.byKey(const ValueKey('coach-input')), 'göğüs');
    await tester.tap(find.byKey(const ValueKey('coach-send')));
    await tester.pumpAndSettle();

    final row = find.byKey(const ValueKey('coach-exercise-incline_push_up'));
    expect(row, findsOneWidget);
    await tester.tap(row);
    await tester.pumpAndSettle();

    expect(pushed.last.name, AppRoutes.detail);
    final args = pushed.last.arguments;
    expect(args, isA<Exercise>());
    expect(args is Exercise ? args.id : null, 'incline_push_up');
  });

  testWidgets('unknown question falls back with suggestions', (tester) async {
    await _pump(tester);
    await tester.enterText(
      find.byKey(const ValueKey('coach-input')),
      'hava nasıl olacak',
    );
    await tester.tap(find.byKey(const ValueKey('coach-send')));
    await tester.pumpAndSettle();
    expect(find.textContaining('Bunu tam anlayamadım'), findsOneWidget);
    // Üstteki çipler + yanıtın altındaki öneri çipleri.
    expect(find.text('RIR ve MLI nedir?'), findsNWidgets(2));
  });
}
