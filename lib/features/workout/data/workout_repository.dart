import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../auth/data/auth_repository.dart';
import '../domain/exercises.dart';
import '../domain/workout.dart';

part 'workout_repository.g.dart';

/// A failure with a message that is safe to show the user.
class WorkoutError implements Exception {
  const WorkoutError(this.message, {this.proRequired = false});
  final String message;
  final bool proRequired; // 402: this week's free AI tries are used (D-117)
  @override
  String toString() => message;
}

class WorkoutRepository {
  WorkoutRepository(this._c);
  final SupabaseClient _c;

  Future<ParsedWorkout> parse(String text) async {
    try {
      final r = await _c.functions.invoke('parse-workout', body: {'text': text.trim()});
      final d = r.data as Map<String, dynamic>;
      final ai = (d['ai'] as Map?) ?? {};
      return ParsedWorkout(
        title: d['title'] as String?,
        entries: (d['entries'] as List).cast<Map<String, dynamic>>().map(WorkoutEntry.fromJson).toList(),
        provider: ai['provider'] as String?,
        model: ai['model'] as String?,
        freeLeft: d['free_left'] as int?,
      );
    } on FunctionException catch (e) {
      final d = e.details;
      final msg = d is Map && d['error'] is Map ? (d['error'] as Map)['message'] as String? : null;
      throw WorkoutError(msg ?? "We couldn't read that workout. Try again or enter it by hand.", proRequired: e.status == 402);
    } catch (_) {
      throw const WorkoutError("We couldn't reach the server. Check your connection and try again.");
    }
  }

  /// Bests from before this workout is saved, for PR detection. Lifts: the heaviest set per
  /// exercise being logged. Runs: recent run entries.
  // shortcut: run history capped at 500 entries; lifts one query per exercise. Move to a SQL view if it gets slow.
  Future<({Map<String, double> lifts, RunBests runs})> bestsBefore(
    String userId,
    List<WorkoutEntry> fresh, {
    required String exceptWorkoutId,
  }) async {
    final keys = {
      for (final e in fresh)
        if (e.isStrength) exerciseKey(e.exercise),
    };
    final lifts = <String, double>{};
    for (final k in keys) {
      final rows = await _c
          .from('workout_entries')
          .select('weight_kg')
          .eq('user_id', userId)
          .eq('kind', 'strength')
          .neq('workout_id', exceptWorkoutId) // a retry must not compare the workout with itself
          .eq('exercise_key', k)
          .gt('weight_kg', 0)
          .order('weight_kg', ascending: false)
          .limit(1);
      if (rows.isNotEmpty) lifts[k] = (rows.first['weight_kg'] as num).toDouble();
    }
    var runs = const RunBests();
    if (fresh.any((e) => !e.isStrength && exerciseKey(e.exercise) == 'run')) {
      final rows = await _c
          .from('workout_entries')
          .select('kind, exercise, distance_km, duration_s')
          .eq('user_id', userId)
          .eq('kind', 'cardio')
          .eq('exercise_key', 'run')
          .neq('workout_id', exceptWorkoutId)
          .order('distance_km', ascending: false)
          .limit(500);
      runs = RunBests.from(rows.map(WorkoutEntry.fromJson));
    }
    return (lifts: lifts, runs: runs);
  }

  // shortcut: not one transaction; upsert + replace entries makes a retry after a half-failed save safe. Move to an RPC if a half-saved workout is ever seen.
  Future<void> save(String userId, Workout w, {String? provider, String? model}) async {
    await _c.from('workouts').upsert({
      'id': w.id,
      'user_id': userId,
      'performed_at': w.performedAt.toUtc().toIso8601String(),
      'title': (w.title ?? '').trim().isEmpty ? null : w.title!.trim(),
      'raw_text': (w.rawText ?? '').trim().isEmpty ? null : w.rawText!.trim(),
      'ai_provider': provider,
      'ai_model': model,
      'source_id': w.sourceId,
    });
    try {
      await _c.from('workout_entries').delete().eq('workout_id', w.id);
      await _c.from('workout_entries').insert([
        for (var i = 0; i < w.entries.length; i++) w.entries[i].toRow(w.id, userId, i),
      ]);
    } catch (_) {
      try {
        await _c.from('workouts').delete().eq('id', w.id);
      } catch (_) {} // a retry upserts the same id, so a leftover row is repaired
      rethrow;
    }
  }

