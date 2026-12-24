double? _nn(Object? v) => (v as num?)?.toDouble();

/// Stored form and grouping key of an exercise name (D-109): lowercase, trimmed, single spaces, and the last
/// word made singular ("Calf Raises " → "calf raise", "push-ups" → "push-up", "sit ups" → "sit up").
/// Words that only look plural stay ("press", "tennis", "pilates", "aerobics", "abs"). The D-109 migration
/// applies the same rule in SQL to rows saved before it.
String exerciseKey(String name) {
  final s = name.trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' ');
  final w = s.split(' ').last;
  if (const {'abs', 'pilates'}.contains(w) || RegExp(r'(ics|ss|is|us)$').hasMatch(w)) return s;
  if (w.length >= 4 && w.endsWith('ies')) return '${s.substring(0, s.length - 3)}y';
  if (RegExp(r'(ch|sh|x|ss)es$').hasMatch(w)) return s.substring(0, s.length - 2);
  if (w.length >= 3 && w.endsWith('s')) return s.substring(0, s.length - 1);
  return s;
}

/// One strength set or one cardio effort (D-013).
class WorkoutEntry {
  const WorkoutEntry({
    required this.kind,
    required this.exercise,
    this.reps,
    this.weightKg,
    this.distanceKm,
    this.durationS,
  });

  final String kind; // 'strength' | 'cardio'
  final String exercise;
  final int? reps;
  final double? weightKg, distanceKm;
  final int? durationS;

  bool get isStrength => kind == 'strength';

  /// Same rules as the table checks, so a bad row is caught before saving.
  bool get valid {
    if (exercise.trim().isEmpty || exercise.trim().length > 80) return false;
    if (isStrength) {
      return reps != null && reps! >= 1 && reps! <= 1000 && weightKg != null && weightKg! >= 0 && weightKg! <= 1000;
    }
    final d = distanceKm, t = durationS;
    final dOk = d != null && d > 0 && d <= 1000;
    final tOk = t != null && t >= 1 && t <= 172800;
    return (d == null || dOk) && (t == null || tOk) && (dOk || tOk);
  }

  String get summary {
    if (isStrength) {
      final w = weightKg ?? 0;
      return w == 0 ? '$reps reps · bodyweight' : '$reps × ${fmtKm(w)} kg';
    }
    final parts = [
      if (distanceKm != null) '${fmtKm(distanceKm!)} km',
      if (durationS != null) fmtClock(durationS!),
    ];
    return parts.join(' · ');
  }

  WorkoutEntry copyWith({String? exercise, int? reps, double? weightKg, double? distanceKm, int? durationS}) => WorkoutEntry(
    kind: kind,
    exercise: exercise ?? this.exercise,
    reps: reps ?? this.reps,
    weightKg: weightKg ?? this.weightKg,
    distanceKm: distanceKm ?? this.distanceKm,
    durationS: durationS ?? this.durationS,
  );

  factory WorkoutEntry.fromJson(Map<String, dynamic> j) => WorkoutEntry(
    kind: j['kind'] as String,
    exercise: exerciseKey(j['exercise'] as String), // rows saved before D-109 and AI parses
    reps: (j['reps'] as num?)?.toInt(),
    weightKg: _nn(j['weight_kg']),
    distanceKm: _nn(j['distance_km']),
    durationS: (j['duration_s'] as num?)?.round(),
  );

  Map<String, dynamic> toRow(String workoutId, String userId, int position) => {
    'workout_id': workoutId,
    'user_id': userId,
    'position': position,
    'kind': kind,
    'exercise': exerciseKey(exercise),
    'reps': isStrength ? reps : null,
    'weight_kg': isStrength ? ((weightKg ?? 0) * 10).round() / 10 : null,
    'distance_km': isStrength ? null : distanceKm,
    'duration_s': isStrength ? null : durationS,
  };
}

/// 2 decimals, trailing zeros dropped: 5.25 stays 5.25 (the table keeps km to 2 decimals).
String fmtKm(double v) => double.parse(v.toStringAsFixed(2)).toString().replaceAll(RegExp(r'\.0$'), '');

String fmtClock(int s) {
  final h = s ~/ 3600, m = (s % 3600) ~/ 60, sec = s % 60;
  final mm = m.toString().padLeft(h > 0 ? 2 : 1, '0'), ss = sec.toString().padLeft(2, '0');
  return h > 0 ? '$h:$mm:$ss' : '$mm:$ss';
}

class Workout {
  const Workout({required this.id, required this.performedAt, required this.entries, this.title, this.rawText, this.sourceId});
  final String id;
  final String? sourceId; // Health Connect session id when added from Body (D-090)
  final DateTime performedAt;
  final String? title, rawText;
  final List<WorkoutEntry> entries;

