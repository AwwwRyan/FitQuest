import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:questfit/features/workout/domain/exercises.dart';
import 'package:questfit/features/workout/presentation/exercise_icon.dart';

void main() {
  test('cardio icons match the activity, custom names too', () {
    expect(exerciseIcon('run', cardio: true), 'person-running');
    expect(exerciseIcon('swim', cardio: true), 'swimming-laps');
    expect(exerciseIcon('rowing machine', cardio: true), 'rowing');
    expect(exerciseIcon('Morning jog', cardio: true), 'person-running');
    expect(exerciseIcon('spin class', cardio: true), 'cycling');
    expect(exerciseIcon('zumba', cardio: true), cardioIcon);
  });

  test('strength icons: specific words win over general ones', () {
    expect(exerciseIcon('incline bench press', cardio: false), 'adjustable-bench');
    expect(exerciseIcon('dumbbell bench press', cardio: false), 'bench-press');
    expect(exerciseIcon('barbell row', cardio: false), 'barbell-loaded');
    expect(exerciseIcon('hanging leg raise', cardio: false), 'chin-up');
    expect(exerciseIcon('lat pulldown', cardio: false), 'lat-pulldown');
    expect(exerciseIcon('sled push', cardio: false), strengthIcon);
  });

  test('every library exercise maps to an asset that exists', () {
    for (final e in exerciseLibrary) {
      final key = exerciseIcon(e.name, cardio: e.cardio);
      expect(File('assets/icons/exercises/$key.svg').existsSync(), isTrue, reason: '${e.name} -> $key');
    }
    for (final key in [cardioIcon, strengthIcon]) {
      expect(File('assets/icons/exercises/$key.svg').existsSync(), isTrue);
    }
  });
}
