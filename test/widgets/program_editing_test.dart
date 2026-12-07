// test/widgets/program_editing_test.dart
//
// Program ekranındaki seans kartı aksiyonları, gün düzenleme ekranı ve
// "Program detayı" yönetim görünümü.

import 'package:calisthenics_app/data/repositories/fake_exercise_repository.dart';
import 'package:calisthenics_app/domain/models/custom_program.dart';
import 'package:calisthenics_app/domain/models/exercise.dart';
import 'package:calisthenics_app/domain/models/workout_session_summary.dart';
import 'package:calisthenics_app/domain/services/exercise_mli_resolver.dart';
import 'package:calisthenics_app/presentation/providers/custom_program_provider.dart';
import 'package:calisthenics_app/presentation/providers/exercise_list_provider.dart';
import 'package:calisthenics_app/presentation/providers/muscle_recovery_provider.dart';
import 'package:calisthenics_app/presentation/providers/workout_history_provider.dart';
import 'package:calisthenics_app/presentation/routes/app_routes.dart';
import 'package:calisthenics_app/presentation/screens/program_day_editor_screen.dart';
import 'package:calisthenics_app/presentation/screens/program_manage_screen.dart';
import 'package:calisthenics_app/presentation/screens/stats_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Bulut senkronizasyonu olmadan sabit programla başlayan notifier.
class _SeededNotifier extends CustomProgramNotifier {
  _SeededNotifier(this.seed);

  final List<CustomProgram> seed;

  @override
  Future<List<CustomProgram>> build() async => seed;
}

final List<Exercise> _catalog = FakeExerciseRepository.catalogExercises;

CustomProgramExercise _item(Exercise e) => CustomProgramExercise(
  exerciseId: e.id,
  exerciseName: e.name,
  sets: 3,
  value: 10,
  isTimed: false,
);

CustomProgram _program({int days = 3}) => CustomProgram(
  id: 'p1',
  name: 'Test Planı',
  daysCount: days,
  createdAt: DateTime(2026, 1, 1),
  days: [
    for (var d = 1; d <= days; d++)
      CustomProgramDay(
        dayIndex: d,
        name: 'Gün $d',
        exercises: [_item(_catalog[d * 2]), _item(_catalog[d * 2 + 1])],
      ),
  ],
);

/// Açılan rota adları (antrenman seansı ekranı stub'lanır).
final List<String?> _pushed = [];

Route<dynamic> _routes(RouteSettings settings) {
  _pushed.add(settings.name);
  if (settings.name == AppRoutes.customProgramDaySession) {
    return MaterialPageRoute(
      settings: settings,
      builder: (_) => const Scaffold(body: Text('session')),
    );
  }
  return AppRoutes.generateRoute(settings);
}

Future<void> _pump(WidgetTester tester, {int days = 3}) async {
  _pushed.clear();
  tester.view.physicalSize = const Size(1000, 3000);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  SharedPreferences.setMockInitialValues({});
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        customProgramProvider.overrideWith(
          () => _SeededNotifier([_program(days: days)]),
        ),
        workoutHistoryProvider.overrideWith(
          (ref) => Stream.value(const <WorkoutSessionSummary>[]),
        ),
        exerciseListProvider.overrideWith((ref) async => _catalog),
        exerciseMliResolverProvider.overrideWith(
          (ref) async => ExerciseMliResolver(catalog: _catalog),
        ),
      ],
      child: const MaterialApp(
        home: StatsScreen(showBottomNav: false),
        onGenerateRoute: _routes,
      ),
    ),
  );
  await tester.pumpAndSettle();
}

