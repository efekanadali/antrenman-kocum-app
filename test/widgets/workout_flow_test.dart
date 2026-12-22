// test/widgets/workout_flow_test.dart
//
// Antrenman akışı: Ana Sayfa'dan tek dokunuşla seans, set varken çıkış onayı,
// "Bitir" ile otomatik kayıt ve Antrenman Tamamlandı özeti.

import 'dart:async';

import 'package:calisthenics_app/core/local_storage/workout_history_storage.dart';
import 'package:calisthenics_app/core/local_storage/workout_summary_storage.dart';
import 'package:calisthenics_app/data/repositories/fake_exercise_repository.dart';
import 'package:calisthenics_app/data/services/firestore_service.dart';
import 'package:calisthenics_app/domain/models/custom_program.dart';
import 'package:calisthenics_app/domain/models/muscle_recovery_state.dart';
import 'package:calisthenics_app/domain/models/workout_session_summary.dart';
import 'package:calisthenics_app/domain/services/exercise_mli_resolver.dart';
import 'package:calisthenics_app/domain/services/program_editor.dart';
import 'package:calisthenics_app/domain/services/program_preview.dart';
import 'package:calisthenics_app/presentation/providers/custom_program_provider.dart';
import 'package:calisthenics_app/presentation/providers/exercise_repository_provider.dart';
import 'package:calisthenics_app/presentation/providers/muscle_recovery_provider.dart';
import 'package:calisthenics_app/presentation/providers/user_name_provider.dart';
import 'package:calisthenics_app/presentation/providers/workout_history_provider.dart';
import 'package:calisthenics_app/presentation/routes/app_routes.dart';
import 'package:calisthenics_app/presentation/screens/custom_program_day_session_screen.dart';
import 'package:calisthenics_app/presentation/screens/home_screen.dart';
import 'package:calisthenics_app/presentation/screens/workout_session_screen.dart';
import 'package:calisthenics_app/presentation/screens/workout_summary_screen.dart';
import 'package:calisthenics_app/presentation/widgets/level_test_sheet.dart';
import 'package:calisthenics_app/presentation/widgets/scientific_model_sheet.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Programs extends CustomProgramNotifier {
  _Programs(this.load);

  final Future<List<CustomProgram>> Function() load;

  @override
  Future<List<CustomProgram>> build() => load();
}

class _MemoryHistory extends WorkoutHistoryStorage {
  final List<WorkoutSessionEntry> saved = [];

  /// Doluysa kayıt bu tamamlanana kadar bekler (yavaş disk).
  Completer<void>? gate;

  @override
  Future<List<WorkoutSessionEntry>> loadSessions() async => saved;

  @override
  Future<void> saveSession(WorkoutSessionEntry entry) async {
    await gate?.future;
    saved.add(entry);
  }
}

class _MemorySummaries extends WorkoutSummaryStorage {
  final List<WorkoutSummaryEntry> saved = [];
  bool fail = false;

  @override
  Future<List<WorkoutSummaryEntry>> loadSummaries() async => saved;

  @override
  Future<void> saveSummary(WorkoutSummaryEntry entry) async {
    if (fail) throw Exception('disk dolu');
    saved.add(entry);
  }
}

/// Çevrimdışı Firestore gibi davranır: yazımlar hiç tamamlanmaz.
class _OfflineFirestore implements FirestoreService {
  int sessions = 0;

