// test/domain/biomechanical_model_report_test.dart
//
// "Biyomekanik Yük ve Toparlanma Modeli" raporundaki sayısal doğrulama
// örneklerinin, uygulamadaki formül + veri setiyle yeniden üretilmesi.

import 'package:calisthenics_app/domain/data/compartment_thresholds.dart';
import 'package:calisthenics_app/domain/enums/muscle_compartment.dart';
import 'package:calisthenics_app/domain/models/exercise_database.dart';
import 'package:calisthenics_app/domain/models/mli_models.dart';
import 'package:calisthenics_app/domain/services/mli_calculator.dart';
import 'package:calisthenics_app/domain/services/recovery_calculator.dart';
import 'package:flutter_test/flutter_test.dart';

const double _bw = 75;

List<WorkoutSet> _sets(int n, WorkoutSet set) => List.filled(n, set);

Map<MuscleCompartment, double> _session(String id, List<WorkoutSet> sets) =>
    calculateWorkoutCompartmentLoad([
      ExerciseWorkoutEntry(exercise: exerciseCatalog[id]!, sets: sets),
    ]);

void main() {
  group('Rapor doğrulama senaryosu: 75 kg, 3×15 Standard Push-up @ RIR 2', () {
    final load = _session(
      'standard_push_up',
      _sets(3, const WorkoutSet(reps: 15, rir: 2, bodyWeightKg: _bw)),
    );
    final completedAt = DateTime.utc(2026, 1, 1, 18);
    final records = buildCompartmentRecovery(
      compartmentLoad: load,
      completedAt: completedAt,
    );
    final midChest = records[MuscleCompartment.midChest]!;

    test('set MLI ≈ 34.71, Orta Göğüs seans MLI ≈ 39.57', () {
      expect(
        calculateSetMli(
          exercise: exerciseCatalog['standard_push_up']!,
          set: const WorkoutSet(reps: 15, rir: 2, bodyWeightKg: _bw),
        ),
        closeTo(34.71, 0.005),
      );
      expect(load[MuscleCompartment.midChest], closeTo(39.57, 0.005));
    });

    test('Orta Göğüs "Yeterli Çalıştı" (39.57 ≥ MEV 35)', () {
      expect(midChest.sufficientStimulus, isTrue);
    });

    test('F(0) ≈ 0.319, anlık toparlanma ≈ %68.1 (%0 değil)', () {
      expect(midChest.fatigue, closeTo(39.57 / 124, 0.0005));
      expect(midChest.progressAt(completedAt) * 100, closeTo(68.1, 0.05));
    });

    test('tam toparlanma süresi ≈ 19.2 sa (48 sa değil)', () {
      expect(midChest.recoveryHours, closeTo(19.2, 0.06));
      expect(
        midChest.progressAt(
          completedAt.add(Duration(minutes: (midChest.recoveryHours * 60).ceil())),
        ),
        1.0,
      );
    });

    test('concave eğri: t=0 %68.1, τ_req/2 ≈ %90.8, 10–12 sa sonra %90+, '
        't=τ_req %100', () {
      double at(double hours) =>
          midChest.progressAt(
            completedAt.add(Duration(minutes: (hours * 60).round())),
          ) *
          100;
      final tau = midChest.recoveryHours;
      double linear(double hours) =>
          100 * (1 - midChest.fatigue * (1 - hours / tau));

      expect(at(0), closeTo(68.1, 0.05));
      expect(at(tau / 2), closeTo(90.8, 0.1));
      expect(at(tau / 2), greaterThan(linear(tau / 2)));
      for (final h in [10.0, 11.0, 12.0]) {
        expect(at(h), greaterThanOrEqualTo(90), reason: '$h sa');
      }
      for (final h in [2.0, 4.0, 6.0, 8.0]) {
        expect(at(h), greaterThan(linear(h)), reason: '$h sa');
      }
      expect(
        midChest.progressAt(
          completedAt.add(Duration(minutes: (tau * 60).ceil())),
        ),
        1.0,
      );
      expect(RecoveryReadiness.fromPercent(at(0)), RecoveryReadiness.partial);
      expect(
        RecoveryReadiness.fromPercent(at(10)),
        RecoveryReadiness.ready,
      );
    });

    test('9 set yoğun göğüs seansı doyuma yaklaşır, süre uzar', () {
      final heavy = buildCompartmentRecovery(
        compartmentLoad: _session(
          'standard_push_up',
          _sets(9, const WorkoutSet(reps: 15, rir: 2, bodyWeightKg: _bw)),
        ),
        completedAt: completedAt,
      )[MuscleCompartment.midChest]!;
      expect(heavy.load, closeTo(3 * 39.57, 0.02));
      expect(heavy.fatigue, closeTo(0.957, 0.001));
      expect(heavy.progressAt(completedAt) * 100, closeTo(4.3, 0.05));
      expect(heavy.recoveryHours, closeTo(46.4, 0.05));
    });
  });

  group('Çapraz modalite tablosu (BW 75 kg, RIR 2)', () {
    void row({
      required String id,
      required WorkoutSet set,
      required int sets,
      required MuscleCompartment target,
      required double weight,
      required double setMli,
      required double sessionMli,
    }) {
      test(id, () {
        final exercise = exerciseCatalog[id]!;
        expect(exercise.compartments[target], weight);
        expect(
          calculateSetMli(exercise: exercise, set: set),
          closeTo(setMli, 0.01),
        );
        // Rapor seans değerini yuvarlanmış set MLI'dan hesapladığı için ±0.02.
        expect(_session(id, _sets(sets, set))[target], closeTo(sessionMli, 0.02));
      });
    }

    row(
      id: 'standard_push_up',
      set: const WorkoutSet(reps: 15, rir: 2, bodyWeightKg: _bw),
      sets: 3,
      target: MuscleCompartment.midChest,
      weight: 0.38,
      setMli: 34.71,
      sessionMli: 39.57,
    );
    row(
      id: 'barbell_bench_press',
      set: const WorkoutSet(reps: 10, rir: 2, loadKg: 75, bodyWeightKg: _bw),
      sets: 4,
      target: MuscleCompartment.midChest,
      weight: 0.40,
      setMli: 37.88,
      sessionMli: 60.61,
    );
    row(
      id: 'plank',
      // Süreli sette `rir` tükenişe kalan saniyedir: 2 sn → RIR 2.
      set: const WorkoutSet(
        reps: 0,
        rir: 2,
        durationInSeconds: 60,
        bodyWeightKg: _bw,
      ),
      sets: 3,
      target: MuscleCompartment.core,
      weight: 0.56,
      setMli: 32.70,
      sessionMli: 54.94,
    );
    row(
      id: 'back_squat',
      set: const WorkoutSet(reps: 8, rir: 2, loadKg: 105, bodyWeightKg: _bw),
      sets: 4,
      target: MuscleCompartment.quads,
      weight: 0.44,
      setMli: 73.88,
      sessionMli: 130.02,
    );
    row(
      id: 'lateral_raise',
      set: const WorkoutSet(reps: 12, rir: 2, loadKg: 20, bodyWeightKg: _bw),
      sets: 3,
      target: MuscleCompartment.lateralDeltoid,
      weight: 0.72,
      setMli: 17.21,
      sessionMli: 37.17,
    );

    // Rapor bu satırda N_eq = 6.0 (15 sn / 2.5) yazıp set MLI'ı 26.57 veriyor;
    // ancak 26.57 ancak N_eq ≈ 7.0 ile çıkar. Uygulama raporun formülünü
    // uygular (N_eq = 6.0 → 23.84), tablo değerine göre ayarlanmamıştır.
    test('tuck_front_lever (raporun formülüyle; tablo değeri tutarsız)', () {
      final exercise = exerciseCatalog['tuck_front_lever']!;
      const set = WorkoutSet(
        reps: 0,
        rir: 2,
        durationInSeconds: 15,
        bodyWeightKg: _bw,
      );
      expect(equivalentReps(exercise: exercise, set: set), 6.0);
      expect(exercise.compartments[MuscleCompartment.lats], 0.42);
      expect(calculateSetMli(exercise: exercise, set: set), closeTo(23.84, 0.01));
    });
  });

  group('18 alt kompartıman eşik tablosu', () {
    test('tüm kompartımanları kapsar ve rapordaki değerlerle aynıdır', () {
      const expected = <MuscleCompartment, List<double>>{
        MuscleCompartment.upperChest: [28, 95, 48],
        MuscleCompartment.midChest: [35, 124, 48],
        MuscleCompartment.lowerChest: [28, 95, 48],
        MuscleCompartment.lats: [40, 140, 54],
        MuscleCompartment.upperBackTraps: [34, 125, 42],
        MuscleCompartment.lowerBack: [30, 105, 66],
        MuscleCompartment.anteriorDeltoid: [24, 90, 42],
        MuscleCompartment.lateralDeltoid: [26, 95, 30],
        MuscleCompartment.posteriorDeltoid: [24, 90, 30],
        MuscleCompartment.biceps: [26, 95, 36],
        MuscleCompartment.triceps: [28, 100, 38],
        MuscleCompartment.forearms: [24, 95, 24],
        MuscleCompartment.quads: [60, 190, 66],
        MuscleCompartment.hamstrings: [50, 160, 72],
        MuscleCompartment.glutes: [55, 185, 56],
        MuscleCompartment.calves: [55, 195, 28],
        MuscleCompartment.core: [35, 125, 26],
        MuscleCompartment.obliques: [28, 105, 26],
      };
      expect(kCompartmentThresholds.keys.toSet(), MuscleCompartment.values.toSet());
      expected.forEach((c, v) {
        final t = c.threshold;
        expect([t.mevMli, t.saturationMli, t.baseRecoveryHours], v, reason: c.name);
        expect(t.mevMli, lessThan(t.saturationMli), reason: c.name);
      });
    });
  });

  group('80 hareketlik veri seti', () {
    test('izometrik hareketler ve κ_iso değerleri rapordakiyle aynıdır', () {
      const iso = {
        'chin_up_hold_top': 3.0,
        'pull_up_hold_top': 3.0,
        'tuck_front_lever': 2.5,
        'wall_sit': 4.0,
        'plank': 4.0,
        'side_plank': 3.5,
        'hollow_body_hold': 3.5,
        'support_hold_parallel_bar': 3.5,
        'l_sit_hold': 2.5,
        'tuck_planche': 2.0,
        'towel_dead_hang': 3.5,
        'arch_body_hold': 3.5,
      };
      for (final e in exerciseCatalog.entries) {
        expect(e.value.isIsometric, iso.containsKey(e.key), reason: e.key);
        expect(e.value.isoRefSec, iso[e.key], reason: e.key);
      }
    });

    test('örnek Lf / α_BW değerleri', () {
      void check(String id, double lf, double alpha) {
        final e = exerciseCatalog[id]!;
        expect(e.leverageFactor, lf, reason: id);
        expect(e.bodyWeightRatio, alpha, reason: id);
      }

      check('standard_push_up', 0.69, 1.0);
      check('knee_push_up', 0.54, 1.0);
      check('pseudo_planche_push_up', 1.15, 1.0);
      check('tuck_front_lever', 0.90, 1.0);
      check('front_lever_raise', 1.40, 1.0);
      check('back_squat', 1.00, 0.88);
      check('deadlift', 1.00, 0.65);
      check('lateral_raise', 1.50, 0.0);
      check('hanging_leg_raise', 0.95, 1.0);
    });
  });
}
