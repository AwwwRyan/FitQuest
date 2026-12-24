import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/time.dart';
import '../../auth/data/auth_repository.dart';
import '../../body/data/body_repository.dart';
import '../../body/data/health_sync.dart';
import '../../food/data/food_repository.dart';
import '../../profile/data/profile_repository.dart';
import '../../profile/domain/targets.dart';
import '../../workout/data/workout_repository.dart';
import '../../workout/domain/workout.dart';
import '../domain/gamification.dart';

part 'quest_repository.g.dart';

class QuestRepository {
  QuestRepository(this._c);
  final SupabaseClient _c;

  Future<List<DateTime>> logDays() async {
    final r = await _c.rpc('log_days');
    return [for (final d in (r as List? ?? [])) dateOnly(d as String)];
  }

  Future<List<DayTotal>> dayTotals(DateTime from, DateTime to) async {
    final r = await _c.rpc('day_totals', params: {'p_from': isoDate(from), 'p_to': isoDate(to)});
    return [for (final row in r as List) DayTotal.fromRow(row as Map<String, dynamic>)];
  }

  /// Quests from [since] on, plus every completed quest (rewards and badges can always be re-derived).
  Future<List<Quest>> quests(String uid, DateTime since, String zone) async {
    final rows = await _c
        .from('quests')
        .select('week_start, slot, kind, target, last, why, reward, completed_on, created_at')
        .eq('user_id', uid)
        .or('week_start.gte.${isoDate(since)},completed_on.not.is.null')
        .order('week_start', ascending: true)
        .order('slot', ascending: true);
    return [for (final r in rows) Quest.fromRow(r, (t) => localDateOf(zone, t))];
  }

  Future<Map<String, DateTime>> badges(String uid) async {
    final rows = await _c.from('badges').select('badge, earned_on').eq('user_id', uid);
    return {for (final r in rows) r['badge'] as String: dateOnly(r['earned_on'] as String)};
  }

  /// Writes completed_on once; true when this call changed the row (the database refuses a second write).
  // shortcut: the app writes its own completions and badges (RLS limits it to the user's rows); move server-side before friends or leaderboards (D-101).
  Future<bool> markDone(String uid, Quest q, DateTime day) async {
    final rows = await _c
        .from('quests')
        .update({'completed_on': isoDate(day)})
        .eq('user_id', uid)
        .eq('week_start', isoDate(q.weekStart))
        .eq('slot', q.slot)
        .isFilter('completed_on', null)
        .select('slot');
    return rows.isNotEmpty;
  }

  /// Inserts badges, ignoring ones already there. Returns the keys this call added.
  Future<Set<String>> award(String uid, Set<String> keys, DateTime day) async {
    if (keys.isEmpty) return {};
    final rows = await _c
        .from('badges')
        .upsert(
          [
            for (final k in keys) {'user_id': uid, 'badge': k, 'earned_on': isoDate(day)},
          ],
          onConflict: 'user_id,badge',
          ignoreDuplicates: true,
        )
        .select('badge');
    return {for (final r in rows) r['badge'] as String};
  }

  Future<void> generate(Targets? t) => _c.functions.invoke(
    'weekly-quests',
    body: {
      if (t != null) 'targets': {'kcal': t.kcal, 'protein_g': t.proteinG, 'water_ml': t.waterMl},
    },
  );

  /// Every workout with its entries, oldest first, in pages so the 1000-row cap never cuts it.
  Future<List<HistoryWorkout>> history(String uid) async {
    const page = 200;
    final out = <HistoryWorkout>[];
    for (var from = 0; ; from += page) {
      final rows = await _c
          .from('workouts')
          .select('performed_at, workout_entries(kind, exercise, reps, weight_kg, distance_km, duration_s)')
          .eq('user_id', uid)
          .order('performed_at', ascending: true)
          .order('created_at', ascending: true)
          .order('id', ascending: true)
          .range(from, from + page - 1);
      for (final r in rows) {
        out.add(
          HistoryWorkout(DateTime.parse(r['performed_at'] as String), [
            for (final e in (r['workout_entries'] as List? ?? [])) WorkoutEntry.fromJson(e as Map<String, dynamic>),
          ]),
        );
      }
      if (rows.length < page) return out;
    }
  }

