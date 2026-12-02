// test/domain/compartment_recovery_test.dart
//
// Doza-Bağlı Kas Toparlanma ve Yeterli Uyaran Modeli: kompartıman kayıtları,
// bölgeye indirgeme ve ardışık seans birleştirmesi.

import 'dart:math' as math;

import 'package:calisthenics_app/domain/data/compartment_thresholds.dart';
import 'package:calisthenics_app/domain/enums/muscle_compartment.dart';
import 'package:calisthenics_app/domain/models/muscle_recovery.dart';
import 'package:calisthenics_app/domain/services/recovery_calculator.dart';
import 'package:flutter_test/flutter_test.dart';

double _tau(MuscleCompartment c, double f) =>
    c.threshold.baseRecoveryHours * math.pow(f, 0.80);

void main() {
  final t0 = DateTime.utc(2026, 1, 1, 12);

  group('kapalı form denklemler', () {
    test('F(0) = min(1, F_prev + MLI / MLI_sat)', () {
      expect(
        acuteFatigue(compartment: MuscleCompartment.midChest, load: 62),
        closeTo(0.5, 1e-12),
      );
      expect(
        acuteFatigue(
          compartment: MuscleCompartment.midChest,
          load: 62,
          previousFatigue: 0.3,
        ),
        closeTo(0.8, 1e-12),
      );
      expect(
        acuteFatigue(compartment: MuscleCompartment.midChest, load: 500),
        1.0,
      );
      expect(
        acuteFatigue(compartment: MuscleCompartment.midChest, load: 0),
        0.0,
      );
    });

    test('τ_req = τ_base × F^0.80; tam doyumda τ_base', () {
      expect(requiredRecoveryHours(MuscleCompartment.quads, 1.0), 66);
      expect(
        requiredRecoveryHours(MuscleCompartment.quads, 0.5),
        closeTo(66 * math.pow(0.5, 0.8), 1e-9),
      );
      expect(requiredRecoveryHours(MuscleCompartment.quads, 0), 0);
    });

    test('R(t) hızlı başlayan eğriyle 100\'e çıkar ve τ_req sonrası 100 kalır',
        () {
      double r(double t) =>
          recoveryPercentAt(fatigue: 0.4, requiredHours: 20, elapsedHours: t);
      double linear(double t) => 100 * (1 - 0.4 * (1 - t / 20));
      expect(r(0), closeTo(60, 1e-9));
      // 100 × (1 − 0.4 × 0.5^1.8)
      expect(r(10), closeTo(100 * (1 - 0.4 * math.pow(0.5, 1.8)), 1e-9));
      expect(r(10), closeTo(88.513, 1e-3));
      expect(r(20), closeTo(100, 1e-9));
      expect(r(50), closeTo(100, 1e-9));
      // Ara saatlerde doğrusal modelden hızlı ve monoton artar.
      var previous = r(0);
      for (var t = 1.0; t < 20; t++) {
        expect(r(t), greaterThan(linear(t)), reason: 't=$t');
        expect(r(t), greaterThan(previous), reason: 't=$t');
        previous = r(t);
      }
    });

    test('recoveryFraction = 1 − (1 − p)^1.8, p [0, 1] aralığına kısılır', () {
      expect(recoveryCurveFraction(0), 0);
      expect(recoveryCurveFraction(1), 1);
      expect(recoveryCurveFraction(-0.5), 0);
      expect(recoveryCurveFraction(2), 1);
      expect(recoveryCurveFraction(0.5), closeTo(0.7128, 1e-4));
      expect(
        recoveryCurveFraction(0.25),
        closeTo(1 - math.pow(0.75, 1.8), 1e-12),
      );
    });

    test('hazırbulunuşluk etiketleri: %80+ / %50–79 / <%50', () {
      expect(RecoveryReadiness.fromPercent(100), RecoveryReadiness.ready);
      expect(RecoveryReadiness.fromPercent(80), RecoveryReadiness.ready);
      expect(RecoveryReadiness.fromPercent(79), RecoveryReadiness.partial);
      expect(RecoveryReadiness.fromPercent(50), RecoveryReadiness.partial);
      expect(RecoveryReadiness.fromPercent(49), RecoveryReadiness.rest);
      expect(RecoveryReadiness.fromProgress(0.681), RecoveryReadiness.partial);
      expect(RecoveryReadiness.ready.label, 'Antrenmana Hazır');
      expect(RecoveryReadiness.partial.label, 'Kısmi Toparlanma');
      expect(RecoveryReadiness.rest.label, 'Dinlenme Önerilir');
    });

    test('Yeterli Çalıştı ⇔ MLI ≥ MLI_MEV', () {
      expect(isSufficientStimulus(MuscleCompartment.midChest, 35), isTrue);
      expect(isSufficientStimulus(MuscleCompartment.midChest, 34.99), isFalse);
      expect(isSufficientStimulus(MuscleCompartment.quads, 59), isFalse);
    });
  });

  group('buildCompartmentRecovery', () {
    test('yük alan her kompartıman doza bağlı kayıt alır', () {
      final records = buildCompartmentRecovery(
        compartmentLoad: const {
          MuscleCompartment.lats: 70, // sat 140 → F 0.5
          MuscleCompartment.forearms: 9.5, // sat 95 → F 0.1
          MuscleCompartment.core: 0,
        },
        compartmentRir: const {MuscleCompartment.lats: 1},
        completedAt: t0,
      );
      expect(records.keys.toSet(), {
        MuscleCompartment.lats,
        MuscleCompartment.forearms,
      });
      final lats = records[MuscleCompartment.lats]!;
      expect(lats.fatigue, closeTo(0.5, 1e-12));
      expect(lats.recoveryHours, closeTo(_tau(MuscleCompartment.lats, 0.5), 1e-9));
      expect(lats.progressAt(t0), closeTo(0.5, 1e-12));
      expect(lats.sufficientStimulus, isTrue); // 70 ≥ 40
      expect(lats.averageRir, 1);

      final forearms = records[MuscleCompartment.forearms]!;
      expect(forearms.fatigue, closeTo(0.1, 1e-12));
      expect(forearms.progressAt(t0), closeTo(0.9, 1e-12));
      expect(forearms.sufficientStimulus, isFalse); // 9.5 < 24
      expect(forearms.averageRir, kDefaultRir);
    });

    test('tek hareket kası %0\'a düşürmez; yalnız doyum eşiği aşılınca', () {
      final light = buildCompartmentRecovery(
        compartmentLoad: const {MuscleCompartment.midChest: 40},
        completedAt: t0,
      )[MuscleCompartment.midChest]!;
      expect(light.progressAt(t0), greaterThan(0.6));

      final saturated = buildCompartmentRecovery(
        compartmentLoad: const {MuscleCompartment.midChest: 200},
        completedAt: t0,
      )[MuscleCompartment.midChest]!;
      expect(saturated.fatigue, 1.0);
      expect(saturated.progressAt(t0), 0.0);
      expect(saturated.recoveryHours, 48);
    });

    test('önceki seansın artık yorgunluğu F_prev olarak eklenir', () {
      final first = buildCompartmentRecovery(
        compartmentLoad: const {MuscleCompartment.biceps: 47.5}, // F 0.5
        completedAt: t0,
      );
      final tau1 = first[MuscleCompartment.biceps]!.recoveryHours;
      final second = t0.add(Duration(minutes: (tau1 * 30).round())); // τ/2
      final records = buildCompartmentRecovery(
        compartmentLoad: const {MuscleCompartment.biceps: 19}, // +0.2
        completedAt: second,
        previous: first,
      );
      // Artık: 0.5 × (1 − 0.5)^1.8 ≈ 0.1436 → F ≈ 0.3436
      expect(
        records[MuscleCompartment.biceps]!.fatigue,
        closeTo(0.5 * math.pow(0.5, 1.8) + 0.2, 1e-3),
      );
    });

    test('boş / sıfır yük kayıt üretmez', () {
      expect(
        buildCompartmentRecovery(compartmentLoad: const {}, completedAt: t0),
        isEmpty,
      );
      expect(
        buildCompartmentRecovery(
          compartmentLoad: const {MuscleCompartment.core: 0},
          completedAt: t0,
        ),
        isEmpty,
      );
    });
  });

  group('regionRecoveryFromCompartments', () {
    test('bölge hazır olma zamanı en geç toparlanan kompartımandır', () {
      final records = buildCompartmentRecovery(
        compartmentLoad: const {
          MuscleCompartment.quads: 95, // F 0.5, τ_base 66
          MuscleCompartment.calves: 195, // F 1.0, τ_base 28
          MuscleCompartment.hamstrings: 80, // F 0.5, τ_base 72
        },
        completedAt: t0,
      );
      final regions = regionRecoveryFromCompartments(records);
      expect(regions.keys, [MuscleRegion.legs]);
      final legs = regions[MuscleRegion.legs]!;
      expect(
        legs.recoveryHours,
        closeTo(_tau(MuscleCompartment.hamstrings, 0.5), 1e-9),
      );
      expect(legs.readyAt, records[MuscleCompartment.hamstrings]!.readyAt);
      expect(legs.fatigue, closeTo(0.5, 1e-12));
      expect(legs.load, closeTo(370, 1e-9));
    });
  });

  group('buildSessionRecovery', () {
    test('eski bölge anahtarları kompartımanlara bölünür', () {
      final records = buildSessionRecovery(
        muscleLoad: const {'legs': 100, 'Genel': 50},
        muscleRir: const {'legs': 2},
        completedAt: t0,
      );
      // legs → quads 40 / glutes 25 / hamstrings 25 / calves 10
      // en geç: quads τ = 66 × (40/190)^0.8 (hamstrings 72 × (25/160)^0.8)
      expect(records.keys, [MuscleRegion.legs]);
      expect(
        records[MuscleRegion.legs]!.recoveryHours,
        closeTo(_tau(MuscleCompartment.quads, 40 / 190), 1e-9),
      );
      expect(records[MuscleRegion.legs]!.load, closeTo(100, 1e-9));
    });

    test('açık kompartıman verisi eski anahtarlara üstün gelir', () {
      final records = buildSessionRecovery(
        muscleLoad: const {'chest': 100},
        muscleRir: const {},
        completedAt: t0,
        compartmentLoad: const {MuscleCompartment.biceps: 19},
        compartmentRir: const {MuscleCompartment.biceps: 2},
      );
      expect(records.keys, [MuscleRegion.arms]);
      expect(
        records[MuscleRegion.arms]!.recoveryHours,
        closeTo(_tau(MuscleCompartment.biceps, 0.2), 1e-9),
      );
    });

    test('Firestore doküman id\'leri (bölge adları) değişmez', () {
      final records = buildSessionRecovery(
        muscleLoad: const {'chest': 10, 'arms': 10},
        muscleRir: const {},
        completedAt: t0,
      );
      expect(records.keys.map((m) => m.name).toSet(), {'chest', 'arms'});
    });
  });

  group('mergeCompartmentRecovery', () {
    test('kayıt yoksa veya tamamen toparlandıysa gelen kayıt aynen döner', () {
      final incoming = CompartmentRecoveryRecord(
        compartment: MuscleCompartment.biceps,
        lastTrainedAt: t0,
        recoveryHours: 20,
        averageRir: 2,
        load: 10,
        fatigue: 0.3,
      );
      expect(mergeCompartmentRecovery(null, incoming), same(incoming));
      final old = CompartmentRecoveryRecord(
        compartment: MuscleCompartment.biceps,
        lastTrainedAt: t0.subtract(const Duration(hours: 100)),
        recoveryHours: 36,
        averageRir: 1,
        load: 5,
      );
      expect(mergeCompartmentRecovery(old, incoming), same(incoming));
    });

    test('artık yorgunluk + yeni doz, süre yeniden hesaplanır', () {
      final existing = CompartmentRecoveryRecord(
        compartment: MuscleCompartment.biceps,
        lastTrainedAt: t0.subtract(const Duration(hours: 10)),
        recoveryHours: 20,
        averageRir: 2,
        load: 50,
        fatigue: 0.6,
      );
      final incoming = CompartmentRecoveryRecord(
        compartment: MuscleCompartment.biceps,
        lastTrainedAt: t0,
        recoveryHours: _tau(MuscleCompartment.biceps, 0.2),
        averageRir: 1,
        load: 19,
        fatigue: 0.2,
        sufficientStimulus: false,
      );
      final merged = mergeCompartmentRecovery(existing, incoming);
      // Artık: 0.6 × (1 − 10/20)^1.8 ≈ 0.1723 → F ≈ 0.3723
      final f = 0.6 * math.pow(0.5, 1.8) + 0.2;
      expect(merged.fatigue, closeTo(f, 1e-12));
      expect(
        merged.recoveryHours,
        closeTo(_tau(MuscleCompartment.biceps, f), 1e-9),
      );
      expect(merged.lastTrainedAt, t0);
      expect(merged.averageRir, 1);
      expect(merged.load, 19);
      expect(merged.sufficientStimulus, isFalse);
    });

    test('birikim 1.0 ile sınırlanır', () {
      final existing = CompartmentRecoveryRecord(
        compartment: MuscleCompartment.triceps,
        lastTrainedAt: t0,
        recoveryHours: 38,
        averageRir: 0,
        load: 100,
      );
      final incoming = CompartmentRecoveryRecord(
        compartment: MuscleCompartment.triceps,
        lastTrainedAt: t0,
        recoveryHours: 38,
        averageRir: 0,
        load: 100,
      );
      final merged = mergeCompartmentRecovery(existing, incoming);
      expect(merged.fatigue, 1.0);
      expect(merged.recoveryHours, 38);
    });

    test('bölge birleştirmesi kompartımanla aynı yorgunluk mantığını izler', () {
      final existingAt = t0.subtract(const Duration(hours: 10));
      final merged = mergeRecovery(
        MuscleRecoveryRecord(
          muscle: MuscleRegion.arms,
          lastTrainedAt: existingAt,
          recoveryHours: 20,
          averageRir: 2,
          load: 50,
          fatigue: 0.6,
        ),
        MuscleRecoveryRecord(
          muscle: MuscleRegion.arms,
          lastTrainedAt: t0,
          recoveryHours: _tau(MuscleCompartment.biceps, 0.2),
          averageRir: 1,
          load: 19,
          fatigue: 0.2,
        ),
      );
      final f = 0.6 * math.pow(0.5, 1.8) + 0.2;
      expect(merged.fatigue, closeTo(f, 1e-12));
      expect(
        merged.recoveryHours,
        closeTo(_tau(MuscleCompartment.biceps, f), 1e-9),
      );
    });
  });

  group('eski kayıtlarla uyumluluk', () {
    test('fatigue alanı olmayan kayıt F = 1 kabul edilir', () {
      final legacy = MuscleRecoveryRecord.fromMap({
        'muscle': 'chest',
        'lastTrainedAt': t0.toIso8601String(),
        'recoveryHours': 48.0,
        'averageRir': 2.0,
        'load': 10.0,
      })!;
      expect(legacy.fatigue, 1.0);
      expect(
        legacy.progressAt(t0.add(const Duration(hours: 12))),
        closeTo(1 - math.pow(0.75, 1.8), 1e-12),
      );
    });
  });
}
