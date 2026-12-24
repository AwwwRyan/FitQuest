import 'package:flutter_test/flutter_test.dart';
import 'package:questfit/features/profile/domain/targets.dart';
import 'package:questfit/features/quests/domain/gamification.dart';
import 'package:questfit/features/workout/domain/workout.dart';

DateTime d(int day) => DateTime(2026, 12, day); // Dec 2026: the 7th, 14th, 21st, 28th are Mondays
const t = Targets(
  kcal: 2000,
  proteinG: 120,
  waterMl: 2500,
  bmr: 0,
  tdee: 0,
  floorApplied: false,
  adjustmentOverridden: false,
);

Quest quest(QuestKind k, int target, {bool freeze = false, DateTime? done, DateTime? week, DateTime? created}) => Quest(
  weekStart: week ?? d(14),
  slot: 1,
  kind: k,
  target: target,
  last: 0,
  why: 'x',
  freeze: freeze,
  completedOn: done,
  createdDay: created ?? week ?? d(14),
);

Map<DateTime, DayTotal> totals(List<DayTotal> xs) => {for (final x in xs) x.day: x};

void main() {
  group('replayStreak', () {
    test('empty', () {
      final s = replayStreak([], [], d(20));
      expect((s.current, s.best, s.held), (0, 0, 0));
    });
    test('today unlogged keeps yesterday\'s streak; days after today ignored', () {
      final s = replayStreak([d(17), d(18), d(19), d(22)], [], d(20));
      expect((s.current, s.best), (3, 3));
    });
    test('a gap with no freeze resets', () {
      final s = replayStreak([d(10), d(11), d(13)], [], d(13));
      expect((s.current, s.best), (1, 2));
    });
    test('one freeze saves one missed day, and the streak does not grow on it', () {
      final s = replayStreak([d(10), d(11), d(13)], [d(10)], d(13));
      expect((s.current, s.held), (3, 0));
      expect(s.frozenDays, [d(12)]);
      expect(s.start, d(10));
    });
    test('two-day gap with one freeze breaks', () {
      final s = replayStreak([d(10), d(11), d(14)], [d(10)], d(14));
      expect(s.current, 1);
    });
    test('two freezes save two days; a third is lost to the cap', () {
      final s = replayStreak([d(10), d(13)], [d(10), d(10), d(10)], d(13));
      expect((s.current, s.held, s.frozenDays.length), (2, 0, 2));
    });
    test('a freeze earned on the missed day does not save it', () {
      final s = replayStreak([d(10), d(12)], [d(11)], d(12));
      expect(s.current, 1);
    });
    test('a missed day with no streak never spends a freeze', () {
      // 11th breaks (nothing held yet), the freeze earned that day is kept through the empty 12th.
      final s = replayStreak([d(10), d(13)], [d(11)], d(13));
      expect((s.current, s.held), (1, 1));
    });
  });

  test('freezeNotice: newest frozen day inside the streak, within 7 days, newer than seen', () {
    final s = replayStreak([d(10), d(11), d(13)], [d(10)], d(13));
    expect(freezeNotice(s, d(13), null), d(12));
    expect(freezeNotice(s, d(13), d(12)), isNull);
    expect(freezeNotice(s, d(25), null), isNull);
  });

  test('freezeDay: never before the quest existed', () {
    expect(quest(QuestKind.log, 2, freeze: true, done: d(14), created: d(17)).freezeDay, d(17));
    expect(quest(QuestKind.log, 2, freeze: true, done: d(18), created: d(17)).freezeDay, d(18));
    expect(quest(QuestKind.log, 2, done: d(18)).freezeDay, isNull);
  });

  group('questProgress', () {
    test('day count with the completion day', () {
      final p = questProgress(
        quest(QuestKind.train, 2),
        totals([DayTotal(day: d(14), trained: true), DayTotal(day: d(15)), DayTotal(day: d(16), trained: true)]),
        t,
        d(17),
      );
      expect((p.label, p.completedOn, p.fraction), ('2 / 2', d(16), 1.0));
    });
    test('calories: band edges count, today never counts', () {
      final ts = totals([
        DayTotal(day: d(14), meals: 1, kcal: 1800),
        DayTotal(day: d(15), meals: 1, kcal: 2200),
        DayTotal(day: d(16), meals: 1, kcal: 2201),
        DayTotal(day: d(17), meals: 1, kcal: 2000),
      ]);
      final p = questProgress(quest(QuestKind.calories, 3), ts, t, d(17));
      expect((p.label, p.completedOn), ('2 / 3', null));
    });
    test('sleep 420 counts, 419 does not', () {
      final p = questProgress(
        quest(QuestKind.sleep, 2),
        totals([DayTotal(day: d(14), sleepMin: 420), DayTotal(day: d(15), sleepMin: 419)]),
        t,
        d(15),
      );
      expect(p.label, '1 / 2');
    });
    test('steps: total against 7 x N, shown as the average so far', () {
      final p = questProgress(
        quest(QuestKind.steps, 5000),
        totals([DayTotal(day: d(14), steps: 6000), DayTotal(day: d(15), steps: 4000)]),
        t,
        d(15),
      );
      expect((p.label, p.completedOn), ('5,000 / 5,000 a day', null));
    });
    test('cardio km and missing targets', () {
      final p = questProgress(quest(QuestKind.cardio, 11), totals([DayTotal(day: d(14), cardioKm: 11)]), t, d(14));
      expect((p.label, p.completedOn), ('11 / 11 km', d(14)));
      expect(questProgress(quest(QuestKind.protein, 2), {}, null, d(14)).label, '—');
    });
    test('late Sunday log completes last week\'s quest on that Sunday', () {
      final p = questProgress(quest(QuestKind.log, 1), totals([DayTotal(day: d(20), logged: true)]), t, d(22));
      expect(p.completedOn, d(20));
    });
  });

  group('prStats (D-066 rules folded over history)', () {
    WorkoutEntry lift(double kg, {String ex = 'bench press'}) =>
        WorkoutEntry(kind: 'strength', exercise: ex, reps: 5, weightKg: kg);
    WorkoutEntry run(double km, int s) => WorkoutEntry(kind: 'cardio', exercise: 'run', distanceKm: km, durationS: s);
    HistoryWorkout w(int day, List<WorkoutEntry> es) => HistoryWorkout(DateTime.utc(2026, 12, day, 8), es);

    test('first-ever is a baseline, ties are not PRs, 0 kg never counts', () {
      final s = prStats([
        w(1, [lift(60), lift(0, ex: 'push-up')]),
        w(2, [lift(60)]),
        w(3, [lift(62.5)]),
      ], []);
      expect(s.prs, 1);
    });
    test('runs: longest and prorated 5K each count once per workout; totals add up', () {
      final s = prStats([
        w(1, [run(5, 1800)]),
        w(2, [run(6, 2100)]),
      ], []);
      expect(s.prs, 2); // longer run + faster prorated 5K (1750 s)
      expect((s.longestRunKm, s.runKm), (6.0, 11.0));
    });
    test('bodyweight bench: compared with the highest weight in the 30 days before', () {
      final weights = [(DateTime.utc(2026, 11, 20), 82.0), (DateTime.utc(2026, 12, 1), 78.0)];
      expect(
        prStats([
          w(2, [lift(80)]),
        ], weights).bwBench,
        isFalse,
      );
      expect(
        prStats([
          w(2, [lift(82)]),
        ], weights).bwBench,
        isTrue,
      );
      expect(
        prStats([
          w(2, [lift(100)]),
        ], []).bwBench,
        isFalse,
      ); // no weight in the window
    });
  });

  group('newBadges', () {
    Set<String> run({
      Set<String> earned = const {},
      int best = 0,
      int count = 0,
      PrStats? pr,
      Map<DateTime, DayTotal> ts = const {},
      List<Quest> qs = const [],
    }) => newBadges(
      earned: earned,
      anyLog: best > 0,
      bestStreak: best,
      workoutCount: count,
      pr: pr,
      totals: ts,
      targets: t,
      quests: qs,
    );

    test('thresholds and already earned', () {
      expect(run(best: 6), {'first_log'});
      expect(run(best: 7, earned: {'first_log'}), {'streak_7'});
      expect(run(count: 10), {'first_workout', 'workouts_10'});
      expect(run(pr: const PrStats(prs: 10, longestRunKm: 5, runKm: 99.9)), {'first_pr', 'prs_10', 'first_5k'});
    });
    test('full weeks need all 7 days hit', () {
      final week = {
        for (var i = 0; i < 7; i++) d(14 + i): DayTotal(day: d(14 + i), proteinG: 120, sleepMin: 420, waterMl: 2400),
      };
      expect(run(ts: week), {'protein_week', 'sleep_week'});
      final six = Map.of(week)..remove(d(20));
      expect(run(ts: six), isEmpty);
    });
    test('quest badges: first quest, perfect week, and a kind badge only from a badge quest', () {
      final qs = [
        quest(QuestKind.train, 2, done: d(15)),
        quest(QuestKind.log, 2, freeze: true, done: d(16)),
        quest(QuestKind.sleep, 2, done: d(17)),
      ];
      expect(run(qs: qs), {'first_quest', 'perfect_week', 'q_train', 'q_sleep'});
    });
  });

  test('catalogue has the 28 keys of the migration, each once', () {
    expect(badgeCatalogue.length, 28);
    expect(badgeCatalogue.map((b) => b.key).toSet().length, 28);
    expect(badgeCatalogue.map((b) => b.mark).toSet().length, 28);
  });
}