  Future<List<Workout>> recent(String userId, {int limit = 5}) async {
    final rows = await _c
        .from('workouts')
        .select('*, workout_entries(*)')
        .eq('user_id', userId)
        .order('performed_at', ascending: false)
        .limit(limit);
    return rows.map(Workout.fromRow).toList();
  }

  Future<void> delete(String id) => _c.from('workouts').delete().eq('id', id);

  /// All workouts ever logged (a HEAD request: no rows are sent).
  Future<int> count(String userId) => _c.from('workouts').count().eq('user_id', userId);

  /// Which of these Health Connect session ids are already saved as workouts.
  Future<Set<String>> addedSources(String userId, List<String> ids) async {
    if (ids.isEmpty) return {};
    final rows = await _c.from('workouts').select('source_id').eq('user_id', userId).inFilter('source_id', ids);
    return {for (final r in rows) r['source_id'] as String};
  }

  Future<List<WorkoutTemplate>> templates(String userId) async {
    final rows = await _c
        .from('workout_templates')
        .select()
        .eq('user_id', userId)
        .order('created_at', ascending: false);
    return rows.map(WorkoutTemplate.fromRow).toList();
  }

  Future<void> saveTemplate(String userId, String title, String rawText) =>
      _c.from('workout_templates').insert({'user_id': userId, 'title': title.trim(), 'raw_text': rawText.trim()});

  Future<void> deleteTemplate(String id) => _c.from('workout_templates').delete().eq('id', id);

  // ---------------------------------------------------------------- weekly plan (D-070)

  Future<List<PlanDay>> planDays(String userId) async {
    final rows = await _c.from('plan_days').select().eq('user_id', userId).order('weekday', ascending: true);
    return rows.map(PlanDay.fromRow).toList();
  }

  Future<void> savePlanDay(String userId, PlanDay d) =>
      _c.from('plan_days').upsert({...d.toRow(userId), 'updated_at': DateTime.now().toUtc().toIso8601String()});

  Future<void> deletePlanDay(String userId, int weekday) =>
      _c.from('plan_days').delete().eq('user_id', userId).eq('weekday', weekday);

  /// Replace the whole week. Upsert first, then clear the other days, so a failure part-way
  /// never leaves the user with an empty week.
  Future<void> applyPlan(String userId, List<PlanDay> days) async {
    final now = DateTime.now().toUtc().toIso8601String();
    await _c.from('plan_days').upsert([
      for (final d in days) {...d.toRow(userId), 'updated_at': now},
    ]);
    final keep = {for (final d in days) d.weekday};
    final drop = [
      for (var w = 1; w <= 7; w++)
        if (!keep.contains(w)) w,
    ];
    if (drop.isNotEmpty) await _c.from('plan_days').delete().eq('user_id', userId).inFilter('weekday', drop);
  }
}

@Riverpod(keepAlive: true)
WorkoutRepository workoutRepository(Ref ref) => WorkoutRepository(ref.watch(supabaseProvider));

@Riverpod(keepAlive: true)
Future<List<Workout>> recentWorkouts(Ref ref) async {
  final uid = ref.watch(authSessionProvider).value?.user.id;
  return uid == null ? [] : ref.watch(workoutRepositoryProvider).recent(uid);
}

/// Profile stat; re-reads whenever the recent list is refreshed (save and delete both do that).
@riverpod
Future<int> workoutCount(Ref ref) async {
  ref.watch(recentWorkoutsProvider);
  final uid = ref.watch(authSessionProvider).value?.user.id;
  return uid == null ? 0 : ref.watch(workoutRepositoryProvider).count(uid);
}

@Riverpod(keepAlive: true)
Future<List<PlanDay>> planDays(Ref ref) async {
  final uid = ref.watch(authSessionProvider).value?.user.id;
  return uid == null ? [] : ref.watch(workoutRepositoryProvider).planDays(uid);
}
