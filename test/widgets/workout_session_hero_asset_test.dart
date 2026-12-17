// test/widgets/workout_session_hero_asset_test.dart
//
// Antrenman ekranı hero görseli: eğimli şınav fotoğrafı yalnız eğimli şınava
// aittir; adında "incline" geçen diğer hareketler kendi görseline düşer.

import 'package:calisthenics_app/data/repositories/fake_exercise_repository.dart';
import 'package:calisthenics_app/domain/models/exercise.dart';
import 'package:calisthenics_app/presentation/screens/workout_session_screen.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final catalog = FakeExerciseRepository.catalogExercises;
  Exercise byId(String id) => catalog.firstWhere((e) => e.id == id);

  test('Incline Push-up eğimli şınav fotoğrafını kullanır', () {
    expect(
      heroAssetPathFor(byId('incline_push_up')),
      'assets/images/Incline-pushup.png',
    );
  });

  test('Incline Dumbbell Press / Curl şınav fotoğrafını kullanmaz', () {
    for (final id in ['incline_dumbbell_press', 'incline_dumbbell_curl']) {
      expect(heroAssetPathFor(byId(id)), 'assets/images/$id.png', reason: id);
    }
  });

  test('Katalogda yalnız eğimli şınav şınav fotoğrafına eşlenir', () {
    final matches = [
      for (final e in catalog)
        if (heroAssetPathFor(e) == 'assets/images/Incline-pushup.png') e.id,
    ];
    expect(matches, ['incline_push_up']);
  });
}
