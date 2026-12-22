// test/widgets/streak_details_screen_test.dart
//
// Seri ekranı: gerçek kayıtlar, boş durum, çevrimdışı ve hata durumu.

import 'dart:async';

import 'package:calisthenics_app/core/local_storage/workout_history_storage.dart';
import 'package:calisthenics_app/core/local_storage/workout_summary_storage.dart';
import 'package:calisthenics_app/domain/models/workout_session_summary.dart';
import 'package:calisthenics_app/presentation/providers/workout_history_provider.dart';
import 'package:calisthenics_app/presentation/screens/streak_details_screen.dart';
import 'package:calisthenics_app/presentation/widgets/ui/ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _History extends WorkoutHistoryStorage {
  _History(this.entries);
  final List<WorkoutSessionEntry> entries;
  @override
  Future<List<WorkoutSessionEntry>> loadSessions() async => entries;
}

class _Summaries extends WorkoutSummaryStorage {
  _Summaries(this.entries);
  final List<WorkoutSummaryEntry> entries;
  @override
  Future<List<WorkoutSummaryEntry>> loadSummaries() async => entries;
}

DateTime _ago(int days) {
  final n = DateTime.now();
  return DateTime(n.year, n.month, n.day - days);
}

WorkoutSessionSummary _cloud(int daysAgo, String name) => WorkoutSessionSummary(
  id: '$daysAgo',
  completedAt: _ago(daysAgo),
  durationSeconds: 720,
  exercisesDone: [name],
  totalMliWorkload: 50,
);

WorkoutSessionEntry _local(int daysAgo, String name) => WorkoutSessionEntry(
  exerciseName: name,
  totalTimeSeconds: 720,
  setsCompleted: 3,
  totalSets: 3,
  completedAt: _ago(daysAgo),
);

Future<void> _pump(
  WidgetTester tester, {
  required Stream<List<WorkoutSessionSummary>> cloud,
  List<WorkoutSessionEntry> history = const [],
  List<WorkoutSummaryEntry> summaries = const [],
}) async {
  // Dar telefon: taşma olursa test düşer.
  tester.view.physicalSize = const Size(360, 1600);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        workoutHistoryProvider.overrideWith((ref) => cloud),
        workoutHistoryStorageProvider.overrideWithValue(_History(history)),
        workoutSummaryStorageProvider.overrideWithValue(_Summaries(summaries)),
      ],
      child: const MaterialApp(home: StreakDetailsScreen()),
    ),
  );
  await tester.pump();
  await tester.pump();
  await tester.pump();
}

String _metric(WidgetTester tester, String key) =>
    tester.widget<MetricValue>(find.byKey(ValueKey(key))).value;

void main() {
  testWidgets('değerler kayıtlı antrenmanlardan gelir', (tester) async {
    await _pump(
      tester,
      cloud: Stream.value([
        _cloud(0, 'Çekiş Günü'),
        _cloud(1, 'İtiş Günü'),
        for (final d in [40, 41, 42, 43]) _cloud(d, 'Bacak Günü'),
      ]),
      // Bugünkü seansın cihaz kopyası: iki kez sayılmaz.
      history: [_local(0, 'Çekiş Günü')],
    );

    expect(_metric(tester, 'streak-current'), '2');
    expect(_metric(tester, 'streak-longest'), '4');
    expect(_metric(tester, 'streak-last30'), '2');
    expect(_metric(tester, 'streak-total-days'), '6');
    expect(find.text('Çekiş Günü'), findsOneWidget);
    expect(find.text('Dün'), findsOneWidget);
    expect(find.byKey(const ValueKey('streak-empty')), findsNothing);
  });

  testWidgets('takvim önceki aya geçer, bu aydan ileri gitmez', (tester) async {
    final n = DateTime.now();
    final previousMonth = DateTime(n.year, n.month - 1, 10);
    await _pump(
      tester,
      cloud: Stream.value([
        _cloud(0, 'A'),
        WorkoutSessionSummary(
          id: 'p',
          completedAt: previousMonth,
          durationSeconds: 60,
          exercisesDone: const ['B'],
          totalMliWorkload: 1,
        ),
      ]),
    );
    IconButton button(String tooltip) => tester.widget<IconButton>(
      find.ancestor(
        of: find.byTooltip(tooltip),
        matching: find.byType(IconButton),
      ),
    );
    expect(button('Sonraki ay').onPressed, isNull);
    await tester.tap(find.byTooltip('Önceki ay'));
    await tester.pump();
    expect(button('Önceki ay').onPressed, isNull);
    expect(
      tester
          .widget<Text>(find.byKey(const ValueKey('streak-month-count')))
          .data,
      '1 gün',
    );
  });

  testWidgets('antrenman yoksa sıfır ve boş durum gösterilir', (tester) async {
    await _pump(tester, cloud: Stream.value(const []));

    for (final key in [
      'streak-current',
      'streak-longest',
      'streak-last30',
      'streak-total-days',
    ]) {
      expect(_metric(tester, key), '0');
    }
    expect(find.byKey(const ValueKey('streak-empty')), findsOneWidget);
    expect(find.byKey(const ValueKey('streak-calendar')), findsNothing);
    expect(find.text('Son antrenmanlar'), findsNothing);
  });

  testWidgets('bulut yanıt vermezken cihaz kayıtları gösterilir', (
    tester,
  ) async {
    await _pump(
      tester,
      cloud: StreamController<List<WorkoutSessionSummary>>().stream,
      history: [_local(0, 'Plank')],
      summaries: [
        WorkoutSummaryEntry(
          date: _ago(1),
          totalLoad: 5,
          muscleLoad: const {},
          duration: 60,
        ),
      ],
    );
    expect(_metric(tester, 'streak-current'), '2');
    expect(find.text('Plank'), findsOneWidget);
    expect(find.text('Antrenman'), findsOneWidget);
  });

  testWidgets('geçmiş yüklenemezse "antrenman yok" denmez', (tester) async {
    await _pump(tester, cloud: Stream.error(Exception('ağ yok')));
    expect(find.text('Antrenman geçmişi yüklenemedi'), findsOneWidget);
    expect(find.byKey(const ValueKey('streak-empty')), findsNothing);
  });
}
