// test/widgets/exercise_form_preview_mapping_test.dart
//
// Form önizlemesinin 80 hareketlik katalogdaki her hareketi doğru
// biyomekanik kalıba, varyanta ve varsayılan kamera açısına eşlediğini;
// hiçbir hareketin yedek (fallback) eşlemeye düşmediğini ve izometrik
// tutuşların sabit form olarak çizildiğini doğrular.

import 'package:calisthenics_app/data/repositories/fake_exercise_repository.dart';
import 'package:calisthenics_app/domain/enums/difficulty_level.dart';
import 'package:calisthenics_app/domain/enums/exercise_level.dart';
import 'package:calisthenics_app/domain/models/exercise.dart';
import 'package:calisthenics_app/presentation/widgets/ui/exercise_form_preview.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// id → (kalıp, varyant, varsayılan açı). Her satır tek tek denetlendi.
const Map<String, (String, String, String)> _expected = {
  // ---- Kalistenik (40)
  'incline_push_up': ('Yatay İtiş', 'inclinePushUp', 'Yan'),
  'knee_push_up': ('Yatay İtiş', 'kneePushUp', 'Yan'),
  'standard_push_up': ('Yatay İtiş', 'pushUp', 'Yan'),
  'wide_push_up': ('Yatay İtiş', 'pushUp', 'Ön'),
  'diamond_push_up': ('Yatay İtiş', 'pushUp', 'Ön'),
  'decline_push_up': ('Yatay İtiş', 'declinePushUp', 'Yan'),
  'pike_push_up': ('Dikey İtiş', 'pikePushUp', 'Yan'),
  'dips_parallel_bar': ('Dips', 'dip', 'Yan'),
  'pseudo_planche_push_up': ('Yatay İtiş', 'pseudoPlanchePushUp', 'Yan'),
  'handstand_push_up': ('Dikey İtiş', 'handstandPushUp', 'Yan'),
  '90_degree_push_up': ('Yatay İtiş', 'pseudoPlanchePushUp', 'Yan'),
  'australian_row': ('Yatay Çekiş', 'australianRow', 'Yan'),
  'chin_up_hold_top': ('İzometrik', 'pullUpHold', 'Ön'),
  'pull_up_hold_top': ('İzometrik', 'pullUpHold', 'Ön'),
  'standard_pull_up': ('Dikey Çekiş', 'pullUp', 'Ön'),
  'chin_up': ('Dikey Çekiş', 'pullUp', 'Ön'),
  'wide_grip_pull_up': ('Dikey Çekiş', 'pullUp', 'Ön'),
  'archer_pull_up': ('Dikey Çekiş', 'pullUp', 'Ön'),
  'tuck_front_lever': ('İzometrik', 'tuckFrontLever', 'Yan'),
  'front_lever_raise': ('Dikey Çekiş', 'frontLeverRaise', 'Yan'),
  'muscle_up': ('Dikey Çekiş', 'muscleUp', 'Yan'),
  'one_arm_pull_up': ('Dikey Çekiş', 'pullUp', 'Ön'),
  'wall_sit': ('İzometrik', 'wallSit', 'Yan'),
  'glute_bridge': ('Kalça Menteşesi', 'gluteBridge', 'Yan'),
  'calf_raise': ('Çömelme', 'calfRaise', 'Yan'),
  'standard_squat': ('Çömelme', 'squat', 'Yan'),
  'lunge': ('Çömelme', 'lunge', 'Yan'),
  'bulgarian_split_squat': ('Çömelme', 'bulgarianSplitSquat', 'Yan'),
  'box_jump': ('Çömelme', 'boxJump', 'Yan'),
  'nordic_curl': ('Kalça Menteşesi', 'nordicCurl', 'Yan'),
  'shrimp_squat': ('Çömelme', 'shrimpSquat', 'Yan'),
  'pistol_squat': ('Çömelme', 'pistolSquat', 'Yan'),
  'plank': ('İzometrik', 'plank', 'Yan'),
  'side_plank': ('İzometrik', 'sidePlank', 'Yan'),
  'hollow_body_hold': ('İzometrik', 'hollowHold', 'Yan'),
  'support_hold_parallel_bar': ('İzometrik', 'supportHold', 'Yan'),
  'l_sit_hold': ('İzometrik', 'lSit', 'Yan'),
  'tuck_planche': ('İzometrik', 'tuckPlanche', 'Yan'),
  'towel_dead_hang': ('İzometrik', 'deadHang', 'Yan'),
  'arch_body_hold': ('İzometrik', 'archHold', 'Yan'),
  // ---- Vücut geliştirme (40)
  'barbell_bench_press': ('Yatay İtiş', 'benchPress', 'Yan'),
  'incline_dumbbell_press': ('Yatay İtiş', 'inclineBenchPress', 'Yan'),
  'decline_bench_press': ('Yatay İtiş', 'benchPress', 'Yan'),
  'high_to_low_cable_fly': ('Yatay İtiş', 'flyHighToLow', 'Ön'),
  'low_to_high_cable_fly': ('Yatay İtiş', 'flyLowToHigh', 'Ön'),
  'machine_chest_press': ('Yatay İtiş', 'machineChestPress', 'Yan'),
  'overhead_press': ('Dikey İtiş', 'overheadPress', 'Yan'),
  'seated_dumbbell_shoulder_press': ('Dikey İtiş', 'dbShoulderPress', 'Yan'),
  'lateral_raise': ('Dikey İtiş', 'lateralRaise', 'Ön'),
  'rear_delt_fly': ('Yatay Çekiş', 'rearFly', 'Ön'),
  'face_pull': ('Yatay Çekiş', 'facePull', 'Ön'),
  'upright_row': ('Dikey Çekiş', 'uprightRow', 'Yan'),
  'deadlift': ('Kalça Menteşesi', 'deadlift', 'Yan'),
  'barbell_row': ('Yatay Çekiş', 'bentRow', 'Yan'),
  'lat_pulldown': ('Dikey Çekiş', 'latPulldown', 'Ön'),
  'seated_cable_row': ('Yatay Çekiş', 'seatedRow', 'Yan'),
  'single_arm_dumbbell_row': ('Yatay Çekiş', 'dbRow', 'Yan'),
  'barbell_shrug': ('Dikey Çekiş', 'shrug', 'Ön'),
  'back_extension': ('Kalça Menteşesi', 'backExtension', 'Yan'),
  'barbell_curl': ('Kol İzolasyon', 'curl', 'Yan'),
  'hammer_curl': ('Kol İzolasyon', 'dumbbellCurl', 'Yan'),
  'incline_dumbbell_curl': ('Kol İzolasyon', 'dumbbellCurl', 'Yan'),
  'triceps_pushdown': ('Kol İzolasyon', 'pushdown', 'Yan'),
  'skull_crusher': ('Kol İzolasyon', 'skullCrusher', 'Yan'),
  'overhead_triceps_extension': ('Kol İzolasyon', 'overheadExtension', 'Yan'),
  'wrist_curl': ('Kol İzolasyon', 'wristCurl', 'Yan'),
  'back_squat': ('Çömelme', 'backSquat', 'Yan'),
  'front_squat': ('Çömelme', 'frontSquat', 'Yan'),
  'leg_press': ('Çömelme', 'legPress', 'Yan'),
  'romanian_deadlift': ('Kalça Menteşesi', 'romanianDeadlift', 'Yan'),
  'hip_thrust': ('Kalça Menteşesi', 'hipThrust', 'Yan'),
  'lying_leg_curl': ('Kalça Menteşesi', 'legCurl', 'Yan'),
  'leg_extension': ('Çömelme', 'legExtension', 'Yan'),
  'standing_calf_raise': ('Çömelme', 'calfRaise', 'Yan'),
  'seated_calf_raise': ('Çömelme', 'seatedCalfRaise', 'Yan'),
  'walking_lunge': ('Çömelme', 'lunge', 'Yan'),
  'cable_crunch': ('Dinamik Karın', 'cableCrunch', 'Yan'),
  'hanging_leg_raise': ('Dinamik Karın', 'hangingLegRaise', 'Yan'),
  'ab_wheel_rollout': ('Dinamik Karın', 'abWheel', 'Yan'),
  'pallof_press': ('Dinamik Karın', 'pallofPress', 'Ön'),
};