  /// "Squat, Run" style label for lists.
  String get label {
    if (title != null && title!.trim().isNotEmpty) return title!.trim();
    final names = <String>{for (final e in entries) e.exercise};
    return names.isEmpty ? 'Workout' : names.join(', ');
  }

  factory Workout.fromRow(Map<String, dynamic> j) {
    final es = ((j['workout_entries'] as List?) ?? []).cast<Map<String, dynamic>>().toList()
      ..sort((a, b) => (a['position'] as int).compareTo(b['position'] as int));
    return Workout(
      id: j['id'] as String,
      performedAt: DateTime.parse(j['performed_at'] as String),
      title: j['title'] as String?,
      rawText: j['raw_text'] as String?,
      sourceId: j['source_id'] as String?,
      entries: es.map(WorkoutEntry.fromJson).toList(),
    );
  }
}

class ParsedWorkout {
  const ParsedWorkout({required this.title, required this.entries, required this.provider, required this.model, this.freeLeft});
  final String? title, provider, model;
  final List<WorkoutEntry> entries;

  /// Free AI workouts left this week; null for Pro (D-118).
  final int? freeLeft;
}

/// Indices of [entries] grouped by exercise, in order of first appearance.
List<(String, List<int>)> groupByExercise(List<WorkoutEntry> entries) {
  final groups = <String, List<int>>{};
  for (var i = 0; i < entries.length; i++) {
    groups.putIfAbsent(exerciseKey(entries[i].exercise), () => []).add(i);
  }
  return [for (final g in groups.entries) (g.key, g.value)];
}

// ---------------------------------------------------------------- personal records (D-066)

const _runKey = 'run';

/// Heaviest weight per lift (> 0 kg, at least 1 rep). Ties are not a PR.
Map<String, double> liftBests(Iterable<WorkoutEntry> entries) {
  final best = <String, double>{};
  for (final e in entries) {
    final w = ((e.weightKg ?? 0) * 10).round() / 10; // compare as stored (0.1 kg)
    if (!e.isStrength || w <= 0 || !e.valid) continue;
    final k = exerciseKey(e.exercise);
    if (w > (best[k] ?? 0)) best[k] = w;
  }
  return best;
}

/// Longest run and the best 5K / 10K time. A run of at least 5 km (10 km) counts and its time
/// is prorated to exactly that distance at the same average pace.
class RunBests {
  const RunBests({this.longestKm, this.best5kS, this.best10kS});
  final double? longestKm;
  final double? best5kS, best10kS;

  factory RunBests.from(Iterable<WorkoutEntry> entries) {
    double? longest, b5, b10;
    for (final e in entries) {
      if (e.isStrength || exerciseKey(e.exercise) != _runKey || !e.valid) continue;
      final raw = e.distanceKm, t = e.durationS;
      if (raw == null) continue;
      final d = (raw * 100).round() / 100; // as stored (0.01 km)
      if (d > (longest ?? 0)) longest = d;
      if (t != null) {
        if (d >= 5) b5 = _min(b5, t * 5 / d);
        if (d >= 10) b10 = _min(b10, t * 10 / d);
      }
    }
    return RunBests(longestKm: longest, best5kS: b5, best10kS: b10);
  }
}

double _min(double? a, double b) => a == null || b < a ? b : a;

/// What got beaten by [fresh], given the bests from before this workout. A first-ever lift or
/// run is a baseline, not a PR.
List<String> newPrs({
  required List<WorkoutEntry> fresh,
  required Map<String, double> liftsBefore,
  required RunBests runsBefore,
}) {
  final out = <String>[];
  final lifts = liftBests(fresh);
  for (final e in lifts.entries) {
    final before = liftsBefore[e.key];
    if (before != null && e.value > before) out.add('${e.key}: ${fmtKm(e.value)} kg');
  }
  final now = RunBests.from(fresh);
  if (now.longestKm != null && runsBefore.longestKm != null && now.longestKm! > runsBefore.longestKm!) {
    out.add('longest run: ${fmtKm(now.longestKm!)} km');
  }
  if (now.best5kS != null && runsBefore.best5kS != null && now.best5kS! < runsBefore.best5kS!) {
    out.add('best 5K: ${fmtClock(now.best5kS!.round())}');
  }
  if (now.best10kS != null && runsBefore.best10kS != null && now.best10kS! < runsBefore.best10kS!) {
    out.add('best 10K: ${fmtClock(now.best10kS!.round())}');
  }
  return out;
}

class WorkoutTemplate {
  const WorkoutTemplate({required this.id, required this.title, required this.rawText});
  final String id, title, rawText;
  factory WorkoutTemplate.fromRow(Map<String, dynamic> j) =>
      WorkoutTemplate(id: j['id'] as String, title: j['title'] as String, rawText: j['raw_text'] as String);
}

/// A Health Connect session to open in Log workout ("Add as workout", D-090).
typedef WorkoutPrefill = ({WorkoutEntry entry, DateTime performedAt, String sourceId});