  @override
  Future<void> saveWorkoutSession(Map<String, dynamic> sessionData) {
    sessions++;
    return Completer<void>().future;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => Completer<void>().future;
}

CustomProgramExercise _exercise(
  String id,
  String name, {
  int value = 10,
  bool isTimed = false,
}) => CustomProgramExercise(
  exerciseId: id,
  exerciseName: name,
  sets: 2,
  value: value,
  isTimed: isTimed,
);

final _pullUp = _exercise('standard_pull_up', 'Standard Pull-up');

CustomProgram _program({bool emptyFirstDay = false}) => CustomProgram(
  id: 'p1',
  name: 'Test Planı',
  daysCount: 2,
  createdAt: DateTime(2026, 1, 1),
  days: [
    CustomProgramDay(
      dayIndex: 1,
      name: 'Çekiş Günü',
      exercises: emptyFirstDay ? const [] : [_pullUp],
    ),
    CustomProgramDay(dayIndex: 2, name: 'İkinci Gün', exercises: [_pullUp]),
  ],
);

WorkoutSessionSummary _doneAt(DateTime at) => WorkoutSessionSummary(
  id: at.toIso8601String(),
  completedAt: at,
  durationSeconds: 600,
  exercisesDone: const ['x'],
  totalMliWorkload: 100,
);

class _Env {
  final history = _MemoryHistory();
  final summaries = _MemorySummaries();
  final firestore = _OfflineFirestore();
  final pushed = <RouteSettings>[];

  Future<void> pump(
    WidgetTester tester,
    Widget home, {
    Future<List<CustomProgram>> Function()? programs,
    List<WorkoutSessionSummary> sessions = const [],
    bool settle = true,
  }) async {
    tester.view.physicalSize = const Size(1000, 3000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues({
      kUserDisplayNameKey: 'Efekan Adalı',
    });
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          customProgramProvider.overrideWith(
            () => _Programs(programs ?? () async => [_program()]),
          ),
          workoutHistoryProvider.overrideWith((ref) => Stream.value(sessions)),
          muscleRecoveryProvider.overrideWith(
            (ref) => Stream.value(const MuscleRecoveryState()),
          ),
          exerciseRepositoryProvider.overrideWithValue(
            FakeExerciseRepository(),
          ),
          exerciseMliResolverProvider.overrideWith(
            (ref) async => ExerciseMliResolver(
              catalog: FakeExerciseRepository.catalogExercises,
            ),
          ),
          workoutHistoryStorageProvider.overrideWithValue(history),
          workoutSummaryStorageProvider.overrideWithValue(summaries),
          firestoreServiceProvider.overrideWithValue(firestore),
        ],
        child: MaterialApp(
          // `home:` kullanılmaz: '/' rotasını kendine ayırırdı.
          onGenerateInitialRoutes: (_) => [
            MaterialPageRoute(builder: (_) => home),
          ],
          onGenerateRoute: (settings) {
            pushed.add(settings);
            if (settings.name == AppRoutes.home) {
              return MaterialPageRoute(
                settings: settings,
                builder: (_) => const Scaffold(body: Text('ana sayfa')),
              );
            }
            return AppRoutes.generateRoute(settings);
          },
        ),
      ),
    );
    if (settle) await tester.pumpAndSettle();
  }

  /// Seansı, altında bir önceki ekran olacak biçimde açar.
  Future<void> openSession(
    WidgetTester tester, {
    List<CustomProgramExercise>? exercises,
    List<WorkoutSessionSummary> sessions = const [],
  }) async {
    final day = CustomProgramDay(
      dayIndex: 1,
      name: 'Çekiş Günü',
      exercises: exercises ?? [_pullUp],
    );
    await pump(
      tester,
      Builder(
        builder: (context) => TextButton(
          onPressed: () => Navigator.pushNamed(
            context,
            AppRoutes.customProgramDaySession,
            arguments: CustomProgramDaySessionArgs(
              programName: 'Test Planı',
              day: day,
            ),
          ),
          child: const Text('önceki ekran'),
        ),
      ),
      sessions: sessions,
    );
    await tester.tap(find.text('önceki ekran'));
    await _step(tester);
    // Ekran kapanırsa zamanlayıcılar da kapanır.
    addTearDown(() => tester.pumpWidget(const SizedBox()));
  }
}

