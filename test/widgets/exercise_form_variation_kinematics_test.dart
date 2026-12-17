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
    test(
      'Wide / Diamond / Decline / Pike birbirinden farklı parametre üretir',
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
        expect(dc.bodyPitchDeg, -FormKinematics.kDeclinePitchDeg);
        expect(dc.platform, FormPlatform.feet);

        final ic = FormKinematics.of(incline);
        expect(ic.bodyPitchDeg, 22);
        expect(ic.platform, FormPlatform.hands);

        expect(FormKinematics.of(pike).bodyAxisDeg, 65);
        expect(FormKinematics.of(byId('handstand_push_up')).bodyAxisDeg, 90);
      },
    );

    test('ad tabanlı varyasyonlar (sumo, close-grip, archer, L-sit …)', () {
      final sumo = FormKinematics.of(_named('Sumo Squat'));
      expect(sumo.stanceWidthScale, 1.6);
      expect(sumo.kneeFlareScale, greaterThan(1));
      expect(sumo.gripWidthScale, 1.0);

      expect(
        FormKinematics.of(_named('Close-Grip Push-up')).isNarrowGrip,
        isTrue,
      );
      expect(FormKinematics.of(_named('Wide Pull-up')).gripWidthScale, 1.6);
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
      expect(FormKinematics.of(byId('hanging_leg_raise')).hipFlexionDeg, 90);
      expect(FormKinematics.of(byId('hollow_body_hold')).hollowArc, isTrue);
      // Bench / dambıl incline varyasyonları gövde eğimi almaz.
      expect(FormKinematics.of(byId('incline_dumbbell_press')).bodyPitchDeg, 0);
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
      expect(g.frontElbowHalfWidth, lessThan(gStd.frontElbowHalfWidth - 0.03));
    });

    test('Decline Push-up: dipte gövde ~20° baş aşağı, platform ayakta', () {
      final g = ExerciseFormPreview.geometry(decline);
      expect(g.bodyAngleBottom, closeTo(-20, 0.5));
      expect(g.bodyAngleTop, lessThan(gStd.bodyAngleTop));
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

    test('Bulgarian / Single-Leg: destek bacağı düz, çalışan bacak bükülü', () {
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

    test('Wall Sit: "wall sit" içindeki "l sit" L-Sit sayılmaz', () {
      final wallSit = byId('wall_sit');
      final k = FormKinematics.of(wallSit);
      expect(k.hipFlexionDeg, isNull);
      expect(k.isStandard, isTrue);
      final cue = ExerciseFormPreview.formCueFor(wallSit);
      expect(cue, contains('quadriseps'));
      expect(cue, isNot(contains('kalça fleksörleri')));
      // Katalog dışı adla da L-Sit tutuşuna düşmez.
      expect(
        ExerciseFormPreview.describe(_named('Wall Sit Hold')).movement,
        'wallSit',
      );
      expect(
        ExerciseFormPreview.describe(_named('L-Sit Hold')).movement,
        'lSit',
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

  group('Anatomik / görsel düzeltmeler', () {
    test('Pike: eller zeminde omuz genişliğinde, dipte baş ellerin önünde', () {
      for (final t in const [0.0, 1.0]) {
        final p = ExerciseFormPreview.probe(pike, t: t);
        expect(p.sideWrist.dy, closeTo(p.floorY - 0.01, 0.02));
        for (final w in p.frontWrists) {
          expect((w.dx - 0.5).abs(), closeTo(0.14, 0.01));
        }
      }
      final top = ExerciseFormPreview.probe(pike, t: 0);
      final bottom = ExerciseFormPreview.probe(pike, t: 1);
      // Başlangıçta kollar gergin, bitişte dirsekler bükülü.
      expect(top.frontElbowInner.$1, greaterThan(150));
      expect(bottom.frontElbowInner.$1, lessThan(120));
      // Tripod: baş ellerin hafif önünde ve zeminin üstünde.
      expect(bottom.sideHead.dx, greaterThan(bottom.sideWrist.dx));
      expect(bottom.sideHead.dx - bottom.sideWrist.dx, lessThan(0.08));
      expect(bottom.sideHead.dy, lessThan(bottom.floorY));
    });

    test('Decline Push-up: eller ve baş zeminin altına inmez', () {
      for (final t in const [0.0, 0.5, 1.0]) {
        final p = ExerciseFormPreview.probe(decline, t: t);
        expect(p.sideWrist.dy, lessThanOrEqualTo(p.floorY));
        expect(p.sideHead.dy + 0.05, lessThanOrEqualTo(p.floorY), reason: '$t');
        for (final w in p.frontWrists) {
          expect(w.dy, lessThanOrEqualTo(p.floorY), reason: '$t');
        }
        // Ayaklar platformda (zeminden belirgin yukarıda).
        expect(p.sideNearAnkle.dy, lessThan(p.floorY - 0.1));
      }
    });

    test('Archer / Lunge iki tarafı sırayla çalıştırır', () {
      final archer = byId('archer_pull_up');
      final right = ExerciseFormPreview.probe(archer);
      final left = ExerciseFormPreview.probe(archer, mirrored: true);
      expect(right.alternates, isTrue);
      // Sporcu kameraya bakar: indeks 1 (ekran solu) sporcunun sağ kolu.
      // 1. yarı: sağ kol bükülü çeker, sol düz; 2. yarı tersi.
      expect(right.frontElbowInner.$2, lessThan(right.frontElbowInner.$1));
      expect(left.frontElbowInner.$1, lessThan(left.frontElbowInner.$2));
      expect(left.frontElbowInner.$1, closeTo(right.frontElbowInner.$2, 1));
      expect(right.frontTorsoX, lessThan(0.5)); // gövde sağ kola kayar
      expect(left.frontTorsoX - 0.5, closeTo(-(right.frontTorsoX - 0.5), 1e-6));

      final lunge = byId('lunge');
      final a = ExerciseFormPreview.probe(lunge);
      final b = ExerciseFormPreview.probe(lunge, mirrored: true);
      expect(a.alternates, isTrue);
      expect(a.sideNearAnkle.dx, greaterThan(a.sideFarAnkle.dx)); // yakın önde
      expect(b.sideFarAnkle.dx, greaterThan(b.sideNearAnkle.dx)); // uzak önde
      expect(
        ExerciseFormPreview.probe(byId('standard_pull_up')).alternates,
        isFalse,
      );
    });

    test('One Arm Pull-up: tek el bar ortasında, diğer kol serbest', () {
      final e = byId('one_arm_pull_up');
      expect(e.level, ExerciseLevel.advanced);
      for (final t in const [0.0, 1.0]) {
        final p = ExerciseFormPreview.probe(e, t: t);
        final bar = p.barTop!;
        expect((p.sideWrist - bar).distance, lessThan(0.01));
        // Serbest el bardan belirgin aşağıda.
        expect(p.sideFarWrist.dy - bar.dy, greaterThan(0.15));
        final (work, free) = (p.frontWrists[0], p.frontWrists[1]);
        expect((work.dx - 0.5).abs(), lessThan(0.03));
        expect(work.dy, closeTo(bar.dy, 0.01));
        expect(free.dy - bar.dy, greaterThan(0.15));
        expect(p.gripLabel, 'Tek El · Nötr/Üstten');
      }
    });

    test(
      'Towel Dead Hang: havlu çizilir, eller bardan aşağıda; doğru ipucu',
      () {
        final e = byId('towel_dead_hang');
        final p = ExerciseFormPreview.probe(e);
        expect(p.towel, isTrue);
        expect(p.sideWrist.dy - p.barTop!.dy, greaterThan(0.1));
        expect(
          ExerciseFormPreview.formCueFor(e),
          'Bar yerine havludan tutunmak kavrama ve önkol (flexor) kaslarına '
          'binen izometrik yükü maksimize eder.',
        );
      },
    );

    test('Decline Bench: sehpa baş aşağı ~20°, bar dikey iner', () {
      final e = byId('decline_bench_press');
      final top = ExerciseFormPreview.probe(e, t: 0);
      final bottom = ExerciseFormPreview.probe(e, t: 1);
      // Sehpa ayak (sol, yukarı) → baş (sağ, aşağı) yönünde 20° iner.
      expect(top.benchTiltDeg, closeTo(20, 0.5));
      expect(bottom.sideHead.dy, greaterThan(bottom.sideHip.dy));
      expect(bottom.sideWrist.dx, closeTo(top.sideWrist.dx, 1e-6));
      expect(bottom.sideWrist.dy, greaterThan(top.sideWrist.dy + 0.1));
      // Alt göğüs: bar omuzla kalça arasında.
      expect(bottom.sideWrist.dx, lessThan(bottom.sideShoulder.dx));
      expect(bottom.sideWrist.dx, greaterThan(bottom.sideHip.dx));
    });

    test('Rear Delt Fly: gövde ~45° öne eğik, kollar yanlara açılır', () {
      final e = byId('rear_delt_fly');
      final top = ExerciseFormPreview.probe(e, t: 0);
      final end = ExerciseFormPreview.probe(e, t: 1);
      expect(end.sideTorsoFromVerticalDeg, closeTo(45, 1));
      // Bitişte eller omuz hizasında yanlara açık (yukarı-geri değil).
      for (final w in end.frontWrists) {
        expect((w.dx - 0.5).abs(), greaterThan(0.3));
      }
      expect(top.frontWrists.first.dy, greaterThan(end.frontWrists.first.dy));
      expect(end.frontElbowInner.$1, closeTo(165, 1));
    });

    test('Side Plank ve Hammer Curl rozet / ipucu', () {
      expect(
        ExerciseFormPreview.probe(byId('hammer_curl')).gripLabel,
        'Omuz Genişliği · Nötr',
      );
      expect(
        ExerciseFormPreview.formCueFor(byId('hammer_curl')),
        contains('çekiç'),
      );
    });

    testWidgets('Side Plank ve Hammer kartı hatasız çizilir', (tester) async {
      for (final id in ['side_plank', 'hammer_curl', 'towel_dead_hang']) {
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(
                child: ExerciseFormPreview(
                  key: ValueKey(id),
                  exercise: byId(id),
                ),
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
  });

  group('Biyomekanik Form Farkı ipucu', () {
    test('her katalog hareketinin tek cümlelik ipucu var', () {
      for (final e in catalog) {
        final cue = ExerciseFormPreview.formCueFor(e);
        expect(cue.trim(), isNotEmpty, reason: e.id);
        expect(cue.length, lessThan(160), reason: e.id);
        expect(
          '.'.allMatches(cue.replaceAll(RegExp(r'\d\.\d'), '')).length,
          lessThanOrEqualTo(1),
          reason: e.id,
        );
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

  group('Makine / sehpa hareketleri ve yürüyen hamle', () {
    test('Incline Dumbbell Curl: 45° sehpada oturur, kollar gövdeye yakın', () {
      final e = byId('incline_dumbbell_curl');
      final start = ExerciseFormPreview.probe(e, t: 0);
      final end = ExerciseFormPreview.probe(e, t: 1);
      expect(start.sideTorsoFromVerticalDeg, closeTo(45, 1));
      // Başlangıçta kol omuzdan dikey aşağı düz; bitişte dambıl omuz hizası.
      expect(start.sideWrist.dy - start.sideShoulder.dy, greaterThan(0.29));
      expect(
        (start.sideWrist.dx - start.sideShoulder.dx).abs(),
        lessThan(0.03),
      );
      expect((end.sideWrist.dy - end.sideShoulder.dy).abs(), lessThan(0.06));
      // Ön açıda eller omuz altında, yanlara açılmaz.
      for (final p in [start, end]) {
        for (final w in p.frontWrists) {
          expect((w.dx - 0.5).abs(), lessThan(0.13));
        }
      }
    });

    test(
      'Back Squat: eller barda simetrik ve çömelme boyunca omuz hattında',
      () {
        final e = byId('back_squat');
        for (final t in const [0.0, 0.5, 1.0]) {
          final p = ExerciseFormPreview.probe(e, t: t);
          final (l, r) = (p.frontWrists[0], p.frontWrists[1]);
          expect(l.dx - 0.5, closeTo(-(r.dx - 0.5), 1e-9), reason: '$t');
          expect(l.dy, closeTo(r.dy, 1e-9), reason: '$t');
          expect(
            (l.dy - p.sideShoulder.dy).abs(),
            lessThan(0.05),
            reason: '$t',
          );
        }
      },
    );

    test(
      'Lying Leg Curl: diz sabit menteşe, alt bacak ~90° yukarı bükülür',
      () {
        final e = byId('lying_leg_curl');
        for (final t in const [0.0, 0.25, 0.5, 0.75, 1.0]) {
          final p = ExerciseFormPreview.probe(e, t: t);
          final knee = p.sideHip - const Offset(0.23, 0);
          expect(
            (p.sideNearAnkle - knee).distance,
            closeTo(0.22, 1e-3),
            reason: '$t',
          );
          expect(p.sideNearAnkle.dy, lessThanOrEqualTo(knee.dy + 1e-9));
        }
        final end = ExerciseFormPreview.probe(e, t: 1);
        expect(end.sideNearAnkle.dx, closeTo(end.sideHip.dx - 0.23, 1e-3));
        expect(
          ExerciseFormPreview.formCueFor(e),
          'Diz eklemi sabit eksen görevi görür; uyluk sehpada sabitken '
          'topuklar kalçaya çekilerek hamstring izole edilir.',
        );
      },
    );

    test('Leg Extension: diz pivotta sabit, ~90° → tam uzanma', () {
      final e = byId('leg_extension');
      for (final t in const [0.0, 0.5, 1.0]) {
        final p = ExerciseFormPreview.probe(e, t: t);
        final knee = p.sideHip + const Offset(0.23, 0);
        expect(
          (p.sideNearAnkle - knee).distance,
          closeTo(0.22, 1e-3),
          reason: '$t',
        );
      }
      final start = ExerciseFormPreview.probe(e, t: 0);
      final end = ExerciseFormPreview.probe(e, t: 1);
      expect(start.sideNearAnkle.dx, closeTo(start.sideHip.dx + 0.23, 1e-3));
      expect(end.sideNearAnkle.dx - end.sideHip.dx, greaterThan(0.44));
      expect(
        ExerciseFormPreview.formCueFor(e),
        'Kalça sabitken yalnızca diz eklemi açılır; quadriceps kası tek '
        'eklemde izole olarak yüklenir.',
      );
    });

    test('Walking Lunge: sağ / sol bacak sırayla önde; doğru ipucu', () {
      final e = byId('walking_lunge');
      final right = ExerciseFormPreview.probe(e);
      final left = ExerciseFormPreview.probe(e, mirrored: true);
      expect(right.alternates, isTrue);
      expect(right.sideNearAnkle.dx, greaterThan(right.sideFarAnkle.dx));
      expect(left.sideFarAnkle.dx, greaterThan(left.sideNearAnkle.dx));
      expect(
        ExerciseFormPreview.formCueFor(e),
        'Her adımda öndeki ve arkadaki bacak yer değiştirir; dinamik '
        'tek-bacak denge ve kalça/quadriceps gücü birlikte çalışır.',
      );
    });

    testWidgets('beş kart Ön / Yan açıda hatasız oynar', (tester) async {
      for (final id in [
        'incline_dumbbell_curl',
        'back_squat',
        'lying_leg_curl',
        'leg_extension',
        'walking_lunge',
      ]) {
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(
                child: ExerciseFormPreview(
                  key: ValueKey(id),
                  exercise: byId(id),
                ),
              ),
            ),
          ),
        );
        // Yürüyen hamlede geri dönüş (adım) yarısı ve taraf değişimi.
        for (var i = 0; i < 12; i++) {
          await tester.pump(const Duration(milliseconds: 250));
        }
        for (final view in ['Ön', 'Yan']) {
          await tester.tap(find.text(view));
          await tester.pump(const Duration(milliseconds: 300));
        }
        expect(tester.takeException(), isNull, reason: id);
      }
      await tester.pumpWidget(const SizedBox());
    });
  });
}
