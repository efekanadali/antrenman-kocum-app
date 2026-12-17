// test/widgets/exercise_form_k2_k3_k8_test.dart
//
// Denetim raporundaki üç çizim bulgusunun regresyon testleri:
// * K2 Shrimp Squat: hamleden ayrı tek bacak çömelme; destek ayağı zeminde
//   sabit, arka ayak arkada havada elle kavranır, dipte arka diz zemine
//   yaklaşır ama altına inmez.
// * K3 Bilek Curl: oturarak, önkol uylukta sabit; yalnızca bilek döner.
// * K8 Pallof Press: kablo tek yandan, el hizasında yatay; gövde dik.

import 'dart:math' as math;

import 'package:calisthenics_app/data/repositories/fake_exercise_repository.dart';
import 'package:calisthenics_app/domain/enums/difficulty_level.dart';
import 'package:calisthenics_app/domain/enums/exercise_level.dart';
import 'package:calisthenics_app/domain/models/exercise.dart';
import 'package:calisthenics_app/presentation/widgets/ui/exercise_form_preview.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Exercise _named(String name) => Exercise(
  id: name.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), '_'),
  name: name,
  level: ExerciseLevel.beginner,
  difficulty: DifficultyLevel.easy,
  targetMuscleGroups: const [],
  muscleRatings: const {},
  description: '',
);

/// [p] noktasının [a]–[b] doğru parçasına uzaklığı.
double _segDist(Offset p, Offset a, Offset b) {
  final ab = b - a;
  final len2 = ab.dx * ab.dx + ab.dy * ab.dy;
  final t = len2 == 0
      ? 0.0
      : (((p - a).dx * ab.dx + (p - a).dy * ab.dy) / len2).clamp(0.0, 1.0);
  return (p - (a + ab * t)).distance;
}

const _frames = [0.0, 0.1, 0.2, 0.3, 0.4, 0.5, 0.6, 0.7, 0.8, 0.9, 1.0];

