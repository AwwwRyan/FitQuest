import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:questfit/features/progress/domain/progress.dart';
import 'package:questfit/features/quests/domain/gamification.dart';

DateTime d(String iso) => dateOnly(iso);

void main() {
  test('periods and comparison periods match the cases shared with the Deno tests', () {
    final cases = jsonDecode(File('supabase/functions/progress_cases.json').readAsStringSync()) as List;
    for (final c in cases.cast<Map<String, dynamic>>()) {
      final r = ProgressRange.values.firstWhere((r) => r.api == c['range']);
      final p = periodFor(r, d(c['today'] as String));
      expect((isoDate(p.start), isoDate(p.end)), (c['start'], c['today']), reason: c['note'] as String);
      final cmp = comparisonOf(r, p);
      expect((isoDate(cmp.start), isoDate(cmp.end)), (c['cmp_start'], c['cmp_end']), reason: c['note'] as String);
    }
  });

  test('month bars: weeks inside the month, W6 when the month spans 6 weeks', () {
    // August 2027 starts on a Sunday and ends on a Tuesday: 6 Monday-Sunday weeks.
    final today = d('2027-08-31');
    final bs = bucketsFor(ProgressRange.month, periodFor(ProgressRange.month, today));
    expect(bs.map((b) => b.label), ['W1', 'W2', 'W3', 'W4', 'W5', 'W6']);
    expect((isoDate(bs.first.start), isoDate(bs.first.end)), ('2027-08-01', '2027-08-01'));
    expect((isoDate(bs.last.start), isoDate(bs.last.end)), ('2027-08-30', '2027-08-31'));
  });

  test("food averages leave out today and days without meals", () {
    final today = d('2026-12-23');
    final ts = [
      DayTotal(day: d('2026-12-21'), meals: 3, kcal: 2000, proteinG: 120),
      DayTotal(day: d('2026-12-22')),
      DayTotal(day: today, meals: 1, kcal: 300, proteinG: 10),
    ];
    expect(avgProtein(ts, today).value, 120);
    expect(avgProtein(ts, today).count, 1);
    expect(avgKcal(ts, today).value, 2000);
    final food = foodBars([Bucket('Mon', d('2026-12-21'), d('2026-12-27'))], ts, today);
    expect(food.single.meals, 3);
  });

  test('weight tile: change needs a second entry', () {
    final p = Period(d('2026-12-21'), d('2026-12-23'));
    expect(weightTile([(d('2026-12-22'), 72.0)], p).change, isNull);
    expect(weightTile([(d('2026-12-10'), 72.5), (d('2026-12-22'), 72.3)], p).change, -0.2);
    expect(weightTile([(d('2026-12-10'), 72.5), (d('2026-12-22'), 72.3)], p).since, d('2026-12-10')); // last before
    // Nothing before the period: measured from the period's first entry, and the tile says so.
    final inside = weightTile([(d('2026-12-22'), 72.0), (d('2026-12-23'), 71.8)], p);
    expect([inside.change, inside.since], [-0.2, d('2026-12-22')]);
    expect(weightTile([(d('2026-12-10'), 72.5)], p).latest, isNull);
  });

  test('grid months: Month 1, 3M and 6M end this month, Year is Jan-Dec; data starts early enough', () {
    final today = d('2026-02-10');
    expect(gridMonths(ProgressRange.month, today), [d('2026-02-01')]);
    expect(gridMonths(ProgressRange.m3, today), [d('2025-12-01'), d('2026-01-01'), d('2026-02-01')]);
    expect(gridMonths(ProgressRange.m6, today).first, d('2025-09-01'));
    expect(gridMonths(ProgressRange.m6, today).length, 6);
    final year = gridMonths(ProgressRange.year, today);
    expect([year.first, year.last, year.length], [d('2026-01-01'), d('2026-12-01'), 12]);
    expect(gridFrom(today), d('2025-09-01')); // the 6M months reach back past 1 Jan
    final rows = monthGrid(d('2026-02-01')); // 1 Feb 2026 is a Sunday
    expect(rows.first.take(6), everyElement(isNull));
    expect(rows.expand((r) => r).whereType<DateTime>().length, 28);
  });

  test('labels: signed changes and screen-reader bar text', () {
    expect(signed(2, 'km'), '+2 km');
    expect(signed(-0.24, 'kg'), '−0.2 kg');
    expect(signed(0.01, 'kg'), 'no change');
    final bs = bucketsFor(ProgressRange.week, periodFor(ProgressRange.week, d('2026-12-23')));
    expect(barsLabel('Workouts per day', bs.take(2).toList(), [1, 0], (n) => '$n'), 'Workouts per day: Mon 1, Tue 0');
  });
}
