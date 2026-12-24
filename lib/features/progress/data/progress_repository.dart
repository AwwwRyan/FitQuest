import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/time.dart';
import '../../auth/data/auth_repository.dart';
import '../../body/data/body_repository.dart';
import '../../food/data/food_repository.dart';
import '../../profile/data/profile_repository.dart';
import '../../profile/domain/targets.dart';
import '../../quests/data/quest_repository.dart';
import '../../quests/domain/gamification.dart';
import '../../workout/data/workout_repository.dart';
import '../domain/progress.dart';

part 'progress_repository.g.dart';

class ProgressError implements Exception {
  const ProgressError(this.message, {this.proRequired = false});
  final String message;
  final bool proRequired; // 402: this week's free AI tries are used (D-117)
  @override
  String toString() => message;
}

class Summary {
  const Summary(this.insights, this.createdAt);
  final List<String> insights;
  final DateTime createdAt;
  factory Summary.fromRow(Map<String, dynamic> r) =>
      Summary((r['insights'] as List).cast<String>(), DateTime.parse(r['created_at'] as String));
}

class ProgressRepository {
  ProgressRepository(this._c);
  final SupabaseClient _c;

  Future<Summary?> summary(String uid, ProgressRange r, DateTime periodStart) async {
    final row = await _c
        .from('summaries')
        .select('insights, created_at')
        .eq('user_id', uid)
        .eq('range', r.api)
        .eq('period_start', isoDate(periodStart))
        .maybeSingle();
    return row == null ? null : Summary.fromRow(row);
  }

  Future<Summary> summarise(ProgressRange r, Targets? t) async {
    try {
      final res = await _c.functions.invoke(
        'progress-summary',
        body: {
          'range': r.api,
          if (t != null) 'targets': {'kcal': t.kcal, 'protein_g': t.proteinG, 'water_ml': t.waterMl},
        },
      );
      return Summary.fromRow(res.data as Map<String, dynamic>);
    } on FunctionException catch (e) {
      final d = e.details;
      final msg = d is Map && d['error'] is Map ? (d['error'] as Map)['message'] as String? : null;
      throw ProgressError(msg ?? "We couldn't write a summary right now. Try again later.", proRequired: e.status == 402);
    } catch (_) {
      throw const ProgressError("We couldn't reach the server. Check your connection and try again.");
    }
  }
}

@Riverpod(keepAlive: true)
ProgressRepository progressRepository(Ref ref) => ProgressRepository(ref.watch(supabaseProvider));

/// The selected range, kept for the app session (DESIGN.md "Progress").
@Riverpod(keepAlive: true)
class ProgressRangeSetting extends _$ProgressRangeSetting {
  @override
  ProgressRange build() => ProgressRange.week;
  void set(ProgressRange r) => state = r;
}

class ProgressData {
  const ProgressData({
    required this.range,
    required this.today,
    required this.period,
    required this.comparison,
    required this.current,
    required this.previous,
    required this.grid,
    required this.weights,
  });
  final ProgressRange range;
  final DateTime today;
  final Period period, comparison;
  final List<DayTotal> current, previous;
  final Map<DateTime, DayTotal> grid; // gridFrom(today)..today
  final List<(DateTime, double)> weights; // (local day, kg), oldest first
}

/// Every day any range, its comparison or the grid can show, read once when Progress opens so
/// switching range never waits on the network (CALCULATIONS.md "Progress").
@riverpod
Future<({DateTime today, Map<DateTime, DayTotal> days, List<(DateTime, double)> weights})?> progressDays(
  Ref ref,
) async {
  final uid = ref.watch(authSessionProvider).value?.user.id;
  final zone = ref.watch(profileProvider.select((p) => p.value?.timezone));
  if (uid == null || zone == null) return null;
  // Any log save or delete refreshes Progress, as it does the game state.
  ref.watch(todayMealsProvider);
  ref.watch(recentMealsProvider);
  ref.watch(todayWaterProvider);
  ref.watch(lastNightProvider);
  ref.watch(latestWeightProvider);
  ref.watch(recentWorkoutsProvider);
  final repo = ref.read(questRepositoryProvider);
  final today = todayIn(zone);
  final from = [
    gridFrom(today),
    for (final r in ProgressRange.values) comparisonOf(r, periodFor(r, today)).start,
  ].reduce((a, b) => a.isBefore(b) ? a : b);
  // day_totals takes at most 400 days a call; a year and the year before need two.
  // shortcut: reads every weight entry; read weights by date if that list gets long.
  final (parts, weights) = await (
    [
      for (var s = from; !s.isAfter(today); s = addDays(s, 400))
        repo.dayTotals(s, addDays(s, 399).isAfter(today) ? today : addDays(s, 399)),
    ].wait,
    repo.weights(uid),
  ).wait;
  return (
    today: today,
    days: {for (final t in parts.expand((p) => p)) t.day: t},
    weights: [for (final (at, kg) in weights) (localDateOf(zone, at), kg)],
  );
}

/// Totals for the range and the period before it, plus the workout grid, cut from [progressDays].
@riverpod
Future<ProgressData?> progress(Ref ref, ProgressRange range) async {
  final d = await ref.watch(progressDaysProvider.future);
  if (d == null) return null;
  final period = periodFor(range, d.today), cmp = comparisonOf(range, period);
  List<DayTotal> within(DateTime a, DateTime b) => [
    for (final t in d.days.values)
      if (!t.day.isBefore(a) && !t.day.isAfter(b)) t,
  ];
  final gridStart = gridFrom(d.today);
  return ProgressData(
    range: range,
    today: d.today,
    period: period,
    comparison: cmp,
    current: within(period.start, period.end),
    previous: within(cmp.start, cmp.end),
    grid: {for (final t in within(gridStart, d.today)) t.day: t},
    weights: d.weights,
  );
}

/// Lift and run bests over all workouts. Shares gamification's cached fold (GameMemo), so the
/// history is read once per workouts change; weights are read too so the cached bench rule stays right.
@riverpod
Future<PrStats?> personalRecords(Ref ref) async {
  final uid = ref.watch(authSessionProvider).value?.user.id;
  if (uid == null) return null;
  final workouts = ref.watch(recentWorkoutsProvider);
  final memo = ref.read(gameMemoProvider);
  if (memo.pr != null && identical(memo.historyKey, workouts.value)) return memo.pr;
  final repo = ref.read(questRepositoryProvider);
  final (h, w) = await (repo.history(uid), repo.weights(uid)).wait;
  memo
    ..pr = prStats(h, w)
    ..historyKey = workouts.value;
  return memo.pr;
}

/// The saved summary for this range and period; null when there is none or it can't be read.
@riverpod
Future<Summary?> progressSummary(Ref ref, ProgressRange range) async {
  final uid = ref.watch(authSessionProvider).value?.user.id;
  final zone = ref.watch(profileProvider.select((p) => p.value?.timezone));
  if (uid == null || zone == null) return null;
  try {
    return await ref.read(progressRepositoryProvider).summary(uid, range, periodFor(range, todayIn(zone)).start);
  } catch (e) {
    debugPrint('summary read failed: $e');
    return null; // the rest of Progress still works
  }
}