  Future<List<(DateTime, double)>> weights(String uid) async {
    const page = 1000;
    final out = <(DateTime, double)>[];
    for (var from = 0; ; from += page) {
      final rows = await _c
          .from('weight_entries')
          .select('measured_at, weight_kg')
          .eq('user_id', uid)
          .order('measured_at', ascending: true)
          .order('id', ascending: true)
          .range(from, from + page - 1);
      out.addAll([
        for (final r in rows) (DateTime.parse(r['measured_at'] as String), (r['weight_kg'] as num).toDouble()),
      ]);
      if (rows.length < page) return out;
    }
  }
}

@Riverpod(keepAlive: true)
QuestRepository questRepository(Ref ref) => QuestRepository(ref.watch(supabaseProvider));

class Gamification {
  const Gamification({
    required this.streak,
    required this.week,
    required this.quests,
    required this.progress,
    required this.badges,
    this.questsFailed = false,
    this.newlyDone = const [],
    this.newlyEarned = const {},
    this.freezeNotice,
    this.today,
    this.trainedDays = const {},
  });
  final StreakResult streak;
  final DateTime week; // Monday of this quest week
  final List<Quest> quests; // this week's, by slot
  final Map<int, QuestProgress> progress; // by slot
  final Map<String, DateTime> badges; // earned
  final bool questsFailed;
  final List<Quest> newlyDone; // completions written by this load
  final Set<String> newlyEarned; // badges added by this load
  final DateTime? freezeNotice;
  final DayTotal? today; // today's totals: reminders and widgets (D-115)
  final Set<DateTime> trainedDays; // this month at least: the calendar widget
}

/// Process memory for the provider: which weeks were already generated, and the workout history cache.
class GameMemo {
  final tried = <String>{}; // "uid|week"
  final generating = <String, Future<void>>{}; // "uid|week" -> the weekly-quests request
  Object? historyKey;
  PrStats? pr;
}

@Riverpod(keepAlive: true)
GameMemo gameMemo(Ref ref) => GameMemo();

const freezeSeenKey = 'freeze_seen_';