/// Hareketler sekmesindeki gibi tek hareketlik seansı bir önceki ekranın
/// üstünde açar.
Future<_Env> _openSingle(WidgetTester tester, String exerciseId) async {
  final env = _Env();
  final exercise = FakeExerciseRepository.catalogExercises.firstWhere(
    (e) => e.id == exerciseId,
  );
  await env.pump(
    tester,
    Builder(
      builder: (context) => TextButton(
        onPressed: () => Navigator.push(
          context,
          MaterialPageRoute<void>(
            builder: (_) => WorkoutSessionScreen(exercise: exercise),
          ),
        ),
        child: const Text('önceki ekran'),
      ),
    ),
  );
  await _tap(tester, find.text('önceki ekran'));
  addTearDown(() => tester.pumpWidget(const SizedBox()));
  return env;
}

String _field(WidgetTester tester, String key) => tester
    .widget<TextField>(find.byKey(ValueKey('set_effort_${key}_field')))
    .controller!
    .text;

Finder _step1(String key, {required bool plus}) =>
    find.byKey(ValueKey('set_effort_${key}_${plus ? 'plus' : 'minus'}'));

/// Seans ekranında sürekli animasyon/zamanlayıcı olduğundan pumpAndSettle
/// yerine sabit adımlar kullanılır.
Future<void> _step(WidgetTester tester) async {
  for (var i = 0; i < 6; i++) {
    await tester.pump(const Duration(milliseconds: 150));
  }
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.tap(finder);
  await _step(tester);
}

Future<void> _completeSet(WidgetTester tester) async {
  await _tap(tester, find.text('Seti Tamamla'));
  await _tap(tester, find.byKey(const ValueKey('set_effort_save')));
}

/// Titreşim çağrılarını sırayla toplar.
List<String> _recordHaptics(WidgetTester tester) {
  final calls = <String>[];
  final messenger = tester.binding.defaultBinaryMessenger;
  messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
    if (call.method == 'HapticFeedback.vibrate') {
      calls.add('${call.arguments}'.split('.').last);
    }
    return null;
  });
  addTearDown(
    () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
  );
  return calls;
}

final _exitDialog = find.byKey(const ValueKey('session-exit-dialog'));
final _finish = find.byKey(const ValueKey('session-finish'));

String _richText(WidgetTester tester, String key) => tester
    .widget<RichText>(
      find
          .descendant(
            of: find.byKey(ValueKey(key)),
            matching: find.byType(RichText),
          )
          .first,
    )
    .text
    .toPlainText();

