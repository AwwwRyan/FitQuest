import '../../../core/time.dart';

/// Body rules (Phase 5, D-087..D-091). Pure functions; dates are date-only `DateTime`s in the
/// profile time zone, instants are UTC.

/// Filled segments of the water bar: floor(total × ml / target), all of them when over target.
int waterSegments(int ml, int? targetMl, {int total = 12}) {
  if (targetMl == null || targetMl <= 0 || ml <= 0) return 0;
  return (total * ml ~/ targetMl).clamp(0, total);
}

class SleepNight {
  const SleepNight({required this.day, required this.bedAt, required this.wakeAt, this.rested});
  final DateTime day; // wake-up date, profile time zone (D-088)
  final DateTime bedAt, wakeAt; // UTC
  final int? rested; // 1-5

  Duration get length => wakeAt.difference(bedAt);

  Map<String, dynamic> toRow(String userId) => {
        'user_id': userId,
        'day': dateStr(day),
        'bed_at': bedAt.toUtc().toIso8601String(),
        'wake_at': wakeAt.toUtc().toIso8601String(),
        'rested': rested,
      };

  factory SleepNight.fromRow(Map<String, dynamic> r) => SleepNight(
        day: DateTime.parse(r['day'] as String),
        bedAt: DateTime.parse(r['bed_at'] as String).toUtc(),
        wakeAt: DateTime.parse(r['wake_at'] as String).toUtc(),
        rested: r['rested'] as int?,
      );
}

const maxNight = Duration(hours: 16);

/// Builds the night that ended on [day] from two wall-clock times in [zone]. Woke is on [day];
/// Bed is on the day before when its clock time is at or after Woke's (D-091).
/// Returns the night, or an error message to show under the pickers.
(SleepNight?, String?) buildNight({
  required String zone,
  required DateTime day,
  required (int, int) bed,
  required (int, int) wake,
  int? rested,
  DateTime? now,
}) {
  final bedFirst = bed.$1 * 60 + bed.$2 >= wake.$1 * 60 + wake.$2;
  final wakeAt = instantIn(zone, day, wake.$1, wake.$2);
  final bedDay = bedFirst ? DateTime(day.year, day.month, day.day - 1) : day;
  final bedAt = instantIn(zone, bedDay, bed.$1, bed.$2);
  if (bed == wake) return (null, 'Bed and wake times are the same.');
  if (wakeAt.difference(bedAt) > maxNight) return (null, 'That is more than 16 hours. Check the times.');
  if (wakeAt.isAfter(now ?? DateTime.now())) return (null, "Wake time can't be in the future.");
  return (SleepNight(day: day, bedAt: bedAt, wakeAt: wakeAt, rested: rested), null);
}

/// Health Connect prefill: the longest session ending on [today] in [zone] that lasts 3-16 h.
/// Shorter ones are naps, which are not tracked (D-091).
({DateTime start, DateTime end})? pickNight(Iterable<({DateTime start, DateTime end})> sessions, String zone, DateTime today) {
  ({DateTime start, DateTime end})? best;
  for (final s in sessions) {
    final len = s.end.difference(s.start);
    if (len < const Duration(hours: 3) || len > maxNight) continue;
    if (localDateOf(zone, s.end) != today) continue;
    if (best == null || len > best.end.difference(best.start)) best = s;
  }
  return best;
}

/// Six weekly weight bars, oldest first: ISO weeks (Monday) in the profile zone, this week and
/// five earlier; each bar is that week's latest entry, null for an empty week.
List<double?> weightBars(Iterable<({DateTime at, double kg})> entries, String zone, DateTime today) {
  // UTC dates: a local DST change would make a 7-day gap 6d23h and shift the week.
  final monday = DateTime.utc(today.year, today.month, today.day - (today.weekday - 1));
  final bars = List<({DateTime at, double kg})?>.filled(6, null);
  for (final e in entries) {
    final d = localDateOf(zone, e.at);
    final weeksAgo = monday.difference(DateTime.utc(d.year, d.month, d.day - (d.weekday - 1))).inDays ~/ 7;
    if (weeksAgo < 0 || weeksAgo > 5) continue;
    final i = 5 - weeksAgo;
    if (bars[i] == null || e.at.isAfter(bars[i]!.at)) bars[i] = e;
  }
  return [for (final b in bars) b?.kg];
}

/// Newest bar minus the oldest non-empty bar, 1 decimal; null with fewer than 2 bars.
double? weightChange(List<double?> bars) {
  final vals = bars.whereType<double>().toList();
  if (vals.length < 2) return null;
  return ((vals.last - vals.first) * 10).round() / 10;
}

/// The 30 profile-zone days a sync re-reads, oldest first (D-091).
List<DateTime> syncDays(DateTime today, {int days = 30}) =>
    [for (var i = days - 1; i >= 0; i--) DateTime(today.year, today.month, today.day - i)];

/// Health Connect exercise type (the plugin's enum name) to a library exercise name.
/// null = strength-like or unknown: shown without "Add as workout" (D-091).
String? sessionExercise(String type) => switch (type) {
      'RUNNING' || 'RUNNING_TREADMILL' => 'run',
      'WALKING' => 'walk',
      'BIKING' || 'BIKING_STATIONARY' => 'cycling',
      'ROWING_MACHINE' || 'ROWING' => 'rowing machine',
      'ELLIPTICAL' => 'elliptical',
      'SWIMMING_POOL' || 'SWIMMING_OPEN_WATER' || 'SWIMMING' => 'swim',
      'HIKING' => 'hike',
      'STAIR_CLIMBING' || 'STAIR_CLIMBING_MACHINE' => 'stair climbing',
      _ => null,
    };

/// Health Connect distance (metres) to km with 2 decimals; null when missing or it rounds to 0.
double? metresToKm(num? metres) {
  if (metres == null) return null;
  final km = (metres / 10).round() / 100;
  return km > 0 ? km : null;
}

String dateStr(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
