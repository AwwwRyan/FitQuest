import 'workout.dart';

/// A built-in exercise the user can tap to add (D-069). Names are stored lowercase, so the
/// same name always maps to the same PR key.
class Exercise {
  const Exercise(this.name, this.group, {this.cardio = false});
  final String name, group;
  final bool cardio;
  String get kind => cardio ? 'cardio' : 'strength';
}

const exerciseGroups = ['Chest', 'Back', 'Legs', 'Shoulders', 'Arms', 'Core', 'Cardio'];

const exerciseLibrary = [
  Exercise('bench press', 'Chest'),
  Exercise('incline bench press', 'Chest'),
  Exercise('dumbbell bench press', 'Chest'),
  Exercise('push-up', 'Chest'),
  Exercise('chest fly', 'Chest'),
  Exercise('dip', 'Chest'),
  Exercise('deadlift', 'Back'),
  Exercise('pull-up', 'Back'),
  Exercise('lat pulldown', 'Back'),
  Exercise('barbell row', 'Back'),
  Exercise('dumbbell row', 'Back'),
  Exercise('seated cable row', 'Back'),
  Exercise('squat', 'Legs'),
  Exercise('front squat', 'Legs'),
  Exercise('romanian deadlift', 'Legs'),
  Exercise('leg press', 'Legs'),
  Exercise('lunge', 'Legs'),
  Exercise('leg curl', 'Legs'),
  Exercise('leg extension', 'Legs'),
  Exercise('calf raise', 'Legs'),
  Exercise('hip thrust', 'Legs'),
  Exercise('overhead press', 'Shoulders'),
  Exercise('dumbbell shoulder press', 'Shoulders'),
  Exercise('lateral raise', 'Shoulders'),
  Exercise('face pull', 'Shoulders'),
  Exercise('bicep curl', 'Arms'),
  Exercise('hammer curl', 'Arms'),
  Exercise('tricep pushdown', 'Arms'),
  Exercise('skull crusher', 'Arms'),
  Exercise('plank', 'Core'),
  Exercise('crunch', 'Core'),
  Exercise('hanging leg raise', 'Core'),
  Exercise('run', 'Cardio', cardio: true), // 'run' is the run-PR key (D-066)
  Exercise('walk', 'Cardio', cardio: true),
  Exercise('cycling', 'Cardio', cardio: true),
  Exercise('rowing machine', 'Cardio', cardio: true),
  Exercise('elliptical', 'Cardio', cardio: true),
  Exercise('swim', 'Cardio', cardio: true),
];

final _byName = {for (final e in exerciseLibrary) e.name: e};

/// Built-in exercise by name, or null for a custom one. A plural matches ("calf raises" → calf raise).
Exercise? findExercise(String name) {
  final k = name.trim().toLowerCase();
  return _byName[k] ?? (k.endsWith('s') && !k.endsWith('ss') ? _byName[k.substring(0, k.length - 1)] : null);
}

/// "bench press" → "Bench press".
String displayName(String name) {
  final t = name.trim();
  return t.isEmpty ? t : t[0].toUpperCase() + t.substring(1);
}

/// Case-insensitive match at the start of any word ("run" finds Run, not Crunch); empty query = everything in [group] (or all).
List<Exercise> searchExercises(String query, {String? group}) {
  final q = query.trim().toLowerCase();
  return [
    for (final e in exerciseLibrary)
      if ((group == null || e.group == group) && (q.isEmpty || e.name.startsWith(q) || e.name.contains(' $q') || e.name.contains('-$q'))) e,
  ];
}

/// One weekday of the user's plan. [weekday] is ISO: 1 = Monday.
class PlanDay {
  const PlanDay({required this.weekday, required this.title, required this.exercises});
  final int weekday;
  final String title;
  final List<String> exercises;

  factory PlanDay.fromRow(Map<String, dynamic> j) => PlanDay(
    weekday: (j['weekday'] as num).toInt(),
    title: j['title'] as String,
    exercises: (j['exercises'] as List).cast<String>(),
  );

  Map<String, dynamic> toRow(String userId) => {
    'user_id': userId,
    'weekday': weekday,
    'title': title.trim(),
    'exercises': [for (final e in exercises) e.trim().toLowerCase()],
  };
}

