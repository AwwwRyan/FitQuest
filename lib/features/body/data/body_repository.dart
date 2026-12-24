import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/time.dart';
import '../../auth/data/auth_repository.dart';
import '../../profile/data/profile_repository.dart';
import '../domain/body.dart';

part 'body_repository.g.dart';

class WaterEntry {
  const WaterEntry(this.id, this.ml);
  final String id;
  final int ml;
}

/// Water, sleep, weight history and Health Connect day totals (Phase 5). RLS limits every query
/// to the signed-in user; the user id filters only keep the queries on the index.
class BodyRepository {
  BodyRepository(this._c);
  final SupabaseClient _c;

  Future<List<WaterEntry>> water(String uid, String zone, DateTime day) async {
    final (from, to) = dayRangeUtc(zone, day);
    final rows = await _c
        .from('water_entries')
        .select('id, ml')
        .eq('user_id', uid)
        .gte('logged_at', from.toIso8601String())
        .lt('logged_at', to.toIso8601String());
    return [for (final r in rows) WaterEntry(r['id'] as String, r['ml'] as int)];
  }

  /// Returns the new entry's id, for Undo.
  Future<String> addWater(String uid, int ml) async {
    final row = await _c.from('water_entries').insert({'user_id': uid, 'ml': ml}).select('id').single();
    return row['id'] as String;
  }

  Future<void> deleteWater(String id) => _c.from('water_entries').delete().eq('id', id);

  Future<SleepNight?> sleep(String uid, DateTime day) async {
    final row = await _c.from('sleep_entries').select().eq('user_id', uid).eq('day', dateStr(day)).maybeSingle();
    return row == null ? null : SleepNight.fromRow(row);
  }

  Future<void> saveSleep(String uid, SleepNight n) => _c.from('sleep_entries').upsert(n.toRow(uid));

  /// Weight entries of the last ~6 weeks, for the trend bars.
  Future<List<({DateTime at, double kg})>> weights(String uid, DateTime since) async {
    final rows = await _c
        .from('weight_entries')
        .select('weight_kg, measured_at')
        .eq('user_id', uid)
        .gte('measured_at', since.toUtc().toIso8601String())
        .order('measured_at', ascending: true);
    return [
      for (final r in rows)
        (at: DateTime.parse(r['measured_at'] as String).toUtc(), kg: (r['weight_kg'] as num).toDouble()),
    ];
  }

  Future<({int? steps, int? kcal})?> activity(String uid, DateTime day) async {
    final r = await _c
        .from('activity_days')
        .select('steps, active_kcal')
        .eq('user_id', uid)
        .eq('day', dateStr(day))
        .maybeSingle();
    return r == null ? null : (steps: r['steps'] as int?, kcal: r['active_kcal'] as int?);
  }

  /// Sends only the columns that were read (D-091): a missing permission never erases history.
  Future<void> saveActivity(String uid, List<({DateTime day, int? steps, int? kcal})> days) async {
    for (final batch in activityBatches(uid, days)) {
      await _c.from('activity_days').upsert(batch, defaultToNull: false);
    }
  }
}

/// Activity rows grouped by the columns they carry. Rows with different columns can't share one
/// upsert (a missing key would become null and erase a stored total), and a day with nothing
/// read is not sent at all.
List<List<Map<String, Object>>> activityBatches(String uid, List<({DateTime day, int? steps, int? kcal})> days) {
  final groups = <String, List<Map<String, Object>>>{};
  for (final d in days) {
    if (d.steps == null && d.kcal == null) continue;
    final row = <String, Object>{
      'user_id': uid,
      'day': dateStr(d.day),
      if (d.steps != null) 'steps': d.steps!,
      if (d.kcal != null) 'active_kcal': d.kcal!,
    };
    groups.putIfAbsent(row.keys.join(','), () => []).add(row);
  }
  return groups.values.toList();
}

@Riverpod(keepAlive: true)
BodyRepository bodyRepository(Ref ref) => BodyRepository(ref.watch(supabaseProvider));

/// The signed-in user's id and profile zone, or null before both are known.
({String uid, String zone})? _who(Ref ref) {
  final uid = ref.watch(authSessionProvider).value?.user.id;
  final zone = ref.watch(profileProvider.select((p) => p.value?.timezone)); // other profile edits don't reload
  return uid == null || zone == null ? null : (uid: uid, zone: zone);
}

@riverpod
Future<List<WaterEntry>> todayWater(Ref ref) async {
  final w = _who(ref);
  return w == null ? [] : ref.watch(bodyRepositoryProvider).water(w.uid, w.zone, todayIn(w.zone));
}

@riverpod
Future<SleepNight?> lastNight(Ref ref) async {
  final w = _who(ref);
  return w == null ? null : ref.watch(bodyRepositoryProvider).sleep(w.uid, todayIn(w.zone));
}

@riverpod
Future<List<double?>> weightTrend(Ref ref) async {
  final w = _who(ref);
  if (w == null) return List.filled(6, null);
  final today = todayIn(w.zone);
  final since = DateTime(today.year, today.month, today.day - 7 * 6 - 1);
  final entries = await ref.watch(bodyRepositoryProvider).weights(w.uid, since);
  return weightBars(entries, w.zone, today);
}

@riverpod
Future<({int? steps, int? kcal})?> todayActivity(Ref ref) async {
  final w = _who(ref);
  return w == null ? null : ref.watch(bodyRepositoryProvider).activity(w.uid, todayIn(w.zone));
}
