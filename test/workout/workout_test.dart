import 'package:flutter_test/flutter_test.dart';
import 'package:questfit/features/workout/domain/workout.dart';

WorkoutEntry lift(String n, int reps, double kg) =>
    WorkoutEntry(kind: 'strength', exercise: n, reps: reps, weightKg: kg);
WorkoutEntry run(double km, int s) => WorkoutEntry(kind: 'cardio', exercise: 'run', distanceKm: km, durationS: s);

void main() {
  test('entry validation matches the table checks', () {
    expect(lift('squat', 5, 100).valid, isTrue);
    expect(lift('squat', 0, 100).valid, isFalse);
    expect(lift(' ', 5, 100).valid, isFalse);
    expect(const WorkoutEntry(kind: 'cardio', exercise: 'run').valid, isFalse);
    expect(run(5, 1800).valid, isTrue);
  });

  test('lift PR is the heaviest weight; a first log or a tie is not a PR', () {
    final before = liftBests([lift('Bench Press', 5, 60), lift('bench press', 3, 70)]);
    expect(before['bench press'], 70);
    expect(newPrs(fresh: [lift('bench press', 1, 72.5)], liftsBefore: before, runsBefore: const RunBests()), [
      'bench press: 72.5 kg',
    ]);
    expect(newPrs(fresh: [lift('bench press', 8, 70)], liftsBefore: before, runsBefore: const RunBests()), isEmpty);
    expect(newPrs(fresh: [lift('squat', 5, 100)], liftsBefore: before, runsBefore: const RunBests()), isEmpty);
    expect(newPrs(fresh: [lift('pull up', 8, 0)], liftsBefore: {'pull up': 0}, runsBefore: const RunBests()), isEmpty);
  });

  test('5K and 10K are prorated by pace; a short run does not count', () {
    final b = RunBests.from([run(5.3, 1590), run(4, 1000), run(10, 3600)]);
    expect(b.longestKm, 10);
    expect(b.best5kS, closeTo(1500, 0.01)); // 1590 * 5 / 5.3
    expect(b.best10kS, 3600);
    expect(RunBests.from([run(4.9, 1200)]).best5kS, isNull);
  });

  test('a faster 5K and a longer run are PRs against the old bests', () {
    final old = RunBests.from([run(5, 1800)]);
    final prs = newPrs(fresh: [run(6, 1800)], liftsBefore: {}, runsBefore: old);
    expect(prs, ['longest run: 6 km', 'best 5K: 25:00']);
  });

  test('groups sets by exercise in order of first appearance', () {
    final g = groupByExercise([lift('squat', 5, 100), run(5, 1800), lift('Squat', 5, 100)]);
    expect(g.map((x) => '${x.$1}:${x.$2}'), ['squat:[0, 2]', 'run:[1]']);
  });
}
