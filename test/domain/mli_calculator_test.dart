// test/domain/mli_calculator_test.dart
//
// Birleşik MLI formülü ("Biyomekanik Yük ve Toparlanma Modeli", bölüm 2):
//   MLI_set = 10 × ((W_ext + α_BW × BW) / BW) × Lf × N_eq^0.70 × e^(−0.14 × max(0, RIR))

import 'dart:math' as math;

import 'package:calisthenics_app/domain/enums/exercise_type.dart';
import 'package:calisthenics_app/domain/enums/muscle_compartment.dart';
import 'package:calisthenics_app/domain/models/exercise_database.dart';
import 'package:calisthenics_app/domain/models/mli_models.dart';
import 'package:calisthenics_app/domain/services/mli_calculator.dart';
import 'package:flutter_test/flutter_test.dart';

Exercise _bench({double lf = 1.2, double? alpha}) => Exercise(
      name: 'Bench Press',
      leverageFactor: lf,
      bodyWeightRatio: alpha,
      type: ExerciseType.bodybuilding,
      compartments: const {
        MuscleCompartment.midChest: 0.5,
        MuscleCompartment.triceps: 0.3,
        MuscleCompartment.anteriorDeltoid: 0.2,
      },
    );

double _expected({
  required double lf,
  required double alpha,
  required double ext,
  required double nEq,
  double bw = 75,
  double rir = 2,
}) =>
    10 *
    ((ext + alpha * bw) / bw) *
    lf *
    math.pow(nEq, 0.70) *
    math.exp(-0.14 * math.max(0, rir));