void main() {
  group('Seanstan çıkış', () {
    testWidgets('set yokken X sormadan kapatır', (tester) async {
      final env = _Env();
      await env.openSession(tester);
      await _tap(tester, find.byTooltip('Kapat'));
      expect(_exitDialog, findsNothing);
      expect(find.byType(CustomProgramDaySessionScreen), findsNothing);
    });

    testWidgets('set varken X onay ister; Devam Et setleri korur, Çık kapatır',
        (tester) async {
      final env = _Env();
      await env.openSession(tester);
      await _completeSet(tester);

      await _tap(tester, find.byTooltip('Kapat'));
      expect(_exitDialog, findsOneWidget);
      expect(find.text('Antrenmandan çıkmak istiyor musun?'), findsOneWidget);
      expect(find.text('Kaydedilmemiş setlerin silinecek.'), findsOneWidget);

      await _tap(tester, find.byKey(const ValueKey('session-exit-stay')));
      expect(_exitDialog, findsNothing);
      expect(find.byType(CustomProgramDaySessionScreen), findsOneWidget);
      expect(find.text('SET 2 / 2'), findsOneWidget);

      await _tap(tester, find.byTooltip('Kapat'));
      await _tap(tester, find.byKey(const ValueKey('session-exit-confirm')));
      expect(find.byType(CustomProgramDaySessionScreen), findsNothing);
      expect(find.text('önceki ekran'), findsOneWidget);
      expect(env.history.saved, isEmpty);
    });

    testWidgets('sistem geri tuşu da set varken onay ister', (tester) async {
      final env = _Env();
      await env.openSession(tester);
      await _completeSet(tester);
      await tester.binding.handlePopRoute();
      await _step(tester);
      expect(_exitDialog, findsOneWidget);
      expect(
        find.byType(CustomProgramDaySessionScreen, skipOffstage: false),
        findsOneWidget,
      );
    });
  });

  group('Tek hareketlik seanstan çıkış', () {
    testWidgets('set yokken X sormadan kapatır', (tester) async {
      await _openSingle(tester, 'standard_pull_up');
      await _tap(tester, find.byTooltip('Kapat'));
      expect(_exitDialog, findsNothing);
      expect(find.byType(WorkoutSessionScreen), findsNothing);
    });

    testWidgets('set varken X ve geri tuşu onay ister; Devam Et setleri korur, '
        'Çık kapatır', (tester) async {
      await _openSingle(tester, 'standard_pull_up');
      await _tap(tester, find.text('SETİ TAMAMLA'));
      await _tap(tester, find.byKey(const ValueKey('set_effort_save')));
      expect(find.textContaining('SET 2 /'), findsOneWidget);

      await _tap(tester, find.byTooltip('Kapat'));
      expect(_exitDialog, findsOneWidget);
      expect(find.text('Kaydedilmemiş setlerin silinecek.'), findsOneWidget);
      await _tap(tester, find.byKey(const ValueKey('session-exit-stay')));
      expect(find.textContaining('SET 2 /'), findsOneWidget);

      await tester.binding.handlePopRoute();
      await _step(tester);
      expect(_exitDialog, findsOneWidget);
      await _tap(tester, find.byKey(const ValueKey('session-exit-confirm')));
      expect(find.byType(WorkoutSessionScreen), findsNothing);
      expect(find.text('önceki ekran'), findsOneWidget);
    });
  });

  testWidgets('kilo girilmemişse önizleme ve seans aynı yükü verir', (
    tester,
  ) async {
    const bench = CustomProgramExercise(
      exerciseId: 'barbell_bench_press',
      exerciseName: 'Barbell Bench Press',
      sets: 2,
      value: 10,
      isTimed: false,
      loadKg: 60,
    );
    final preview = estimateProgramPreview(
      const [bench],
      ExerciseMliResolver(catalog: FakeExerciseRepository.catalogExercises),
    );
    final env = _Env();
    await env.openSession(tester, exercises: const [bench]);
    // Hedef tekrar, hedef yük ve RIR 2 aynen onaylanır.
    await _completeSet(tester);
    await _completeSet(tester);
    expect(preview.totalMli, greaterThan(0));
    expect(
      env.summaries.saved.single.totalLoad,
      closeTo(preview.totalMli, 1e-6),
    );
  });

  group('Akıllı set varsayılanı', () {
    testWidgets('program: ilk set hedefle, sonraki set önceki setle açılır ve '
        'yapılan tekrar kaydedilir', (tester) async {
      final env = _Env();
      await env.openSession(tester);
      await _tap(tester, find.text('Seti Tamamla'));
      expect(_field(tester, 'value'), '10');
      for (var i = 0; i < 3; i++) {
        await tester.tap(_step1('value', plus: false));
        await tester.pump();
      }
      await tester.tap(_step1('extra_weight', plus: true));
      await tester.pump();
      await _tap(tester, find.byKey(const ValueKey('set_effort_save')));

      await _tap(tester, find.text('Seti Tamamla'));
      expect(_field(tester, 'value'), '7');
      expect(_field(tester, 'extra_weight'), '2.5');
      expect(find.text('Hedef: 10 tekrar'), findsOneWidget);
      await _tap(tester, find.byKey(const ValueKey('set_effort_save')));
      expect(_richText(tester, 'summary-reps'), '14');
    });

    testWidgets('program: yeni harekete önceki hareketin tekrarı taşınmaz',
        (tester) async {
      final env = _Env();
      await env.openSession(
        tester,
        exercises: [
          _exercise('standard_push_up', 'Standard Push-up', value: 20),
          _exercise('plank', 'Plank', value: 30, isTimed: true),
        ],
      );
      await _completeSet(tester);
      await _completeSet(tester);
      await _tap(tester, find.text('Seti Tamamla'));
      expect(_field(tester, 'value'), '30');
      await tester.tap(_step1('value', plus: true));
      await tester.pump();
      expect(_field(tester, 'value'), '35');
    });

    testWidgets('tek hareket: ağırlık ve tekrar yuvarlanmadan taşınır',
        (tester) async {
      await _openSingle(tester, 'lat_pulldown');
      await _tap(tester, find.text('SETİ TAMAMLA'));
      await tester.enterText(
        find.byKey(const ValueKey('set_effort_load_field')),
        '41.25',
      );
      await tester.enterText(
        find.byKey(const ValueKey('set_effort_value_field')),
        '9',
      );
      await tester.pump();
      await _tap(tester, find.byKey(const ValueKey('set_effort_save')));
      await _tap(tester, find.text('SETİ TAMAMLA'));
      expect(_field(tester, 'load'), '41.25');
      expect(_field(tester, 'value'), '9');
    });
  });

  group('Dinlenme kontrolleri', () {
    testWidgets('+15, +30 ve Atla ana butonun hemen üstündedir', (
      tester,
    ) async {
      final env = _Env();
      await env.openSession(tester);
      await _completeSet(tester);
      int remaining() {
        final parts = tester
            .widget<Text>(find.byKey(const ValueKey('rest-remaining')))
            .data!
            .split(':');
        return int.parse(parts[0]) * 60 + int.parse(parts[1]);
      }

      final before = remaining();
      await tester.tap(find.byKey(const ValueKey('rest-add-15')));
      await tester.tap(find.byKey(const ValueKey('rest-add-30')));
      await tester.pump();
      expect(remaining(), before + 45);

      final skip = tester.getRect(find.byKey(const ValueKey('rest-skip')));
      expect(skip.height, greaterThanOrEqualTo(48));
      expect(
        tester.getRect(find.text('Seti Tamamla')).top - skip.bottom,
        lessThan(40),
      );
      await _tap(tester, find.byKey(const ValueKey('rest-skip')));
      expect(find.byKey(const ValueKey('rest-remaining')), findsNothing);
    });

    testWidgets('tek harekette de çalışır', (
      tester,
    ) async {
      await _openSingle(tester, 'standard_pull_up');
      await _tap(tester, find.text('SETİ TAMAMLA'));
      await _tap(tester, find.byKey(const ValueKey('set_effort_save')));
      await tester.tap(find.byKey(const ValueKey('rest-add-30')));
      await tester.pump();
      expect(find.textContaining(RegExp('^01:(29|30)')), findsOneWidget);
      await _tap(tester, find.byKey(const ValueKey('rest-skip')));
      expect(find.byKey(const ValueKey('rest-skip')), findsNothing);
    });

    testWidgets('program seansı dinlenirken küçük ekrana sığar', (
      tester,
    ) async {
      final env = _Env();
      await env.openSession(tester);
      await _completeSet(tester);
      tester.view.physicalSize = const Size(320, 568);
      await _step(tester);
      expect(tester.takeException(), isNull);
      expect(find.byKey(const ValueKey('rest-skip')), findsOneWidget);
    });
  });

  group('Bitir ve özet', () {
    testWidgets('set yokken Bitir kayıt oluşturmadan kapatır', (tester) async {
      final env = _Env();
      await env.openSession(tester);
      await _tap(tester, _finish);
      expect(find.byType(WorkoutSummaryScreen), findsNothing);
      expect(find.text('önceki ekran'), findsOneWidget);
      expect(env.history.saved, isEmpty);
    });

    testWidgets('Bitir çevrimdışıyken de kaydeder ve özeti gösterir',
        (tester) async {
      final now = DateTime.now();
      final env = _Env();
      await env.openSession(
        tester,
        sessions: [_doneAt(DateTime(now.year, now.month, now.day - 1, 12))],
      );
      await _completeSet(tester);
      await _tap(tester, _finish);

      expect(find.text('Antrenman Tamamlandı'), findsOneWidget);
      expect(find.text('Seansın kaydedildi'), findsOneWidget);

      final entry = env.history.saved.single;
      expect(entry.setsCompleted, 1);
      expect(entry.totalSets, 2);
      final summary = env.summaries.saved.single;
      expect(summary.totalLoad, greaterThan(0));
      expect(env.firestore.sessions, 1);

      expect(_richText(tester, 'summary-sets'), '1 /2');
      expect(_richText(tester, 'summary-reps'), '10');
      expect(
        _richText(tester, 'summary-load'),
        '${summary.totalLoad.round()} MLI',
      );
      // Dün + bugün.
      expect(_richText(tester, 'summary-streak'), '2 gün seri');
      expect(
        tester
            .widget<Text>(find.byKey(const ValueKey('summary-congrats')))
            .data,
        contains('Efekan'),
      );

      await _tap(tester, find.byKey(const ValueKey('summary-home')));
      expect(find.text('ana sayfa'), findsOneWidget);
      expect(env.history.saved, hasLength(1));
      expect(env.summaries.saved, hasLength(1));
    });

    testWidgets('son set tamamlanınca özet kendiliğinden açılır; süreli '
        'hareket saniye olarak sayılır', (tester) async {
      final env = _Env();
      await env.openSession(
        tester,
        exercises: [_exercise('plank', 'Plank', value: 30, isTimed: true)],
      );
      await _completeSet(tester);
      await _completeSet(tester);

      expect(find.text('Antrenman Tamamlandı'), findsOneWidget);
      expect(_richText(tester, 'summary-hold'), '60 sn');
      expect(find.byKey(const ValueKey('summary-reps')), findsNothing);
      expect(env.history.saved, hasLength(1));
    });

    testWidgets('kayıt başarısızsa bildirir; tekrar deneme çift kayıt '
        'oluşturmaz', (tester) async {
      final env = _Env()..summaries.fail = true;
      await env.openSession(tester);
      await _completeSet(tester);
      await _tap(tester, _finish);

      expect(find.text('Seansın kaydedildi'), findsNothing);
      final retry = find.byKey(const ValueKey('summary-retry'));
      expect(retry, findsOneWidget);

      env.summaries.fail = false;
      await _tap(tester, retry);
      expect(find.text('Seansın kaydedildi'), findsOneWidget);
      expect(env.history.saved, hasLength(1));
      expect(env.summaries.saved, hasLength(1));
      expect(env.firestore.sessions, 1);
    });

    testWidgets('tek hareketlik seans özet açılınca bir kez kaydedilir; geri '
        'tuşu kaydı etkilemez', (tester) async {
      final env = await _openSingle(tester, 'standard_pull_up');
      await _tap(tester, find.text('SETİ TAMAMLA'));
      await _tap(tester, find.byKey(const ValueKey('set_effort_save')));
      // Hızlı çift dokunuş.
      await tester.tap(find.text('BİTİR'));
      await tester.tap(find.text('BİTİR'), warnIfMissed: false);
      await _step(tester);

      expect(find.byType(WorkoutSummaryScreen), findsOneWidget);
      expect(
        env.pushed.where((r) => r.name == AppRoutes.workoutSummary),
        hasLength(1),
      );
      expect(find.text('Seansın kaydedildi'), findsOneWidget);
      expect(find.text('Seansı Kaydet ve Bitir'), findsNothing);

      await tester.binding.handlePopRoute();
      await _step(tester);
      expect(env.history.saved.single.setsCompleted, 1);
      expect(env.summaries.saved, hasLength(1));
      expect(env.firestore.sessions, 1);
    });

    testWidgets('tek hareketlik seansta kayıt sürerken çıkılsa da tamamlanır',
        (tester) async {
      final env = await _openSingle(tester, 'standard_pull_up');
      await _tap(tester, find.text('SETİ TAMAMLA'));
      await _tap(tester, find.byKey(const ValueKey('set_effort_save')));
      final gate = env.history.gate = Completer<void>();
      await _tap(tester, find.text('BİTİR'));
      expect(find.text('Kaydediliyor'), findsOneWidget);

      await tester.pumpWidget(const SizedBox());
      gate.complete();
      await _step(tester);
      expect(env.history.saved, hasLength(1));
      expect(env.summaries.saved, hasLength(1));
    });

    testWidgets('tek hareketlik seansta set yokken BİTİR kayıt oluşturmaz',
        (tester) async {
      final env = await _openSingle(tester, 'standard_pull_up');
      await _tap(tester, find.text('BİTİR'));
      expect(find.text('önceki ekran'), findsOneWidget);
      expect(env.history.saved, isEmpty);
      expect(env.firestore.sessions, 0);
    });
  });

  group('Titreşimler', () {
    testWidgets('set hafif, çıkış uyarısı güçlü, bitiş orta', (tester) async {
      final haptics = _recordHaptics(tester);
      final env = _Env();
      await env.openSession(tester);
      await _completeSet(tester);
      expect(haptics, ['lightImpact']);

      await _tap(tester, find.byTooltip('Kapat'));
      expect(haptics.last, 'heavyImpact');
      await _tap(tester, find.byKey(const ValueKey('session-exit-stay')));

      haptics.clear();
      await _tap(tester, _finish);
      expect(haptics, ['mediumImpact']);
    });

    testWidgets('dinlenme kendiliğinden bitince orta', (tester) async {
      final haptics = _recordHaptics(tester);
      final env = _Env();
      await env.openSession(tester);
      await _completeSet(tester);
      haptics.clear();
      for (var i = 0; i < 61; i++) {
        await tester.pump(const Duration(seconds: 1));
      }
      expect(haptics, ['mediumImpact']);
    });

    testWidgets('dinlenmeyi atlamak en hafif; son sette yalnızca bitiş titreşimi', (tester) async {
      final haptics = _recordHaptics(tester);
      final env = _Env();
      await env.openSession(tester);
      await _completeSet(tester);
      haptics.clear();
      await _tap(tester, find.byKey(const ValueKey('rest-skip')));
      expect(haptics, ['selectionClick']);
      haptics.clear();
      await _completeSet(tester);
      expect(haptics, ['mediumImpact']);
    });
  });

  testWidgets('özet süreyi birimiyle tutarlı yazar', (tester) async {
    for (final (seconds, label) in [(5, '5 sn'), (720, '12 dk'), (725, '12:05')]) {
      final env = _Env();
      await env.pump(
        tester,
        WorkoutSummaryScreen(
          key: ValueKey(seconds),
          args: WorkoutSummaryArgs(
            exerciseName: 'Pull-up',
            totalTime: Duration(seconds: seconds),
            setsCompleted: 1,
            totalSets: 1,
            totalLoad: 50,
            muscleLoad: const {'back': 50},
          ),
        ),
      );
      expect(_richText(tester, 'summary-duration'), label);
      await tester.pumpWidget(const SizedBox());
    }
  });

  group('workoutCongratsMessage', () {
    String message(int done, int streak) => workoutCongratsMessage(
      name: 'Efekan',
      setsCompleted: done,
      totalSets: 6,
      streak: streak,
    );

    test('duruma göre değişir ve her zaman adla hitap eder', () {
      expect(message(6, 1), contains('tüm setleri tamamladın'));
      expect(message(6, 4), contains('4 gündür'));
      expect(message(2, 4), contains('2 seti tamamladın'));
      expect(message(0, 0), isNot(contains('tamamladın')));
      for (final m in [message(6, 1), message(6, 4), message(2, 4)]) {
        expect(m, contains('Efekan'));
      }
      for (final m in [for (final s in [1, 4]) ...[message(6, s), message(2, s)], message(0, 0)]) {
        expect(m, isNot(contains('!')));
        expect(m, isNot(contains('Harika')));
      }
    });
  });

  group('Ana Sayfa "Antrenmana Başla"', () {
    const home = HomeTodayScreen(showBottomNav: false);
    final start = find.byKey(const ValueKey('home-start-workout'));

    CustomProgramDaySessionArgs openedSession(_Env env) {
      expect(env.pushed.map((r) => r.name), [
        AppRoutes.customProgramDaySession,
      ]);
      return env.pushed.single.arguments! as CustomProgramDaySessionArgs;
    }

    testWidgets('tek dokunuşla bugünün seansını açar', (tester) async {
      final env = _Env();
      await env.pump(tester, home);
      addTearDown(() => tester.pumpWidget(const SizedBox()));
      expect(find.text('Çekiş Günü'), findsOneWidget);

      await _tap(tester, start);
      expect(find.byType(CustomProgramDaySessionScreen), findsOneWidget);
      expect(openedSession(env).day.name, 'Çekiş Günü');
    });

    testWidgets('bugün antrenman yapıldıysa sıradaki günü gösterir ve açar',
        (tester) async {
      final env = _Env();
      await env.pump(tester, home, sessions: [_doneAt(DateTime.now())]);
      addTearDown(() => tester.pumpWidget(const SizedBox()));
      expect(find.text('SIRADAKİ ANTRENMAN'), findsOneWidget);
      expect(find.text('İkinci Gün'), findsOneWidget);

      await _tap(tester, start);
      expect(openedSession(env).day.name, 'İkinci Gün');
    });

    testWidgets('referans notu akışta değil, (i) ile açılır', (tester) async {
      final env = _Env();
      await env.pump(tester, home);
      addTearDown(() => tester.pumpWidget(const SizedBox()));
      expect(find.text(kRecoveryReferenceNote), findsNothing);

      await _tap(tester, find.byKey(const ValueKey('home-recovery-info')));
      expect(find.text(kRecoveryReferenceNote), findsOneWidget);
    });

    testWidgets('programı olmayana seviye testini açar', (tester) async {
      final env = _Env();
      await env.pump(tester, home, programs: () async => []);
      expect(find.text('Push Day'), findsNothing);
      // Kart başlığı ve buton aynı yazımı kullanır.
      expect(find.text('Programını Oluştur'), findsNWidgets(2));
      expect(find.text('Programını oluştur'), findsNothing);
      expect(find.text('Antrenmana Başla'), findsNothing);

      await _tap(tester, start);
      expect(find.byType(LevelTestSheet), findsOneWidget);
    });

    testWidgets('programlar yüklenirken "program yok" demez', (tester) async {
      final env = _Env();
      await env.pump(
        tester,
        home,
        programs: () => Completer<List<CustomProgram>>().future,
        settle: false,
      );
      await _step(tester);
      expect(find.text('Programını Oluştur'), findsNothing);
      await _tap(tester, start);
      expect(env.pushed, isEmpty);
    });

    testWidgets('boş günde düzenleme ekranını açar', (tester) async {
      final env = _Env();
      await env.pump(
        tester,
        home,
        programs: () async => [_program(emptyFirstDay: true)],
      );
      expect(find.text('Hareket Ekle'), findsOneWidget);
      await _tap(tester, start);
      expect(env.pushed.single.name, AppRoutes.programDayEditor);
    });

    test('nextProgramDay haftalık günler bitince başa döner', () {
      final program = _program();
      expect(nextProgramDay(program, 0)!.dayIndex, 1);
      expect(nextProgramDay(program, 1)!.dayIndex, 2);
      expect(nextProgramDay(program, 2)!.dayIndex, 1);
      expect(nextProgramDay(program.copyWith(days: const []), 0), isNull);
    });
  });
}
