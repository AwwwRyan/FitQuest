import 'package:flutter_test/flutter_test.dart';
import 'package:questfit/features/body/data/body_repository.dart';
import 'package:questfit/features/body/domain/body.dart';

void main() {
  const ist = 'Asia/Kolkata';
  final tue = DateTime(2026, 12, 22);

  test('water bar: floor of the share, all segments over target, none without a target', () {
    expect(waterSegments(1800, 3000), 7);
    expect(waterSegments(5000, 3000), 12);
    expect(waterSegments(500, null), 0);
  });

  group('sleep night (D-088, D-091)', () {
    test('bed before midnight is on the day before the wake day', () {
      final (n, err) = buildNight(zone: ist, day: tue, bed: (23, 40), wake: (6, 50), now: DateTime.utc(2027));
      expect(err, isNull);
      expect(n!.day, tue);
      expect(n.bedAt, DateTime.utc(2026, 12, 21, 18, 10)); // 23:40 IST Monday
      expect(n.wakeAt, DateTime.utc(2026, 12, 22, 1, 20)); // 06:50 IST Tuesday
      expect(n.length, const Duration(hours: 7, minutes: 10));
    });

    test('bed after midnight stays on the wake day', () {
      final (n, _) = buildNight(zone: ist, day: tue, bed: (1, 15), wake: (8, 0), now: DateTime.utc(2027));
      expect(n!.length, const Duration(hours: 6, minutes: 45));
    });

    test('same times, over 16 h and a future wake time are refused', () {
      expect(buildNight(zone: ist, day: tue, bed: (7, 0), wake: (7, 0), now: DateTime.utc(2027)).$2, isNotNull);
      expect(buildNight(zone: ist, day: tue, bed: (12, 0), wake: (7, 0), now: DateTime.utc(2027)).$2, isNotNull);
      expect(
        buildNight(zone: ist, day: tue, bed: (23, 0), wake: (7, 0), now: DateTime.utc(2026, 12, 22)).$2,
        isNotNull,
      );
    });

    test('a DST night is measured from the instants', () {
      // Europe/London clocks go back at 02:00 on 2026-10-25: 23:00 to 07:00 is 9 h.
      final (n, _) = buildNight(
        zone: 'Europe/London',
        day: DateTime(2026, 10, 25),
        bed: (23, 0),
        wake: (7, 0),
        now: DateTime.utc(2027),
      );
      expect(n!.length, const Duration(hours: 9));
    });

    test('Health Connect prefill: longest 3-16 h session ending today; naps ignored', () {
      final night = (start: DateTime.utc(2026, 12, 21, 18), end: DateTime.utc(2026, 12, 22, 1));
      final nap = (start: DateTime.utc(2026, 12, 22, 9), end: DateTime.utc(2026, 12, 22, 9, 40));
      final yesterday = (start: DateTime.utc(2026, 12, 20, 18), end: DateTime.utc(2026, 12, 21, 1));
      expect(pickNight([nap, night, yesterday], ist, tue), night);
      expect(pickNight([nap], ist, tue), isNull);
    });
  });

  test('weight bars: latest entry per ISO week, gaps, change from the oldest bar', () {
    final today = DateTime(2026, 12, 23); // Wednesday
    final bars = weightBars(
      [
        (at: DateTime.utc(2026, 12, 22, 3), kg: 75.0),
        (at: DateTime.utc(2026, 12, 21, 3), kg: 75.4), // same week, older
        (at: DateTime.utc(2026, 12, 2, 3), kg: 76.0), // 3 weeks ago
        (at: DateTime.utc(2026, 10, 1, 3), kg: 80.0), // too old
      ],
      ist,
      today,
    );
    expect(bars, [null, null, 76.0, null, null, 75.0]);
    expect(weightChange(bars), -1.0);
    expect(weightChange([null, null, null, null, null, 75.0]), isNull);
  });

  test('activity rows never carry a column that was not read (D-091: no null over history)', () {
    final batches = activityBatches('u', [
      (day: DateTime(2026, 12, 21), steps: 5000, kcal: 200),
      (day: DateTime(2026, 12, 22), steps: 4000, kcal: null), // calories permission removed
      (day: DateTime(2026, 12, 23), steps: null, kcal: null), // nothing read: not sent
    ]);
    expect(batches.length, 2);
    final stepsOnly = batches.firstWhere((b) => b.single['day'] == '2026-12-22').single;
    expect(stepsOnly.containsKey('active_kcal'), isFalse);
    expect(stepsOnly['steps'], 4000);
    expect(batches.expand((b) => b).any((r) => r['day'] == '2026-12-23'), isFalse);
  });

  test('sync covers the last 30 days, oldest first', () {
    final d = syncDays(DateTime(2026, 12, 23));
    expect(d.length, 30);
    expect(d.first, DateTime(2026, 11, 24));
    expect(d.last, DateTime(2026, 12, 23));
  });

  test('session mapping and distance', () {
    expect(sessionExercise('RUNNING_TREADMILL'), 'run');
    expect(sessionExercise('STRENGTH_TRAINING'), isNull);
    expect(sessionExercise('YOGA'), isNull);
    expect(metresToKm(5234), 5.23);
    expect(metresToKm(3), isNull);
    expect(metresToKm(null), isNull);
  });
}