class BuiltInPlan {
  const BuiltInPlan(this.name, this.blurb, this.days);
  final String name, blurb;
  final List<PlanDay> days;
}

const _push = ['bench press', 'overhead press', 'incline bench press', 'lateral raise', 'tricep pushdown'];
const _pull = ['deadlift', 'pull-up', 'barbell row', 'face pull', 'bicep curl'];
const _legs = ['squat', 'romanian deadlift', 'leg press', 'leg curl', 'calf raise'];

const builtInPlans = [
  BuiltInPlan('Full body', '3 days: Mon, Wed, Fri', [
    PlanDay(weekday: 1, title: 'Full body A', exercises: ['squat', 'bench press', 'barbell row', 'plank']),
    PlanDay(weekday: 3, title: 'Full body B', exercises: ['deadlift', 'overhead press', 'lat pulldown', 'lunge']),
    PlanDay(weekday: 5, title: 'Full body A', exercises: ['squat', 'bench press', 'barbell row', 'plank']),
  ]),
  BuiltInPlan('Upper / Lower', '4 days: Mon, Tue, Thu, Fri', [
    PlanDay(weekday: 1, title: 'Upper', exercises: ['bench press', 'barbell row', 'overhead press', 'pull-up', 'bicep curl']),
    PlanDay(weekday: 2, title: 'Lower', exercises: ['squat', 'romanian deadlift', 'leg press', 'calf raise']),
    PlanDay(weekday: 4, title: 'Upper', exercises: ['incline bench press', 'seated cable row', 'dumbbell shoulder press', 'lat pulldown', 'tricep pushdown']),
    PlanDay(weekday: 5, title: 'Lower', exercises: ['deadlift', 'front squat', 'leg curl', 'hip thrust']),
  ]),
  BuiltInPlan('Push / Pull / Legs', '6 days, Sunday off', [
    PlanDay(weekday: 1, title: 'Push', exercises: _push),
    PlanDay(weekday: 2, title: 'Pull', exercises: _pull),
    PlanDay(weekday: 3, title: 'Legs', exercises: _legs),
    PlanDay(weekday: 4, title: 'Push', exercises: _push),
    PlanDay(weekday: 5, title: 'Pull', exercises: _pull),
    PlanDay(weekday: 6, title: 'Legs', exercises: _legs),
  ]),
  BuiltInPlan('Runner', '3 runs and 2 strength days', [
    PlanDay(weekday: 1, title: 'Easy run', exercises: ['run']),
    PlanDay(weekday: 2, title: 'Strength', exercises: ['squat', 'romanian deadlift', 'lunge', 'plank']),
    PlanDay(weekday: 4, title: 'Tempo run', exercises: ['run']),
    PlanDay(weekday: 5, title: 'Strength', exercises: ['deadlift', 'calf raise', 'hip thrust', 'plank']),
    PlanDay(weekday: 7, title: 'Long run', exercises: ['run']),
  ]),
];

const weekdayNames = ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'];

/// The sets of each exercise from the most recent workout that has it. [recent] is newest first.
Map<String, List<WorkoutEntry>> lastSessionSets(List<Workout> recent) {
  final out = <String, List<WorkoutEntry>>{};
  for (final w in recent) {
    final here = <String, List<WorkoutEntry>>{};
    for (final e in w.entries) {
      here.putIfAbsent(e.exercise.trim().toLowerCase(), () => []).add(e);
    }
    here.forEach((k, v) => out.putIfAbsent(k, () => v));
  }
  return out;
}

/// The rows a freshly added exercise starts with: last session's sets, or one empty-ish set.
List<WorkoutEntry> startingSets(String name, String kind, Map<String, List<WorkoutEntry>> last) {
  final key = name.trim().toLowerCase();
  final prev = last[key]?.where((e) => e.kind == kind).toList() ?? const [];
  if (prev.isNotEmpty) return [for (final e in prev) e.copyWith(exercise: key)];
  return [
    kind == 'cardio'
        ? WorkoutEntry(kind: 'cardio', exercise: key)
        : WorkoutEntry(kind: 'strength', exercise: key, reps: 8, weightKg: 0),
  ];
}
