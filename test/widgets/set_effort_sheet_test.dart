// test/widgets/set_effort_sheet_test.dart
//
// Set tamamlandığında açılan RIR / ağırlık penceresi: hareketin
// bodyWeightRatio (α_BW) değerine göre alanlar, sıfır yük uyarısı ve canlı
// MLI önizlemesi.

import 'package:calisthenics_app/data/repositories/fake_exercise_repository.dart';
import 'package:calisthenics_app/domain/models/exercise_database.dart';
import 'package:calisthenics_app/domain/models/mli_models.dart' as mli;
import 'package:calisthenics_app/domain/services/mli_calculator.dart';
import 'package:calisthenics_app/domain/validation/physiological_limits.dart';
import 'package:calisthenics_app/presentation/screens/workout_session_screen.dart';
import 'package:calisthenics_app/presentation/theme/app_theme.dart';
import 'package:calisthenics_app/presentation/widgets/set_effort_sheet.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

SetEffortResult? _result;
bool _closed = false;

Future<void> _openSheet(
  WidgetTester tester,
  String exerciseId, {
  double profileKg = 70.0,
  double? initialLoadKg,
}) async {
  _result = null;
  _closed = false;
  tester.view.physicalSize = const Size(1000, 2400);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  final exercise = exerciseCatalog[exerciseId]!;
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: Builder(
          builder: (context) => TextButton(
            onPressed: () async {
              _result = await showSetEffortSheet(
                context: context,
                exercise: exercise,
                isTimed: false,
                targetValue: 10,
                profileBodyWeightKg: profileKg,
                initialLoadKg: initialLoadKg,
              );
              _closed = true;
            },
            child: const Text('open'),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('open'));
  await tester.pumpAndSettle();
}

String _mliText(mli.Exercise exercise, mli.WorkoutSet set) =>
    calculateSetMli(exercise: exercise, set: set).toStringAsFixed(1);

const String _externalLoadError =
    'Lütfen 0.5 – 500 kg arasında geçerli bir ağırlık girin';

bool _saveEnabled(WidgetTester tester) => tester
    .widget<ElevatedButton>(
      find.descendant(
        of: find.byKey(const ValueKey('set_effort_save')),
        matching: find.byType(ElevatedButton),
      ),
    )
    .enabled;

String _mliShown(WidgetTester tester) => tester
    .widget<Text>(find.byKey(const ValueKey('set_effort_mli_value')))
    .data!;

Color? _mliColor(WidgetTester tester) => tester
    .widget<Text>(find.byKey(const ValueKey('set_effort_mli_value')))
    .style!
    .color;

const String _pendingHint = 'Değer girildikçe MLI hesaplanır';

void main() {
  group('setLoadModeFor', () {
    test('α_BW değerine göre mod', () {
      expect(setLoadModeFor(0.0), SetLoadMode.external);
      expect(setLoadModeFor(1.0), SetLoadMode.bodyweight);
      expect(setLoadModeFor(0.88), SetLoadMode.hybrid);
    });
  });

  test('steppedValue sınırların dışına çıkmaz, bozuk girişi sınıra çeker', () {
    const load = PhysiologicalLimits.externalLoadKg;
    expect(steppedValue(40, 2.5, load), 42.5);
    expect(steppedValue(null, 2.5, load), 2.5);
    expect(steppedValue(null, -2.5, load), isNull);
    expect(steppedValue(2.5, -2.5, load), isNull);
    expect(steppedValue(500, 2.5, load), isNull);
    expect(steppedValue(900, -2.5, load), 500);
    expect(steppedValue(1, -1, PhysiologicalLimits.reps), isNull);
  });

  testWidgets('- / + butonları ağırlığı ve MLI önizlemesini günceller', (
    tester,
  ) async {
    await _openSheet(tester, 'lat_pulldown', initialLoadKg: 40);
    final before = _mliShown(tester);
    await tester.tap(find.byKey(const ValueKey('set_effort_load_plus')));
    await tester.pump();
    expect(_mliShown(tester), isNot(before));
    await tester.tap(find.text('Kaydet'));
    await tester.pumpAndSettle();
    expect(_result!.loadKg, 42.5);
  });

  testWidgets('Lat Pulldown (α_BW = 0): kaldırılan ağırlık alanı, vücut '
      'ağırlığı kutusu yok, profil notu', (tester) async {
    await _openSheet(tester, 'lat_pulldown');

    expect(find.text('Kaldırılan ağırlık (kg)'), findsOneWidget);
    expect(find.text('Ekstra ağırlık (kg)'), findsNothing);
    expect(find.text('Vücut ağırlığı (kg)'), findsNothing);
    expect(
      find.text('Profil kilosu (70.0 kg) ile normalize edilir'),
      findsOneWidget,
    );
    expect(find.text('Tahmini Set Yükü'), findsOneWidget);

    // Varsayılan 0 değil: alan boş, placeholder gösterilir.
    final field = tester.widget<TextField>(
      find.byKey(const ValueKey('set_effort_load_field')),
    );
    expect(field.controller!.text, isEmpty);
    expect(field.decoration!.hintText, 'örn. 40');
    expect(_mliShown(tester), '0.0');

    // Ağırlık girilmeden Kaydet pasif; 0 kg girilince aralık hatası çıkar.
    expect(_saveEnabled(tester), isFalse);
    await tester.enterText(
      find.byKey(const ValueKey('set_effort_load_field')),
      '0',
    );
    await tester.pump();
    expect(find.text(_externalLoadError), findsOneWidget);
    expect(_saveEnabled(tester), isFalse);
    await tester.tap(find.text('Kaydet'));
    await tester.pumpAndSettle();
    expect(_closed, isFalse);

    // Ağırlık girilince MLI canlı güncellenir ve uyarı kalkar.
    await tester.enterText(
      find.byKey(const ValueKey('set_effort_load_field')),
      '40',
    );
    await tester.pump();
    final expected = _mliText(
      exerciseCatalog['lat_pulldown']!,
      const mli.WorkoutSet(reps: 10, rir: 2, bodyWeightKg: 70, loadKg: 40),
    );
    expect(_mliShown(tester), expected);
    expect(find.text(_externalLoadError), findsNothing);
    expect(_saveEnabled(tester), isTrue);

    // RIR değişimi de önizlemeye yansır.
    await tester.tap(find.byKey(const ValueKey('set_effort_rir_0')));
    await tester.pump();
    expect(
      _mliShown(tester),
      _mliText(
        exerciseCatalog['lat_pulldown']!,
        const mli.WorkoutSet(reps: 10, rir: 0, bodyWeightKg: 70, loadKg: 40),
      ),
    );

    await tester.tap(find.text('Kaydet'));
    await tester.pumpAndSettle();
    expect(_closed, isTrue);
    expect(_result!.loadKg, 40.0);
    expect(_result!.bodyWeightKg, 70.0);
    expect(_result!.extraWeightKg, 0.0);
    expect(_result!.rir, 0);
  });

  testWidgets('Ağırlık boşken önizleme nötrdür; uyarı rengi yalnızca geçersiz '
      'girişte', (tester) async {
    await _openSheet(tester, 'lat_pulldown');
    final field = find.byKey(const ValueKey('set_effort_load_field'));

    expect(_mliShown(tester), '0.0');
    expect(_mliColor(tester), AppColors.textMuted);
    expect(find.text(_pendingHint), findsOneWidget);

    await tester.enterText(field, '900');
    await tester.pump();
    expect(_mliColor(tester), AppColors.danger);
    expect(find.text(_pendingHint), findsNothing);

    await tester.enterText(field, '40');
    await tester.pump();
    expect(_mliColor(tester), AppColors.textHigh);
    expect(find.text(_pendingHint), findsNothing);

    // Alan yeniden boşaltılınca hata değil, nötr başlangıç.
    await tester.enterText(field, '');
    await tester.pump();
    expect(_mliColor(tester), AppColors.textMuted);
    expect(find.text(_pendingHint), findsOneWidget);
    expect(_saveEnabled(tester), isFalse);
  });

  testWidgets('Tekrar alanı boşken hata göstermez, Kaydet pasiftir', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1000, 2400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SetEffortSheet(
            exercise: exerciseCatalog['standard_pull_up']!,
            isTimed: false,
            targetValue: 10,
            valueEditable: true,
            profileBodyWeightKg: 70,
          ),
        ),
      ),
    );
    await tester.enterText(
      find.byKey(const ValueKey('set_effort_value_field')),
      '',
    );
    await tester.pump();
    expect(find.textContaining('Lütfen'), findsNothing);
    expect(_mliColor(tester), AppColors.textMuted);
    expect(_saveEnabled(tester), isFalse);
  });

  testWidgets('Çift dambıl / kablo hareketinde toplam ağırlık ipucu', (
    tester,
  ) async {
    await _openSheet(tester, 'incline_dumbbell_curl', initialLoadKg: 24);
    expect(
      find.textContaining('Toplam kaldırılan ağırlık (kg)'),
      findsOneWidget,
    );
    final field = tester.widget<TextField>(
      find.byKey(const ValueKey('set_effort_load_field')),
    );
    expect(field.controller!.text, '24');
  });

  testWidgets('Standard Pull-up (α_BW = 1): vücut ağırlığı ve ekstra '
      'ağırlık alanları', (tester) async {
    await _openSheet(tester, 'standard_pull_up', profileKg: 72.5);

    expect(find.text('Vücut ağırlığı (kg)'), findsOneWidget);
    expect(find.text('Ekstra ağırlık (kg)'), findsOneWidget);
    expect(find.text('Kaldırılan ağırlık (kg)'), findsNothing);
    expect(find.textContaining('normalize edilir'), findsNothing);

    final bw = tester.widget<TextField>(
      find.byKey(const ValueKey('set_effort_body_weight_field')),
    );
    expect(bw.controller!.text, '72.5');
    final extra = tester.widget<TextField>(
      find.byKey(const ValueKey('set_effort_extra_weight_field')),
    );
    expect(extra.controller!.text, '0');

    expect(
      _mliShown(tester),
      _mliText(
        exerciseCatalog['standard_pull_up']!,
        const mli.WorkoutSet(reps: 10, rir: 2, bodyWeightKg: 72.5),
      ),
    );

    await tester.enterText(
      find.byKey(const ValueKey('set_effort_extra_weight_field')),
      '10',
    );
    await tester.pump();
    await tester.tap(find.text('Kaydet'));
    await tester.pumpAndSettle();
    expect(_result!.extraWeightKg, 10.0);
    expect(_result!.bodyWeightKg, 72.5);
    expect(_result!.loadKg, isNull);
  });

  testWidgets('Back Squat (α_BW = 0.88): kaldırılan ağırlık + profil '
      'kilosu rozeti', (tester) async {
    await _openSheet(tester, 'back_squat');

    expect(find.text('Kaldırılan ağırlık (kg)'), findsOneWidget);
    expect(find.text('Vücut ağırlığı (kg)'), findsNothing);
    expect(
      find.text(
        "Profil kilosunun %88'i (61.6 kg) biyomekanik yüke otomatik eklenir.",
      ),
      findsOneWidget,
    );
    // Hibritte dış yük girilmese de gövde payı MLI üretir.
    expect(_mliShown(tester), isNot('0.0'));
  });

  testWidgets('Antrenman ekranı: Lat Pulldown setinde son ağırlık ve profil '
      'kilosu ön dolgulu', (tester) async {
    tester.view.physicalSize = const Size(1000, 2400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues({
      'profile_weight_kg': 80.0,
      'last_load_kg_lat_pulldown': 45.0,
    });
    final exercise = FakeExerciseRepository.catalogExercises.firstWhere(
      (e) => e.id == 'lat_pulldown',
    );

    await tester.pumpWidget(
      MaterialApp(home: WorkoutSessionScreen(exercise: exercise)),
    );
    await tester.pump();

    await tester.tap(find.text('SETİ TAMAMLA'));
    await tester.pumpAndSettle();

    expect(find.text('Kaldırılan ağırlık (kg)'), findsOneWidget);
    expect(find.text('Vücut ağırlığı (kg)'), findsNothing);
    expect(
      find.text('Profil kilosu (80.0 kg) ile normalize edilir'),
      findsOneWidget,
    );
    final field = tester.widget<TextField>(
      find.byKey(const ValueKey('set_effort_load_field')),
    );
    expect(field.controller!.text, '45');

    // Periyodik zamanlayıcıları kapatmak için ekranı kaldır.
    await tester.pumpWidget(const SizedBox());
  });

  group('Fizyolojik sınırlar', () {
    testWidgets('Saf dış ağırlık: 1000000 kg yazılamaz, 500 kg üstü hata '
        've pasif Kaydet', (tester) async {
      await _openSheet(tester, 'lat_pulldown');
      final field = find.byKey(const ValueKey('set_effort_load_field'));

      await tester.enterText(field, '1000000');
      await tester.pump();
      // Klavye sınırı: en fazla 6 karakter.
      final text = tester.widget<TextField>(field).controller!.text;
      expect(text.length, lessThanOrEqualTo(6));
      expect(find.text(_externalLoadError), findsOneWidget);
      expect(_saveEnabled(tester), isFalse);
      expect(_mliShown(tester), '—');

      await tester.tap(find.text('Kaydet'));
      await tester.pumpAndSettle();
      expect(_closed, isFalse);

      await tester.enterText(field, '500.5');
      await tester.pump();
      expect(find.text(_externalLoadError), findsOneWidget);
      expect(_saveEnabled(tester), isFalse);

      await tester.enterText(field, '500');
      await tester.pump();
      expect(find.text(_externalLoadError), findsNothing);
      expect(_saveEnabled(tester), isTrue);

      await tester.enterText(field, '0,5');
      await tester.pump();
      expect(_saveEnabled(tester), isTrue);
    });

    testWidgets('Giriş formatlayıcı: ikinci ondalık ayırıcı reddedilir', (
      tester,
    ) async {
      await _openSheet(tester, 'lat_pulldown');
      final field = find.byKey(const ValueKey('set_effort_load_field'));
      await tester.enterText(field, '12.5');
      await tester.pump();
      await tester.enterText(field, '12.5.3');
      await tester.pump();
      expect(tester.widget<TextField>(field).controller!.text, '12.5');
      await tester.enterText(field, '12,5,');
      await tester.pump();
      expect(tester.widget<TextField>(field).controller!.text, '12.5');
    });

    testWidgets('Hibrit: 0 kg geçerli, 500 kg üstü hata', (tester) async {
      await _openSheet(tester, 'back_squat');
      final field = find.byKey(const ValueKey('set_effort_load_field'));
      expect(_saveEnabled(tester), isTrue);

      await tester.enterText(field, '0');
      await tester.pump();
      expect(find.text(_externalLoadError), findsNothing);
      expect(_saveEnabled(tester), isTrue);

      await tester.enterText(field, '1000000');
      await tester.pump();
      expect(
        find.text('Lütfen 0 – 500 kg arasında geçerli bir ağırlık girin'),
        findsOneWidget,
      );
      expect(_saveEnabled(tester), isFalse);
    });

    testWidgets('Kalistenik: ekstra 150 kg, vücut ağırlığı 30–250 kg', (
      tester,
    ) async {
      await _openSheet(tester, 'standard_pull_up');
      final extra = find.byKey(const ValueKey('set_effort_extra_weight_field'));
      final bw = find.byKey(const ValueKey('set_effort_body_weight_field'));

      await tester.enterText(extra, '1000000');
      await tester.pump();
      expect(
        find.text(
          'Lütfen 0 – 150 kg arasında geçerli bir ekstra ağırlık girin',
        ),
        findsOneWidget,
      );
      expect(_saveEnabled(tester), isFalse);

      await tester.enterText(extra, '150');
      await tester.pump();
      expect(_saveEnabled(tester), isTrue);

      await tester.enterText(bw, '25');
      await tester.pump();
      expect(
        find.text(
          'Lütfen 30 – 250 kg arasında geçerli bir vücut ağırlığı girin',
        ),
        findsOneWidget,
      );
      expect(_saveEnabled(tester), isFalse);

      await tester.enterText(bw, '251');
      await tester.pump();
      expect(_saveEnabled(tester), isFalse);

      await tester.enterText(bw, '80');
      await tester.pump();
      expect(_saveEnabled(tester), isTrue);
    });

    testWidgets('Düzenlenebilir tekrar 1–100 aralığında', (tester) async {
      tester.view.physicalSize = const Size(1000, 2400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SetEffortSheet(
              exercise: exerciseCatalog['standard_pull_up']!,
              isTimed: false,
              targetValue: 10,
              valueEditable: true,
              profileBodyWeightKg: 70,
            ),
          ),
        ),
      );
      final value = find.byKey(const ValueKey('set_effort_value_field'));

      await tester.enterText(value, '1000000');
      await tester.pump();
      expect(tester.widget<TextField>(value).controller!.text, '100');
      expect(_saveEnabled(tester), isTrue);

      await tester.enterText(value, '101');
      await tester.pump();
      expect(
        find.text(
          'Lütfen 1 – 100 tekrar arasında geçerli bir tekrar sayısı girin',
        ),
        findsOneWidget,
      );
      expect(_saveEnabled(tester), isFalse);

      await tester.enterText(value, '0');
      await tester.pump();
      expect(_saveEnabled(tester), isFalse);
    });

    testWidgets('Düzenlenebilir izometrik süre 1–600 saniye', (tester) async {
      tester.view.physicalSize = const Size(1000, 2400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SetEffortSheet(
              exercise: exerciseCatalog['standard_pull_up']!,
              isTimed: true,
              targetValue: 30,
              valueEditable: true,
              profileBodyWeightKg: 70,
            ),
          ),
        ),
      );
      final value = find.byKey(const ValueKey('set_effort_value_field'));
      await tester.enterText(value, '601');
      await tester.pump();
      expect(
        find.text('Lütfen 1 – 600 saniye arasında geçerli bir süre girin'),
        findsOneWidget,
      );
      expect(_saveEnabled(tester), isFalse);
      await tester.enterText(value, '600');
      await tester.pump();
      expect(_saveEnabled(tester), isTrue);
    });
  });
}
