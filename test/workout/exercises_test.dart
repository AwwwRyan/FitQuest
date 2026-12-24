import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:questfit/features/workout/domain/exercises.dart';
import 'package:questfit/features/workout/domain/workout.dart';

WorkoutEntry s(String ex, int reps, double kg) =>
    WorkoutEntry(kind: 'strength', exercise: ex, reps: reps, weightKg: kg);

void main() {
  test('the workout prompt lists every library exercise, so the AI uses our names (D-080)', () {
    final prompt = File('supabase/functions/_shared/prompts.ts').readAsStringSync();
    final list = RegExp(r'different exercise. List: ([^.]+)\.').firstMatch(prompt)!.group(1)!.split(', ');
    expect(list.toSet(), exerciseLibrary.map((e) => e.name).toSet());
  });

  test('search is case-insensitive and filters by group', () {
    expect(searchExercises('BENCH').map((e) => e.name), containsAll(['bench press', 'incline bench press']));
    expect(searchExercises('', group: 'Cardio').every((e) => e.cardio), isTrue);
    expect(searchExercises('squat', group: 'Chest'), isEmpty);
    expect(searchExercises('run').map((e) => e.name), ['run']); // not "crunch"
    expect(searchExercises('up').map((e) => e.name), containsAll(['push-up', 'pull-up']));
    expect(findExercise(' Run ')?.cardio, isTrue);
    expect(findExercise('zercher squat'), isNull);
    expect(findExercise('Calf raises')?.name, 'calf raise'); // AI plural → library name
    expect(findExercise('leg press')?.name, 'leg press'); // 'ss' is not a plural
  });

  test('last session sets come from the newest workout that has the exercise', () {
    final newer = Workout(id: 'b', performedAt: DateTime(2026, 12, 20), entries: [s('Squat', 5, 100)]);
    final older = Workout(
      id: 'a',
      performedAt: DateTime(2026, 12, 10),
      entries: [s('squat', 8, 80), s('bench press', 8, 60), s('bench press', 6, 65)],
    );
    final last = lastSessionSets([newer, older]);
    expect(last['squat']!.single.weightKg, 100);
    expect(last['bench press']!.map((e) => e.weightKg), [60, 65]);
  });

  test('a new exercise starts from last time, or one default row', () {
    final last = {
      'bench press': [s('bench press', 8, 60), s('bench press', 8, 60)],
    };
    expect(startingSets('Bench Press', 'strength', last).length, 2);
    final fresh = startingSets('squat', 'strength', last).single;
    expect((fresh.reps, fresh.weightKg, fresh.valid), (8, 0.0, true));
    final run = startingSets('run', 'cardio', last).single;
    expect(run.valid, isFalse); // needs a distance or time before saving
  });

  test('built-in plans fit the plan_days checks', () {
    for (final p in builtInPlans) {
      expect(p.days.map((d) => d.weekday).toSet().length, p.days.length, reason: p.name);
      for (final d in p.days) {
        expect(d.weekday, inInclusiveRange(1, 7));
        expect(d.title.trim().length, inInclusiveRange(1, 40));
        expect(d.exercises.length, inInclusiveRange(1, 15));
        for (final e in d.exercises) {
          expect(findExercise(e), isNotNull, reason: '$e in ${p.name}');
        }
      }
    }
  });

  test('plan rows store lowercase, trimmed names', () {
    final row = const PlanDay(weekday: 2, title: ' Pull ', exercises: [' Pull-Up ']).toRow('u');
    expect(row['title'], 'Pull');
    expect(row['exercises'], ['pull-up']);
  });
}