CustomProgram _current(WidgetTester tester) {
  final container = ProviderScope.containerOf(
    tester.element(find.byType(StatsScreen, skipOffstage: false)),
  );
  return container.read(customProgramProvider).value!.single;
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('seans kartı menüsünden gün silinir (onaylı)', (tester) async {
    await _pump(tester);
    expect(find.byKey(const ValueKey('session-card-3')), findsOneWidget);

    await _tap(tester, find.byKey(const ValueKey('session-menu-2')));
    expect(find.text('Hareketleri Düzenle'), findsOneWidget);
    await _tap(tester, find.text('Bu Günü Sil'));

    // Vazgeçilirse silinmez.
    await _tap(tester, find.text('Vazgeç'));
    expect(_current(tester).days.length, 3);

    await _tap(tester, find.byKey(const ValueKey('session-menu-2')));
    await _tap(tester, find.text('Bu Günü Sil'));
    await _tap(tester, find.byKey(const ValueKey('confirm-delete-day')));

    final program = _current(tester);
    expect(program.days.length, 2);
    expect(program.daysCount, 2);
    expect(program.days.map((d) => d.name), ['Gün 1', 'Gün 2']);
    expect(find.byKey(const ValueKey('session-card-3')), findsNothing);
  });

  testWidgets('son antrenman günü silinemez', (tester) async {
    await _pump(tester, days: 1);
    await _tap(tester, find.byKey(const ValueKey('session-menu-1')));
    await _tap(tester, find.text('Bu Günü Sil'));
    expect(find.byKey(const ValueKey('confirm-delete-day')), findsNothing);
    expect(
      find.text('Programda en az 1 antrenman günü kalmalı.'),
      findsOneWidget,
    );
    expect(_current(tester).days.length, 1);
  });

  testWidgets('"Antrenman Günü Ekle" yeni boş gün ekler', (tester) async {
    await _pump(tester);
    await _tap(tester, find.byKey(const ValueKey('program-add-day')));
    final program = _current(tester);
    expect(program.days.length, 4);
    expect(program.days.last.name, 'Gün 4');
    expect(find.byKey(const ValueKey('session-card-4')), findsOneWidget);
  });

  testWidgets('kart gövdesi gün düzenleme ekranını açar; hareket çıkarılır', (
    tester,
  ) async {
    await _pump(tester);
    await _tap(tester, find.byKey(const ValueKey('session-card-2')));
    expect(_pushed, [AppRoutes.programDayEditor]);
    expect(find.byType(ProgramDayEditorScreen), findsOneWidget);
    expect(find.text(_catalog[4].name), findsOneWidget);

    await _tap(tester, find.byKey(const ValueKey('remove-exercise-2-0')));
    final day = _current(tester).days[1];
    expect(day.exercises.map((e) => e.exerciseId), [_catalog[5].id]);
    expect(find.text(_catalog[4].name), findsNothing);
  });

  testWidgets('oynat butonu düzenleme yerine antrenmanı başlatır', (
    tester,
  ) async {
    await _pump(tester);
    await _tap(tester, find.byKey(const ValueKey('session-play-1')));
    expect(_pushed, [AppRoutes.customProgramDaySession]);
    expect(find.byType(ProgramDayEditorScreen), findsNothing);
  });

  testWidgets('katalogdan çoklu hareket seçilip güne eklenir', (tester) async {
    await _pump(tester);
    await _tap(tester, find.byKey(const ValueKey('session-card-1')));
    await _tap(tester, find.byKey(const ValueKey('day-1-add-exercise')));

    final first = _catalog[30];
    final second = _catalog.last;
    await tester.enterText(
      find.byKey(const ValueKey('exercise-picker-search')),
      first.name,
    );
    await tester.pumpAndSettle();
    await _tap(tester, find.byKey(ValueKey('picker-item-${first.id}')));

    await tester.enterText(
      find.byKey(const ValueKey('exercise-picker-search')),
      second.name,
    );
    await tester.pumpAndSettle();
    await _tap(tester, find.byKey(ValueKey('picker-item-${second.id}')));

    expect(find.text('2 Hareketi Ekle'), findsOneWidget);
    await _tap(tester, find.byKey(const ValueKey('exercise-picker-confirm')));

    final ids = _current(tester).days[0].exercises.map((e) => e.exerciseId);
    expect(ids, [_catalog[2].id, _catalog[3].id, first.id, second.id]);
  });

  testWidgets('kas grubu filtresi listeyi daraltır', (tester) async {
    await _pump(tester);
    await _tap(tester, find.byKey(const ValueKey('session-card-1')));
    await _tap(tester, find.byKey(const ValueKey('day-1-add-exercise')));
    final all = find.byWidgetPredicate(
      (w) =>
          w.key is ValueKey<String> &&
          (w.key! as ValueKey<String>).value.startsWith('picker-item-'),
      skipOffstage: false,
    );
    final before = tester.widgetList(all).length;
    await _tap(tester, find.byKey(const ValueKey('picker-region-legs')));
    final after = tester.widgetList(all).length;
    expect(after, greaterThan(0));
    expect(after, lessThanOrEqualTo(before));
  });

  testWidgets('set / tekrar düzenleme diyaloğu hedefi günceller', (
    tester,
  ) async {
    await _pump(tester);
    await _tap(tester, find.byKey(const ValueKey('session-card-1')));
    await _tap(tester, find.byKey(const ValueKey('edit-exercise-1-0')));
    final setsRow = find.byKey(const ValueKey('target-sets'));
    await _tap(
      tester,
      find.descendant(of: setsRow, matching: find.byTooltip('Artır')),
    );
    final repsRow = find.byKey(const ValueKey('target-value'));
    await _tap(
      tester,
      find.descendant(of: repsRow, matching: find.byTooltip('Azalt')),
    );
    await _tap(tester, find.byKey(const ValueKey('target-save')));
    final item = _current(tester).days[0].exercises[0];
    expect(item.sets, 4);
    expect(item.value, 9);
  });

  testWidgets('"Program detayı" yönetim ekranını açar', (tester) async {
    await _pump(tester);
    await _tap(tester, find.byKey(const ValueKey('program-detail-button')));
    expect(find.byType(ProgramManageScreen), findsOneWidget);
    expect(find.byKey(const ValueKey('manage-day-3')), findsOneWidget);

    await tester.enterText(
      find.byKey(const ValueKey('program-name-field')),
      'Yeni Ad',
    );
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    expect(_current(tester).name, 'Yeni Ad');

    await _tap(tester, find.byKey(const ValueKey('manage-delete-day-1')));
    await _tap(tester, find.byKey(const ValueKey('confirm-delete-day')));
    expect(_current(tester).days.length, 2);

    await _tap(tester, find.byKey(const ValueKey('manage-add-day')));
    expect(_current(tester).days.length, 3);
  });
}
