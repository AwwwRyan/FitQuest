import 'package:flutter_test/flutter_test.dart';
import 'package:questfit/features/workout/domain/exercises.dart';
import 'package:questfit/features/workout/domain/workout.dart';

/// The same cases are the rule the D-109 migration copies in SQL.
const cases = {
  'Calf Raises ': 'calf raise',
  'calf  raises': 'calf raise',
  'lunges': 'lunge',
  'crunches': 'crunch',
  'bench presses': 'bench press',
  'chest flies': 'chest fly',
  'push-ups': 'push-up',
  'sit ups': 'sit up',
  'dips': 'dip',
  'runs': 'run',
  'box jumps': 'box jump',
  'bench press': 'bench press',
  'tennis': 'tennis',
  'pilates': 'pilates',
  'aerobics': 'aerobics',
  'abs': 'abs',
  'biceps curl': 'biceps curl',
  'run': 'run',
};

void main() {
  test('plural and spacing variants share one key; words that only look plural stay', () {
    cases.forEach((name, key) => expect(exerciseKey(name), key, reason: name));
  });

  test('every built-in exercise is already its own key, and keys are stable', () {
    for (final e in exerciseLibrary) {
      expect(exerciseKey(e.name), e.name);
    }
    for (final k in cases.values) {
      expect(exerciseKey(k), k);
    }
  });

  test('saved and read names merge: an AI "Calf Raises" row is the built-in calf raise', () {
    final row = WorkoutEntry.fromJson({'kind': 'strength', 'exercise': 'Calf Raises', 'reps': 10, 'weight_kg': 40});
    expect(row.exercise, 'calf raise');
    expect(findExercise('calf raises')?.name, 'calf raise');
    expect(row.toRow('w', 'u', 0)['exercise'], 'calf raise');
  });
}