void main() {
  final catalog = FakeExerciseRepository.catalogExercises;
  Exercise byId(String id) => catalog.firstWhere((e) => e.id == id);

  group('K2 Shrimp Squat', () {
    final shrimp = byId('shrimp_squat');

    test('hamleden ayrı tek bacak çömelme varyantı', () {
      final d = ExerciseFormPreview.describe(shrimp);
      expect(d.movement, 'shrimpSquat');
      expect(d.category, 'Çömelme');
      expect(d.frontByDefault, isFalse);
      expect(ExerciseFormPreview.probe(shrimp).alternates, isFalse);
      expect(
        ExerciseFormPreview.describe(_named('Assisted Shrimp Squat')).movement,
        'shrimpSquat',
      );
      // Hamle çizimi değişmedi.
      expect(ExerciseFormPreview.describe(byId('lunge')).movement, 'lunge');
      expect(ExerciseFormPreview.anatomyViolations(shrimp), isEmpty);
    });

    test('destek ayağı groundY üzerinde sabit kalır', () {
      final p0 = ExerciseFormPreview.probe(shrimp, t: 0);
      for (final t in _frames) {
        final p = ExerciseFormPreview.probe(shrimp, t: t);
        expect(
          (p.sideNearAnkle - p0.sideNearAnkle).distance,
          lessThan(1e-9),
          reason: 't=$t destek ayağı kaymamalı',
        );
        expect(p.sideNearAnkle.dy, lessThanOrEqualTo(p.floorY), reason: 't=$t');
        expect(
          p.sideNearAnkle.dy,
          greaterThan(p.floorY - 0.03),
          reason: 't=$t destek ayağı yerde',
        );
      }
    });

    test('arka ayak arkada, havada ve elle kavranmış', () {
      for (final t in _frames) {
        final p = ExerciseFormPreview.probe(shrimp, t: t);
        // Ayak kalçanın arkasında ve zeminden belirgin yukarıda.
        expect(p.sideFarAnkle.dx, lessThan(p.sideHip.dx), reason: 't=$t');
        expect(
          p.sideFarAnkle.dy,
          lessThan(p.floorY - 0.15),
          reason: 't=$t arka ayak yere değmemeli',
        );
        expect(p.sideFarToe.dy, lessThan(p.floorY - 0.15), reason: 't=$t');
        // Diz bükülü: arka ayak dizden yukarıda (baldır geriye katlanır).
        expect(p.sideFarAnkle.dy, lessThan(p.sideFarKnee.dy), reason: 't=$t');
        // Arka taraftaki el ayağı kavrar (bilek ayak bileği–parmak
        // hattına el boyu kadar yakın).
        expect(
          _segDist(p.sideFarWrist, p.sideFarAnkle, p.sideFarToe),
          lessThan(0.035),
          reason: 't=$t el arka ayağı tutmalı',
        );
      }
    });

    test('bitişte kalça iner, arka diz zemine yaklaşır ama altına inmez', () {
      final top = ExerciseFormPreview.probe(shrimp, t: 0);
      final bottom = ExerciseFormPreview.probe(shrimp, t: 1);
      expect(bottom.sideHip.dy - top.sideHip.dy, greaterThan(0.15));
      // Destek dizi öne bükülür.
      expect(bottom.sideNearKnee.dx, greaterThan(bottom.sideNearAnkle.dx));
      expect(top.sideFarKnee.dy, lessThan(0.75));
      expect(bottom.sideFarKnee.dy, greaterThan(bottom.floorY - 0.08));
      for (final t in _frames) {
        final p = ExerciseFormPreview.probe(shrimp, t: t);
        // Diz ekleminin çizim kalınlığı (~0.02) zemine taşmasın.
        expect(
          p.sideFarKnee.dy,
          lessThan(p.floorY - 0.02),
          reason: 't=$t arka diz groundY altına inmemeli',
        );
        expect(p.sideNearKnee.dy, lessThan(p.floorY - 0.02), reason: 't=$t');
      }
    });
  });

  group('K3 Bilek Curl', () {
    final wrist = byId('wrist_curl');
    const cue =
        'Önkol sabit kalır, hareket yalnızca el bileğinden yapılır; bilek '
        'fleksörleri ve önkol izole olarak yüklenir.';

    test('Hammer Curl çiziminden ayrı, oturarak bilek curl', () {
      expect(ExerciseFormPreview.describe(wrist).movement, 'wristCurl');
      for (final name in ['Barbell Wrist Curl', 'Dumbbell Wrist Curl']) {
        expect(
          ExerciseFormPreview.describe(_named(name)).movement,
          'wristCurl',
          reason: name,
        );
        expect(ExerciseFormPreview.formCueFor(_named(name)), cue, reason: name);
      }
      expect(
        ExerciseFormPreview.describe(byId('hammer_curl')).movement,
        'dumbbellCurl',
      );
      expect(ExerciseFormPreview.formCueFor(wrist), cue);
      expect(ExerciseFormPreview.anatomyViolations(wrist), isEmpty);

      final p = ExerciseFormPreview.probe(wrist, t: 0);
      // Oturur: sehpa var, kalça diz hizasında, ayaklar yerde.
      expect(p.benchTiltDeg, 0);
      expect((p.sideHip.dy - p.sideNearKnee.dy).abs(), lessThan(0.04));
      expect(p.sideNearAnkle.dy, closeTo(p.floorY, 0.03));
    });

    test('önkol uylukta sabit, hareket yalnızca bilekte', () {
      final p0 = ExerciseFormPreview.probe(wrist, t: 0);
      // Önkol uyluk üstünde ~yatay, el dizin hemen önünden taşar.
      expect((p0.sideWrist.dy - p0.sideElbow.dy).abs(), lessThan(0.03));
      expect(p0.sideElbow.dy, lessThan(p0.sideNearKnee.dy));
      expect(p0.sideElbow.dx, lessThan(p0.sideNearKnee.dx));
      expect(p0.sideWrist.dx, greaterThan(p0.sideNearKnee.dx));

      var prevAngle = double.infinity;
      for (final t in _frames) {
        final p = ExerciseFormPreview.probe(wrist, t: t);
        for (final (a, b, what) in [
          (p.sideShoulder, p0.sideShoulder, 'omuz'),
          (p.sideElbow, p0.sideElbow, 'dirsek'),
          (p.sideWrist, p0.sideWrist, 'el bileği'),
          (p.sideHip, p0.sideHip, 'kalça'),
        ]) {
          expect((a - b).distance, lessThan(1e-9), reason: 't=$t $what sabit');
        }
        // El yönü monoton olarak aşağıdan yukarı döner.
        final angle = math.atan2(p.sideHandDir.dy, p.sideHandDir.dx);
        expect(angle, lessThan(prevAngle), reason: 't=$t');
        prevAngle = angle;
      }
      final p1 = ExerciseFormPreview.probe(wrist, t: 1);
      expect(p0.sideHandDir.dy, greaterThan(0.6), reason: 'başlangıç sarkık');
      expect(p1.sideHandDir.dy, lessThan(-0.6), reason: 'bitiş yukarı kıvrık');
    });

    test('diğer kollarda el önkol doğrultusunda kalır', () {
      final p = ExerciseFormPreview.probe(byId('hammer_curl'), t: 0.5);
      final fore = p.sideWrist - p.sideElbow;
      final u = fore / fore.distance;
      expect((p.sideHandDir - u).distance, lessThan(1e-9));
    });
  });

  group('K8 Pallof Press', () {
    final pallof = byId('pallof_press');

    test('ön görünümde tek taraflı yatay kablo', () {
      for (final t in _frames) {
        final p = ExerciseFormPreview.probe(pallof, t: t);
        expect(p.frontCables, hasLength(1), reason: 't=$t');
        final (anchor, handle) = p.frontCables.single;
        expect(anchor.dy, closeTo(handle.dy, 1e-9), reason: 't=$t yatay');
        expect(anchor.dx - p.frontTorsoX, greaterThan(0.3), reason: 't=$t');
        // Kablo iki elin ortasındaki sapa bağlanır.
        final mid = Offset.lerp(p.frontWrists[0], p.frontWrists[1], 0.5)!;
        expect((handle - mid).distance, lessThan(1e-9));
      }
      // Açışlarda kablo iki yandan gelmeye devam eder.
      for (final id in ['high_to_low_cable_fly', 'low_to_high_cable_fly']) {
        final p = ExerciseFormPreview.probe(byId(id), t: 0.5);
        expect(p.frontCables, hasLength(2), reason: id);
        final xs = p.frontCables.map((c) => c.$1.dx - p.frontTorsoX).toList();
        expect(xs[0] * xs[1], lessThan(0), reason: '$id iki yan');
      }
    });

    test('yan görünümde kablo el hizasında yatay, gövde dik ve sabit', () {
      final p0 = ExerciseFormPreview.probe(pallof, t: 0);
      final p1 = ExerciseFormPreview.probe(pallof, t: 1);
      for (final t in _frames) {
        final p = ExerciseFormPreview.probe(pallof, t: t);
        expect(p.sideCable, isNotNull);
        expect(p.sideCable!.dy, closeTo(p.sideWrist.dy, 0.005), reason: 't=$t');
        expect(p.sideTorsoFromVerticalDeg, lessThan(1), reason: 't=$t');
        expect((p.sideHip - p0.sideHip).distance, lessThan(1e-9));
        expect((p.sideShoulder - p0.sideShoulder).distance, lessThan(1e-9));
        expect(p.frontTorsoX, closeTo(p0.frontTorsoX, 1e-9));
        // El göğüs hizasında, önden düz itilir.
        expect(p.sideWrist.dy, closeTo(p0.sideWrist.dy, 0.005), reason: 't=$t');
        expect(p.sideWrist.dy, greaterThan(p.sideShoulder.dy));
      }
      // Başlangıç göğse yakın → bitiş kollar öne gergin.
      expect((p0.sideWrist - p0.sideShoulder).distance, lessThan(0.13));
      expect((p1.sideWrist - p1.sideShoulder).distance, greaterThan(0.30));
      expect(ExerciseFormPreview.anatomyViolations(pallof), isEmpty);
    });
  });

  testWidgets('üç kart Ön / Yan görünümde hatasız çizilir', (tester) async {
    for (final id in ['shrimp_squat', 'wrist_curl', 'pallof_press']) {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: ExerciseFormPreview(key: ValueKey(id), exercise: byId(id)),
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 300));
      for (final view in ['Ön', 'Yan']) {
        await tester.tap(find.text(view));
        await tester.pump(const Duration(milliseconds: 300));
      }
      expect(tester.takeException(), isNull, reason: id);
    }
    await tester.pumpWidget(const SizedBox());
  });
}