/// Streak, quests and badges for the signed-in user (ARCHITECTURE.md "Gamification").
@Riverpod(keepAlive: true)
Future<Gamification?> gamification(Ref ref) async {
  final uid = ref.watch(authSessionProvider).value?.user.id;
  final zone = ref.watch(profileProvider.select((p) => p.value?.timezone));
  if (uid == null || zone == null) return null;
  // Any log save or delete refreshes these, so a log refreshes the game state.
  ref.watch(todayMealsProvider);
  ref.watch(recentMealsProvider);
  ref.watch(todayWaterProvider);
  ref.watch(lastNightProvider);
  ref.watch(latestWeightProvider);
  final workouts = ref.watch(recentWorkoutsProvider);
  final sync = ref.watch(healthAutoSyncProvider);
  final targets = ref.watch(targetsProvider);
  final targetsReady = !ref.watch(profileProvider).isLoading && !ref.watch(latestWeightProvider).isLoading;
  final repo = ref.read(questRepositoryProvider);
  final memo = ref.read(gameMemoProvider);

  Future<Gamification> load({required bool mayGenerate}) async {
    final today = todayIn(zone);
    final week = mondayOf(today);
    // 28 days before this week, and at least the whole month (the workout calendar widget).
    final monthStart = DateTime(today.year, today.month);
    final windowStart = addDays(week, -28).isBefore(monthStart) ? addDays(week, -28) : monthStart;
    final (logDays, totalsList, quests, earned, count) = await (
      repo.logDays(),
      repo.dayTotals(windowStart, today),
      repo.quests(uid, windowStart, zone),
      repo.badges(uid),
      ref.read(workoutRepositoryProvider).count(uid),
    ).wait;
    final totals = {for (final t in totalsList) t.day: t};

    // Completions first (in memory, then written), so the replay and badges see them.
    var allWritesOk = true;
    final newlyDone = <Quest>[];
    final updated = <Quest>[];
    for (final q in quests) {
      if (q.completedOn == null && !q.weekStart.isBefore(windowStart)) {
        final day = questProgress(q, totals, targets, today).completedOn;
        if (day != null) {
          final dq = q.done(day);
          updated.add(dq);
          try {
            if (await repo.markDone(uid, q, day)) newlyDone.add(dq);
          } catch (e) {
            allWritesOk = false;
            debugPrint('markDone failed: $e');
          }
          continue;
        }
      }
      updated.add(q);
    }

    final streak = replayStreak(logDays, [for (final q in updated) ?q.freezeDay], today);

    PrStats? pr;
    if (historyBadges.any((k) => !earned.containsKey(k))) {
      if (memo.pr == null || !identical(memo.historyKey, workouts.value)) {
        final (h, w) = await (repo.history(uid), repo.weights(uid)).wait;
        memo
          ..pr = prStats(h, w)
          ..historyKey = workouts.value;
      }
      pr = memo.pr;
    }
    final want = newBadges(
      earned: earned.keys.toSet(),
      anyLog: logDays.isNotEmpty,
      bestStreak: streak.best,
      workoutCount: count,
      pr: pr,
      totals: totals,
      targets: targets,
      quests: updated,
    );
    var added = <String>{};
    try {
      added = await repo.award(uid, want, today);
    } catch (e) {
      allWritesOk = false;
      debugPrint('award failed: $e');
    }
    final badges = {...earned, for (final k in added) k: today};

    var thisWeek = [
      for (final q in updated)
        if (q.weekStart == week) q,
    ];
    var failed = false;
    final key = '$uid|${isoDate(week)}';
    if (thisWeek.isEmpty && mayGenerate) {
      var job = memo.generating[key];
      if (job == null && allWritesOk && targetsReady && !sync.isLoading && !memo.tried.contains(key)) {
        memo.tried.add(key);
        job = memo.generating[key] = repo.generate(targets);
      }
      if (job != null) {
        // A rebuild while the request runs waits for the same request instead of reporting a failure.
        try {
          await job;
          return load(mayGenerate: false); // mid-week quests may already be met
        } catch (e) {
          debugPrint('weekly-quests failed: $e');
          failed = true;
        }
      } else if (memo.tried.contains(key)) {
        failed = true; // tried in this process and still nothing: show Retry
      }
    } else if (thisWeek.isEmpty) {
      failed = true;
    }

    // Freeze message: newest frozen day only; the newest is always stored so old ones never replay.
    DateTime? notice;
    if (streak.frozenDays.isNotEmpty) {
      final prefs = SharedPreferencesAsync();
      final seen = await prefs.getString('$freezeSeenKey$uid');
      notice = freezeNotice(streak, today, seen == null ? null : dateOnly(seen));
      await prefs.setString('$freezeSeenKey$uid', isoDate(streak.frozenDays.last));
    }

    thisWeek = [...thisWeek]..sort((a, b) => a.slot.compareTo(b.slot));
    return Gamification(
      streak: streak,
      week: week,
      quests: thisWeek,
      progress: {for (final q in thisWeek) q.slot: questProgress(q, totals, targets, today)},
      badges: badges,
      questsFailed: failed,
      newlyDone: newlyDone,
      newlyEarned: added,
      freezeNotice: notice,
      today: totals[today],
      trainedDays: {for (final t in totalsList) if (t.trained) t.day},
    );
  }

  return load(mayGenerate: true);
}

/// Retry from the Quests error state: allow another generate for this week.
void retryQuests(WidgetRef ref) {
  ref.read(gameMemoProvider)
    ..tried.clear()
    ..generating.clear();
  ref.invalidate(gamificationProvider);
}
