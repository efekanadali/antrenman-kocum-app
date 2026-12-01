// test/domain/mli_golden_test.dart
//
// Göç öncesi modelin dondurulmuş referansına (test/fixtures/mli_golden_v1.json)
// karşı, kompartıman göçünde DEĞİŞMEMESİ gerekenleri doğrular:
//  * egzersiz id'leri ve adları.
// (Lf, ham set MLI ve birincil bölge değişmezleri birleşik MLI formülüne
// geçişle kaldırıldı; güncel değerler mli_golden_v2.json'da tutulur.)

import 'dart:convert';
import 'dart:io';

import 'package:calisthenics_app/domain/enums/muscle_compartment.dart';
import 'package:calisthenics_app/domain/models/exercise_database.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/mli_golden_v2_builder.dart';


void main() {
  final v1 = jsonDecode(File(kMliGoldenV1FixturePath).readAsStringSync())
      as Map<String, dynamic>;
  final cases = (v1['cases'] as List).cast<Map<String, dynamic>>();

  test('v1 fixture is the frozen 48-case reference', () {
    expect(v1['schemaVersion'], 1);
    expect(cases, hasLength(48));
  });

  test('exercise ids are unchanged', () {
    final ids = exerciseDatabase.keys.toList()..sort();
    expect(ids, v1['exerciseIds']);
    expect(exerciseDatabase, hasLength(38));
  });

  // Biyomekanik Yük ve Toparlanma Modeli ile Lf değerleri, MLI formülü ve
  // kas dağılımları bilinçli olarak değişti; v1'in ham set MLI / Lf / birincil
  // bölge değişmezleri artık geçerli değildir. Kimlik ve adlar korunur.
  group('invariant', () {
    for (final c in cases) {
      final id = '${c['exerciseId']}/${c['variant']}';
      test(id, () {
        final exercise = exerciseDatabase[c['exerciseId']]!;
        expect(exercise.name, c['name']);
      });
    }
  });

  test('every region name in v1 is a MuscleRegion', () {
    final names = MuscleRegion.values.map((r) => r.name).toSet();
    for (final c in cases) {
      for (final key in (c['regionLoad'] as Map).keys) {
        expect(names, contains(key));
      }
    }
  });
}
