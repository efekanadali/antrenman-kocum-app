// test/domain/stimulus_evaluation_test.dart
//
// Yetersiz / Optimal / Aşırı Yük sınıflandırması: sabit 37.6 / 103.4
// eşikleri yerine rapordaki 18 alt kompartıman MEV_MLI ve
// Session_Saturation_MLI tablosu.

import 'package:calisthenics_app/domain/data/compartment_thresholds.dart';
import 'package:calisthenics_app/domain/enums/muscle_compartment.dart';
import 'package:calisthenics_app/domain/models/exercise_database.dart';
import 'package:calisthenics_app/domain/models/mli_models.dart';
import 'package:calisthenics_app/domain/services/mli_calculator.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('evaluateCompartmentLoad', () {
    test('her kompartıman kendi MEV / doyum sınırlarını kullanır', () {
      for (final c in MuscleCompartment.values) {
        final t = c.threshold;
        expect(
          evaluateCompartmentLoad(c, t.mevMli - 0.01).level,
          MliStimulusLevel.understimulated,
          reason: c.name,
        );
        expect(
          evaluateCompartmentLoad(c, t.mevMli).level,
          MliStimulusLevel.optimal,
          reason: c.name,
        );
        expect(
          evaluateCompartmentLoad(c, t.saturationMli).level,
          MliStimulusLevel.optimal,
          reason: c.name,
        );
        expect(
          evaluateCompartmentLoad(c, t.saturationMli + 0.01).level,
          MliStimulusLevel.overload,
          reason: c.name,
        );
      }
    });

    test('aynı yük farklı kompartımanlarda farklı sınıflanır', () {
      // 50 MLI: Orta Göğüs (35–124) Optimal, Quadriceps (60–190) Yetersiz,
      // Arka Omuz (24–90) Optimal; 100 MLI Arka Omuz için Aşırı Yük.
      expect(
        evaluateCompartmentLoad(MuscleCompartment.midChest, 50).level,
        MliStimulusLevel.optimal,
      );
      expect(
        evaluateCompartmentLoad(MuscleCompartment.quads, 50).level,
        MliStimulusLevel.understimulated,
      );
      expect(
        evaluateCompartmentLoad(MuscleCompartment.posteriorDeltoid, 100).level,
        MliStimulusLevel.overload,
      );
    });

    test('etiketler', () {
      expect(MliEvaluation.understimulated.label, 'Yetersiz');
      expect(MliEvaluation.optimal.label, 'Optimal');
      expect(MliEvaluation.overload.label, 'Aşırı Yük');
    });
  });

  group('evaluateRegionLoad', () {
    test('herhangi bir kompartıman doyumu aşarsa bölge Aşırı Yük', () {
      expect(
        evaluateRegionLoad(MuscleRegion.chest, const {
          MuscleCompartment.upperChest: 10,
          MuscleCompartment.midChest: 130, // > 124
        }).level,
        MliStimulusLevel.overload,
      );
    });

    test('doyum aşılmadan biri MEV\'e ulaşırsa bölge Optimal', () {
      expect(
        evaluateRegionLoad(MuscleRegion.chest, const {
          MuscleCompartment.upperChest: 5,
          MuscleCompartment.midChest: 35,
        }).level,
        MliStimulusLevel.optimal,
      );
    });

    test('hiçbir kompartıman MEV\'e ulaşmazsa bölge Yetersiz', () {
      expect(
        evaluateRegionLoad(MuscleRegion.legs, const {
          MuscleCompartment.quads: 59,
          MuscleCompartment.glutes: 54,
          // Başka bölgedeki yük bacak durumunu etkilemez.
          MuscleCompartment.lats: 500,
        }).level,
        MliStimulusLevel.understimulated,
      );
      expect(
        evaluateRegionLoad(MuscleRegion.core, const {}).level,
        MliStimulusLevel.understimulated,
      );
    });

    test('3×15 Standard Push-up: Orta Göğüs ve Göğüs bölgesi Optimal', () {
      final load = calculateWorkoutCompartmentLoad([
        ExerciseWorkoutEntry(
          exercise: exerciseCatalog['standard_push_up']!,
          sets: List.filled(
            3,
            const WorkoutSet(reps: 15, rir: 2, bodyWeightKg: 75),
          ),
        ),
      ]);
      final mid = load[MuscleCompartment.midChest]!;
      expect(mid, closeTo(39.57, 0.005));
      // Eski sabit 37.6 sınırı da Optimal derdi; artık sınır MEV 35'tir ve
      // bölge etiketi kompartıman etiketiyle aynıdır.
      expect(
        evaluateCompartmentLoad(MuscleCompartment.midChest, mid).level,
        MliStimulusLevel.optimal,
      );
      expect(
        evaluateRegionLoad(MuscleRegion.chest, load).level,
        MliStimulusLevel.optimal,
      );
      // Üst göğüs (14.6 < 28) ve alt göğüs (10.4 < 28) tek başına Yetersiz.
      expect(
        evaluateCompartmentLoad(
          MuscleCompartment.upperChest,
          load[MuscleCompartment.upperChest]!,
        ).level,
        MliStimulusLevel.understimulated,
      );
    });

    test('bölge etiketi kompartıman etiketleriyle çelişmez (katalog taraması)',
        () {
      for (final entry in exerciseCatalog.entries) {
        final load = calculateWorkoutCompartmentLoad([
          ExerciseWorkoutEntry(
            exercise: entry.value,
            sets: List.filled(
              4,
              const WorkoutSet(reps: 10, rir: 1, loadKg: 60, bodyWeightKg: 75),
            ),
          ),
        ]);
        for (final region in MuscleRegion.values) {
          final levels = {
            for (final c in region.compartments)
              evaluateCompartmentLoad(c, load[c] ?? 0).level,
          };
          final regionLevel = evaluateRegionLoad(region, load).level;
          expect(levels, contains(regionLevel), reason: '${entry.key}/$region');
          if (levels.contains(MliStimulusLevel.overload)) {
            expect(regionLevel, MliStimulusLevel.overload);
          }
        }
      }
    });
  });
}