Exercise _named(String id, String name) => Exercise(
  id: id,
  name: name,
  level: ExerciseLevel.beginner,
  difficulty: DifficultyLevel.easy,
  targetMuscleGroups: const [],
  muscleRatings: const {},
  description: '',
);

void main() {
  final catalog = FakeExerciseRepository.catalogExercises;

  test('80 hareketin tamamı katalog tablosundan eşlenir (fallback yok)', () {
    expect(catalog, hasLength(80));
    final unmapped = [
      for (final e in catalog)
        if (!ExerciseFormPreview.describe(e).mappedById) e.id,
    ];
    expect(unmapped, isEmpty);
  });

  test('her hareket beklenen kalıp, varyant ve varsayılan açıya düşer', () {
    expect(_expected.keys.toSet(), catalog.map((e) => e.id).toSet());
    for (final e in catalog) {
      final d = ExerciseFormPreview.describe(e);
      final (category, movement, view) = _expected[e.id]!;
      expect(
        (d.category, d.movement, d.frontByDefault ? 'Ön' : 'Yan'),
        (category, movement, view),
        reason: e.id,
      );
      expect(
        ExerciseFormPreview.patternLabelFor(e),
        startsWith('$category · '),
        reason: e.id,
      );
    }
  });

  test('izometrik tutuşlar sabit form; dinamik hareketler oynar', () {
    final holds = {
      for (final e in catalog)
        if (ExerciseFormPreview.describe(e).isometricHold) e.id,
    };
    expect(holds, {
      'chin_up_hold_top',
      'pull_up_hold_top',
      'tuck_front_lever',
      'wall_sit',
      'plank',
      'side_plank',
      'hollow_body_hold',
      'support_hold_parallel_bar',
      'l_sit_hold',
      'tuck_planche',
      'towel_dead_hang',
      'arch_body_hold',
    });
  });

  test('katalog dışı adlar isimden doğru kalıba eşlenir', () {
    const cases = {
      'Bench Dips': 'dip',
      'Ring Dips': 'dip',
      'Knee Raise': 'hangingLegRaise',
      'Crunch': 'crunch',
      'Bicycle Crunch': 'crunch',
      'Russian Twist': 'crunch',
      'Dragon Flag': 'crunch',
      'Front Raise': 'lateralRaise',
      'Superman': 'archHold',
      'Inverted Row': 'australianRow',
      'Pec Deck Fly': 'flyMid',
      'Dumbbell Fly': 'flyMid',
    };
    cases.forEach((name, movement) {
      final d = ExerciseFormPreview.describe(
        _named(name.toLowerCase().replaceAll(' ', '_'), name),
      );
      expect(d.movement, movement, reason: name);
      expect(d.mappedById, isFalse, reason: name);
    });
    expect(
      ExerciseFormPreview.describe(
        _named('inverted_row', 'Inverted Row'),
      ).frontByDefault,
      isFalse,
    );
  });

  test('80 hareketin t=0, 0.5, 1 karelerinde anatomi korunur', () {
    // Yan ve ön görünümde: kemik boyları sabit, dirsek iç açısı 35°–180°,
    // diz 25°–180°, eklemler ters kırılmaz, itişlerde dirsek omuz üstüne
    // çıkmaz ve eller yüz bölgesine binmez.
    final violations = [
      for (final e in catalog) ...ExerciseFormPreview.anatomyViolations(e),
    ];
    expect(violations, isEmpty, reason: violations.take(20).join(' | '));
  });

  testWidgets('izometrik harekette rozet, dinamikte oynatma kontrolleri', (
    tester,
  ) async {
    Exercise byId(String id) => catalog.firstWhere((e) => e.id == id);
    Future<void> pump(Exercise e) => tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: ExerciseFormPreview(key: ValueKey(e.id), exercise: e),
          ),
        ),
      ),
    );

    await pump(byId('side_plank'));
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('İzometrik Tutuş · Sabit Form'), findsOneWidget);
    expect(find.text('1 · Başlangıç'), findsNothing);
    expect(find.byTooltip('Durdur'), findsNothing);

    await pump(byId('standard_push_up'));
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('İzometrik Tutuş · Sabit Form'), findsNothing);
    expect(find.text('1 · Başlangıç'), findsOneWidget);
    expect(find.text('2 · Bitiş'), findsOneWidget);
    await tester.tap(find.text('Ön'));
    await tester.pump(const Duration(milliseconds: 400));
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const SizedBox());
  });
}
