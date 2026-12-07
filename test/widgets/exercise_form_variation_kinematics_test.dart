// test/widgets/exercise_form_variation_kinematics_test.dart
//
// Form önizlemesinin varyasyonları gerçekten farklı çizdiğini doğrular:
// FormKinematics adından doğru parametreleri çıkarır ve çizici bu
// parametreleri Ön / Yan görünüm geometrisine uygular (geniş / elmas tutuş,
// eğimli gövde, öne eğilme, ters-V / dikey eksen, tek taraflı uzuv, kalça
// açısı). Kartta "Biyomekanik Form Farkı" ipucu gösterilir.

import 'package:calisthenics_app/data/repositories/fake_exercise_repository.dart';
import 'package:calisthenics_app/domain/enums/difficulty_level.dart';
import 'package:calisthenics_app/domain/enums/exercise_level.dart';
import 'package:calisthenics_app/domain/models/exercise.dart';
import 'package:calisthenics_app/domain/services/form_kinematics.dart';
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

void main() {
  final catalog = FakeExerciseRepository.catalogExercises;
  Exercise byId(String id) => catalog.firstWhere((e) => e.id == id);

  final standard = byId('standard_push_up');
  final wide = byId('wide_push_up');
  final diamond = byId('diamond_push_up');
  final decline = byId('decline_push_up');
  final incline = byId('incline_push_up');
  final pike = byId('pike_push_up');

  group('FormKinematics: varyasyon parametreleri', () {
    test('Wide / Diamond / Decline / Pike birbirinden farklı parametre üretir',
        () {
      final k = [
        for (final e in [standard, wide, diamond, decline, pike])
          FormKinematics.of(e),
      ];
      expect(k.toSet(), hasLength(5), reason: k.join('\n'));
      expect(k.first.isStandard, isTrue);

      final w = FormKinematics.of(wide);
      expect(w.gripWidthScale, 1.6);
      expect(w.elbowFlareScale, greaterThan(1));

      final d = FormKinematics.of(diamond);
      expect(d.gripWidthScale, lessThan(0.5));
      expect(d.elbowFlareScale, lessThan(1));

      final dc = FormKinematics.of(decline);
      expect(dc.bodyPitchDeg, -22);
      expect(dc.platform, FormPlatform.feet);

      final ic = FormKinematics.of(incline);
      expect(ic.bodyPitchDeg, 22);
      expect(ic.platform, FormPlatform.hands);

      expect(FormKinematics.of(pike).bodyAxisDeg, 65);
      expect(
        FormKinematics.of(byId('handstand_push_up')).bodyAxisDeg,
        90,
      );
    });

    test('ad tabanlı varyasyonlar (sumo, close-grip, archer, L-sit …)', () {
      final sumo = FormKinematics.of(_named('Sumo Squat'));
      expect(sumo.stanceWidthScale, 1.6);
      expect(sumo.kneeFlareScale, greaterThan(1));
      expect(sumo.gripWidthScale, 1.0);

      expect(
        FormKinematics.of(_named('Close-Grip Push-up')).isNarrowGrip,
        isTrue,
      );
      expect(
        FormKinematics.of(_named('Wide Pull-up')).gripWidthScale,
        1.6,
      );
      expect(
        FormKinematics.of(byId('archer_pull_up')).asymmetry,
        FormAsymmetry.arm,
      );
      expect(
        FormKinematics.of(_named('Typewriter Pull-up')).asymmetry,
        FormAsymmetry.arm,
      );
      expect(
        FormKinematics.of(byId('bulgarian_split_squat')).asymmetry,
        FormAsymmetry.leg,
      );
      expect(
        FormKinematics.of(_named('Single-Leg Glute Bridge')).asymmetry,
        FormAsymmetry.leg,
      );
      expect(
        FormKinematics.of(byId('pseudo_planche_push_up')).leanOffset,
        greaterThan(0),
      );
      expect(
        FormKinematics.of(_named('Planche Lean')).leanOffset,
        greaterThan(0),
      );
      final ePike = FormKinematics.of(_named('Elevated Pike Push-up'));
      expect(ePike.bodyAxisDeg, greaterThan(65));
      expect(ePike.platform, FormPlatform.feet);
      expect(FormKinematics.of(_named('L-Sit Pull-up')).hipFlexionDeg, 90);
      expect(
        FormKinematics.of(byId('hanging_leg_raise')).hipFlexionDeg,
        90,
      );
      expect(FormKinematics.of(byId('hollow_body_hold')).hollowArc, isTrue);
      // Bench / dambıl incline varyasyonları gövde eğimi almaz.
      expect(
        FormKinematics.of(byId('incline_dumbbell_press')).bodyPitchDeg,
        0,
      );
    });
  });

  group('Çizim geometrisi parametreleri uygular', () {
    final gStd = ExerciseFormPreview.geometry(standard);

    test('Wide Push-up: ön açıda el aralığı 1.6×, dirsekler daha dışta', () {
      final g = ExerciseFormPreview.geometry(wide);
      expect(
        g.frontHandHalfWidth / gStd.frontHandHalfWidth,
        closeTo(1.6, 1e-6),
      );
      expect(g.frontElbowHalfWidth, greaterThan(gStd.frontElbowHalfWidth));
      // Yan görünüm aynı kalıp (yalnızca ön açı farklılaşır).
      expect(g.bodyAngleTop, closeTo(gStd.bodyAngleTop, 1e-6));
    });

    test('Diamond Push-up: eller orta hatta, dirsekler gövdeye yakın', () {
      final g = ExerciseFormPreview.geometry(diamond);
      expect(g.frontHandHalfWidth, lessThan(0.05));
      expect(g.frontHandHalfWidth, lessThan(gStd.frontHandHalfWidth * 0.5));
      expect(
        g.frontElbowHalfWidth,
        lessThan(gStd.frontElbowHalfWidth - 0.03),
      );
    });

    test('Decline Push-up: gövde 22° ayaklar yukarı, platform ayakta', () {
      final g = ExerciseFormPreview.geometry(decline);
      expect(g.bodyAngleTop - gStd.bodyAngleTop, closeTo(-22, 1e-6));
      expect(g.bodyAngleBottom - gStd.bodyAngleBottom, closeTo(-22, 1e-6));
      expect(g.platform, FormPlatform.feet);
    });

    test('Incline Push-up: gövde 22° baş yukarı, platform elde', () {
      final g = ExerciseFormPreview.geometry(incline);
      expect(g.bodyAngleTop - gStd.bodyAngleTop, closeTo(22, 1e-6));
      expect(g.platform, FormPlatform.hands);
    });

    test('Pike Push-up ters-V 65°; Handstand Push-up dikey 90°', () {
      final gp = ExerciseFormPreview.geometry(pike);
      expect(gp.torsoAxis, closeTo(65, 1e-6));
      expect(gp.hipFlexion, greaterThan(90)); // kalça yukarıda, V formu
      final gh = ExerciseFormPreview.geometry(byId('handstand_push_up'));
      expect(gh.torsoAxis, closeTo(90, 1e-6));
      // Standart şınav yatay plank.
      expect(gStd.torsoAxis, lessThan(25));
    });

    test('Pseudo Planche: omuz el bileğinin belirgin önünde', () {
      final g = ExerciseFormPreview.geometry(byId('pseudo_planche_push_up'));
      expect(g.leanOffset, closeTo(FormKinematics.kPlancheLean, 1e-6));
      expect(g.leanOffset, greaterThan(gStd.leanOffset * 1.8));
    });

    test('Archer: çalışan kol bükülü, destek kolu düz', () {
      for (final e in [byId('archer_pull_up'), _named('Archer Push-up')]) {
        final g = ExerciseFormPreview.geometry(e);
        final (working, support) = g.frontElbowInner;
        expect(support, greaterThan(105), reason: e.name);
        expect(support - working, greaterThan(45), reason: e.name);
      }
      final g = ExerciseFormPreview.geometry(byId('archer_pull_up'));
      expect(g.frontElbowInner.$2, greaterThan(155));
    });

    test('Bulgarian / Single-Leg: destek bacağı düz, çalışan bacak bükülü',
        () {
      for (final e in [
        byId('bulgarian_split_squat'),
        _named('Single-Leg Glute Bridge'),
      ]) {
        final (working, support) = ExerciseFormPreview.geometry(
          e,
        ).frontKneeInner;
        expect(support, greaterThan(170), reason: e.name);
        expect(working, lessThan(120), reason: e.name);
      }
    });

    test('L-Sit Pull-up / Hanging Leg Raise: bacaklar kalçadan ~90° önde', () {
      for (final e in [
        _named('L-Sit Pull-up'),
        byId('hanging_leg_raise'),
        byId('l_sit_hold'),
      ]) {
        expect(
          ExerciseFormPreview.geometry(e).hipFlexion,
          closeTo(90, 1.0),
          reason: e.name,
        );
      }
      expect(
        ExerciseFormPreview.geometry(byId('standard_pull_up')).hipFlexion,
        lessThan(20),
      );
    });

    test('Sumo Squat: ayak aralığı ~1.6×', () {
      final gs = ExerciseFormPreview.geometry(byId('standard_squat'));
      final g = ExerciseFormPreview.geometry(_named('Sumo Squat'));
      expect(
        g.frontStanceHalfWidth / gs.frontStanceHalfWidth,
        greaterThan(1.5),
      );
    });

    test('ad tabanlı varyasyonlarda anatomi korunur', () {
      final names = [
        'Sumo Squat',
        'L-Sit Pull-up',
        'Elevated Pike Push-up',
        'Archer Push-up',
        'Typewriter Pull-up',
        'Single-Leg Glute Bridge',
        'Planche Lean',
        'Close-Grip Push-up',
        'Incline Diamond Push-up',
        'Decline Wide Push-up',
      ];
      final violations = [
        for (final n in names)
          ...ExerciseFormPreview.anatomyViolations(_named(n)),
      ];
      expect(violations, isEmpty, reason: violations.take(10).join(' | '));
    });
  });

  group('Biyomekanik Form Farkı ipucu', () {
    test('her katalog hareketinin tek cümlelik ipucu var', () {
      for (final e in catalog) {
        final cue = ExerciseFormPreview.formCueFor(e);
        expect(cue.trim(), isNotEmpty, reason: e.id);
        expect(cue.length, lessThan(160), reason: e.id);
        expect('.'.allMatches(cue.replaceAll(RegExp(r'\d\.\d'), '')).length,
            lessThanOrEqualTo(1),
            reason: e.id);
      }
    });

    test('dört varyasyonun ipucu birbirinden farklı', () {
      final cues = {
        for (final e in [wide, diamond, decline, pike])
          ExerciseFormPreview.formCueFor(e),
      };
      expect(cues, hasLength(4));
      expect(
        ExerciseFormPreview.formCueFor(wide),
        contains('omuz genişliğinin ~1.5× dışına'),
      );
    });

    test('katalog dışı adlar özelliğinden ipucu alır', () {
      expect(
        ExerciseFormPreview.formCueFor(_named('Sumo Squat')),
        contains('1.6×'),
      );
      expect(
        ExerciseFormPreview.formCueFor(_named('Archer Push-up')),
        contains('destek kolu'),
      );
    });

    testWidgets('ipucu kartta oynatma kontrollerinin üstünde', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: ExerciseFormPreview(exercise: wide),
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 400));
      final cue = find.byKey(const ValueKey('form-cue'));
      expect(cue, findsOneWidget);
      final controls = find.text('1 · Başlangıç');
      expect(controls, findsOneWidget);
      expect(
        tester.getTopLeft(cue).dy,
        lessThan(tester.getTopLeft(controls).dy),
      );
      await tester.pumpWidget(const SizedBox());
    });
  });
}
