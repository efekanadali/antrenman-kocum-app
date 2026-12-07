// test/domain/region_focus_filter_test.dart
//
// Hareketler ekranının bölge odak filtresi: %20 pay VEYA ilk 2 grup
// (pay < %15 ise hariç) kuralı ve seçili bölge payına göre sıralama.

import 'package:calisthenics_app/data/repositories/fake_exercise_repository.dart';
import 'package:calisthenics_app/domain/enums/muscle_compartment.dart';
import 'package:calisthenics_app/domain/models/exercise.dart';
import 'package:calisthenics_app/domain/services/muscle_filter.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final List<Exercise> catalog = FakeExerciseRepository.catalogExercises;
  Map<MuscleCompartment, double> w(String id) =>
      catalog.firstWhere((e) => e.id == id).compartmentWeights;

  group('isRegionFocus', () {
    test('Karın: stabilizatör payı düşük itiş/çekiş hareketleri elenir', () {
      for (final id in [
        'incline_push_up',
        'knee_push_up',
        'standard_push_up',
        'standard_pull_up',
      ]) {
        expect(isRegionFocus(w(id), MuscleRegion.core), isFalse, reason: id);
      }
    });

    test('Karın: doğrudan karın hareketleri listelenir', () {
      for (final id in [
        'plank',
        'side_plank',
        'hollow_body_hold',
        'cable_crunch',
        'hanging_leg_raise',
        'ab_wheel_rollout',
        'pallof_press',
      ]) {
        expect(isRegionFocus(w(id), MuscleRegion.core), isTrue, reason: id);
      }
    });

    test('Incline Push-up Göğüs filtresinde kalır', () {
      expect(isRegionFocus(w('incline_push_up'), MuscleRegion.chest), isTrue);
    });

    test('%20 payı tek başına yeterli', () {
      const weights = {
        MuscleCompartment.midChest: 0.40,
        MuscleCompartment.triceps: 0.40,
        MuscleCompartment.core: 0.20,
      };
      expect(isRegionFocus(weights, MuscleRegion.core), isTrue);
    });

    test('ilk 2 grup ve pay ≥ %15 ise listelenir', () {
      const weights = {
        MuscleCompartment.midChest: 0.70,
        MuscleCompartment.core: 0.16,
        MuscleCompartment.triceps: 0.14,
      };
      expect(isRegionFocus(weights, MuscleRegion.core), isTrue);
    });

    test('ilk 2 grupta olsa da pay < %15 ise hariç', () {
      const weights = {
        MuscleCompartment.midChest: 0.88,
        MuscleCompartment.core: 0.12,
      };
      expect(isRegionFocus(weights, MuscleRegion.core), isFalse);
    });

    test('pay %15–20 arasında ama 3. sıradaysa hariç', () {
      const weights = {
        MuscleCompartment.midChest: 0.45,
        MuscleCompartment.triceps: 0.38,
        MuscleCompartment.core: 0.17,
      };
      expect(isRegionFocus(weights, MuscleRegion.core), isFalse);
    });

    test('her bölge en az bir harekette odak', () {
      for (final r in MuscleRegion.values) {
        expect(
          catalog.any((e) => isRegionFocus(e.compartmentWeights, r)),
          isTrue,
          reason: r.name,
        );
      }
    });
  });

  group('sortByRegionShare', () {
    test('seçili bölge payına göre azalan, eşitlikte varsayılan sıra', () {
      final core = catalog
          .where((e) => isRegionFocus(e.compartmentWeights, MuscleRegion.core))
          .toList();
      final sorted = sortByRegionShare<Exercise>(
        core,
        {MuscleRegion.core},
        (e) => e.compartmentWeights,
      );
      final shares = [
        for (final e in sorted) regionShare(e.compartmentWeights, MuscleRegion.core),
      ];
      for (var i = 1; i < shares.length; i++) {
        expect(shares[i - 1] >= shares[i], isTrue);
        if (shares[i - 1] == shares[i]) {
          expect(
            core.indexOf(sorted[i - 1]) < core.indexOf(sorted[i]),
            isTrue,
          );
        }
      }
    });

    test('bölge seçili değilse sıra korunur', () {
      final sorted = sortByRegionShare<Exercise>(
        catalog,
        const {},
        (e) => e.compartmentWeights,
      );
      expect([for (final e in sorted) e.id], [for (final e in catalog) e.id]);
    });
  });
}