void main() {
  group('RIR şiddet çarpanı', () {
    test('rapordaki Helms–Zourdos değerleri', () {
      const expected = [1.000, 0.869, 0.756, 0.657, 0.571, 0.497];
      for (var rir = 0; rir < expected.length; rir++) {
        expect(
          rirIntensityFactor(rir.toDouble()),
          closeTo(expected[rir], 0.0005),
          reason: 'RIR $rir',
        );
      }
    });

    test('negatif RIR tükeniş (1.0) sayılır', () {
      expect(rirIntensityFactor(-2), 1.0);
    });
  });

  group('Exercise modeli', () {
    test('bodyWeightRatio varsayılanı türe göre', () {
      expect(_bench().bodyWeightRatio, 0.0);
      expect(
        Exercise(
          name: 'BW',
          leverageFactor: 1,
          compartments: const {MuscleCompartment.core: 1.0},
        ).bodyWeightRatio,
        1.0,
      );
    });

    test('difficulty, leverageFactor için geriye dönük addır', () {
      final e = _bench(lf: 1.15);
      expect(e.difficulty, e.leverageFactor);
    });
  });

  group('dinamik set', () {
    final pushUp = exerciseCatalog['standard_push_up']!;

    test('vücut ağırlığı hareketi: α_BW = 1, W_ext = 0', () {
      final mli = calculateSetMli(
        exercise: pushUp,
        set: const WorkoutSet(reps: 15, rir: 2, bodyWeightKg: 75),
      );
      expect(
        mli,
        closeTo(_expected(lf: 0.69, alpha: 1, ext: 0, nEq: 15), 1e-9),
      );
      expect(mli, closeTo(34.71, 0.005)); // rapordaki tablo değeri
    });

    test('kalistenikte ek yük (yelek) W_ext olarak eklenir', () {
      final mli = calculateSetMli(
        exercise: pushUp,
        set: const WorkoutSet(
          reps: 10,
          rir: 2,
          extraWeightKg: 20,
          bodyWeightKg: 80,
        ),
      );
      expect(
        mli,
        closeTo(
          _expected(lf: 0.69, alpha: 1, ext: 20, nEq: 10, bw: 80),
          1e-9,
        ),
      );
    });

    test('vücut geliştirme: W_ext = loadKg, izolasyonda α_BW = 0', () {
      final mli = calculateSetMli(
        exercise: _bench(),
        set: const WorkoutSet(reps: 8, rir: 2, loadKg: 60, bodyWeightKg: 80),
      );
      expect(
        mli,
        closeTo(_expected(lf: 1.2, alpha: 0, ext: 60, nEq: 8, bw: 80), 1e-9),
      );
    });

    test('loadKg varken extraWeightKg ikinci kez eklenmez', () {
      final a = calculateSetMli(
        exercise: _bench(),
        set: const WorkoutSet(reps: 8, rir: 2, loadKg: 60, bodyWeightKg: 80),
      );
      final b = calculateSetMli(
        exercise: _bench(),
        set: const WorkoutSet(
          reps: 8,
          rir: 2,
          loadKg: 60,
          bodyWeightKg: 80,
          extraWeightKg: 20,
        ),
      );
      expect(a, b);
    });

    test('vücut ağırlığı yoksa / geçersizse 70 kg kullanılır', () {
      expect(kDefaultBodyWeightKg, 70.0);
      for (final bw in <double?>[null, 0, -5]) {
        final mli = calculateSetMli(
          exercise: _bench(lf: 1.0),
          set: WorkoutSet(reps: 10, rir: 0, loadKg: 75, bodyWeightKg: bw),
        );
        expect(
          mli,
          closeTo(
            _expected(lf: 1.0, alpha: 0, ext: 75, nEq: 10, rir: 0, bw: 70),
            1e-9,
          ),
          reason: '$bw',
        );
      }
    });

    test('α_BW = 0 ve dış yük yoksa MLI 0', () {
      for (final load in <double?>[null, 0, -10]) {
        final mli = calculateSetMli(
          exercise: _bench(),
          set: WorkoutSet(reps: 10, rir: 2, loadKg: load, bodyWeightKg: 80),
        );
        expect(mli, 0.0, reason: '$load');
      }
    });

    test('0.70 üssü: tekrar iki katına çıkınca yük 2^0.7 katına çıkar', () {
      final a = calculateSetMli(
        exercise: pushUp,
        set: const WorkoutSet(reps: 10, rir: 2),
      );
      final b = calculateSetMli(
        exercise: pushUp,
        set: const WorkoutSet(reps: 20, rir: 2),
      );
      expect(b / a, closeTo(math.pow(2, 0.7), 1e-9));
    });
  });

  group('izometrik set', () {
    test('N_eq = süre / isoRefSec (Plank κ_iso = 4.0)', () {
      final plank = exerciseCatalog['plank']!;
      expect(plank.isIsometric, isTrue);
      expect(plank.isoRefSec, 4.0);
      final mli = calculateSetMli(
        exercise: plank,
        set: const WorkoutSet(reps: 0, rir: 0, durationInSeconds: 60),
      );
      expect(equivalentReps(exercise: plank, set: const WorkoutSet(
        reps: 0,
        rir: 0,
        durationInSeconds: 60,
      )), 15.0);
      // Süreli setlerde `rir` tükenişe kalan saniyedir: 0 sn → RIR 0.
      expect(
        mli,
        closeTo(_expected(lf: 0.65, alpha: 1, ext: 0, nEq: 15, rir: 0), 1e-9),
      );
    });

    test('isoRefSec yoksa 3.5 sn kullanılır', () {
      final hold = Exercise(
        name: 'Hold',
        leverageFactor: 1.0,
        isIsometric: true,
        compartments: const {MuscleCompartment.core: 1.0},
      );
      expect(
        equivalentReps(
          exercise: hold,
          set: const WorkoutSet(reps: 0, rir: 0, durationInSeconds: 35),
        ),
        closeTo(10, 1e-9),
      );
    });

    test('tükenişe kalan saniye RIR ölçeğine normalize edilir', () {
      WorkoutSet s(int sir) =>
          WorkoutSet(reps: 0, rir: sir, durationInSeconds: 30);
      expect(effectiveRir(s(0)), 0);
      expect(effectiveRir(s(3)), 2);
      expect(effectiveRir(s(5)), 3);
      expect(effectiveRir(s(10)), 4);
      expect(effectiveRir(const WorkoutSet(reps: 8, rir: 3)), 3);
    });
  });

  group('kompartıman yükleri', () {
    final pushUp = exerciseCatalog['standard_push_up']!;
    const set = WorkoutSet(reps: 10, rir: 2);

    test('kompartıman yükü = setMli × ağırlık, toplamı setMli', () {
      final setMli = calculateSetMli(exercise: pushUp, set: set);
      final load = calculateCompartmentLoad(exercise: pushUp, set: set);
      expect(load[MuscleCompartment.midChest], closeTo(setMli * 0.38, 1e-9));
      final sum = load.values.fold<double>(0, (a, b) => a + b);
      expect(sum, closeTo(setMli, 1e-9));
    });

    test('eski bölge görünümü aynı toplamı verir', () {
      final setMli = calculateSetMli(exercise: pushUp, set: set);
      final legacy = calculateMuscleLoad(exercise: pushUp, set: set);
      expect(legacy.keys.toSet(), {'chest', 'arms', 'shoulders', 'core'});
      // Göğüs = üst 0.14 + orta 0.38 + alt 0.10
      expect(legacy['chest'], closeTo(setMli * 0.62, 1e-9));
      final sum = legacy.values.fold<double>(0, (a, b) => a + b);
      expect(sum, closeTo(setMli, 1e-9));
    });

    test('antrenman toplamları iki görünümde aynıdır', () {
      final entries = [
        ExerciseWorkoutEntry(exercise: pushUp, sets: const [set, set]),
        ExerciseWorkoutEntry(
          exercise: exerciseCatalog['standard_pull_up']!,
          sets: const [WorkoutSet(reps: 6, rir: 1)],
        ),
      ];
      final compartments = calculateWorkoutCompartmentLoad(entries);
      final legacy = calculateWorkoutLoad(entries);
      final a = compartments.values.fold<double>(0, (x, y) => x + y);
      final b = legacy.values.fold<double>(0, (x, y) => x + y);
      expect(a, closeTo(b, 1e-9));
    });
  });
}
