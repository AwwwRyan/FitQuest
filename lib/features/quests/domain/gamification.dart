import '../../profile/domain/targets.dart';
import '../../workout/domain/workout.dart';

// Pure rules for streaks, quests and badges (CALCULATIONS.md, D-100..D-103). Dates are date-only
// DateTime(y, m, d) values in the profile time zone; day arithmetic uses DateTime(y, m, d + n).

DateTime addDays(DateTime d, int n) => DateTime(d.year, d.month, d.day + n);
DateTime dateOnly(String iso) {
  final d = DateTime.parse(iso);
  return DateTime(d.year, d.month, d.day);
}

String isoDate(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

DateTime mondayOf(DateTime d) => addDays(d, -(d.weekday - DateTime.monday));

// ---------------------------------------------------------------- per-day totals (day_totals RPC)

class DayTotal {
  const DayTotal({
    required this.day,
    this.logged = false,
    this.meals = 0,
    this.kcal = 0,
    this.proteinG = 0,
    this.waterMl = 0,
    this.sleepMin,
    this.weighed = false,
    this.trained = false,
    this.workouts = 0,
    this.cardioKm = 0,
    this.runKm = 0,
    this.steps,
  });
  final DateTime day;
  final bool logged, weighed, trained;
  final int meals, waterMl, workouts;
  final double kcal, proteinG, cardioKm, runKm;
  final int? sleepMin, steps;

  factory DayTotal.fromRow(Map<String, dynamic> r) => DayTotal(
        day: dateOnly(r['day'] as String),
        logged: r['logged'] as bool,
        meals: r['meals'] as int,
        kcal: (r['kcal'] as num).toDouble(),
        proteinG: (r['protein_g'] as num).toDouble(),
        waterMl: r['water_ml'] as int,
        sleepMin: r['sleep_min'] as int?,
        weighed: r['weighed'] as bool,
        trained: r['trained'] as bool,
        workouts: r['workouts'] as int,
        cardioKm: (r['cardio_km'] as num).toDouble(),
        runKm: (r['run_km'] as num).toDouble(),
        steps: r['steps'] as int?,
      );

  bool proteinHit(Targets t) => proteinG >= t.proteinG;
  bool waterHit(Targets t) => waterMl >= t.waterMl;
  bool slept7h() => (sleepMin ?? 0) >= 420;
  bool caloriesInRange(Targets t) => meals > 0 && kcal >= 0.9 * t.kcal && kcal <= 1.1 * t.kcal;
}

// ---------------------------------------------------------------- streaks and freezes

class StreakResult {
  const StreakResult({required this.current, required this.best, required this.held, required this.frozenDays, this.start});
  final int current, best, held;
  final List<DateTime> frozenDays;

  /// First day of the current streak (null when the streak is 0).
  final DateTime? start;
}

/// [freezeEarned]: for each completed freeze quest, max(completed_on, its created day).
StreakResult replayStreak(List<DateTime> logDays, List<DateTime> freezeEarned, DateTime today) {
  final logged = {for (final d in logDays) if (!d.isAfter(today)) d};
  if (logged.isEmpty) return const StreakResult(current: 0, best: 0, held: 0, frozenDays: []);
  final earned = <DateTime, int>{};
  for (final d in freezeEarned) {
    earned[d] = (earned[d] ?? 0) + 1;
  }
  var streak = 0, best = 0, held = 0;
  DateTime? start;
  final frozen = <DateTime>[];
  for (var d = logged.reduce((a, b) => a.isBefore(b) ? a : b); !d.isAfter(today); d = addDays(d, 1)) {
    if (logged.contains(d)) {
      if (streak == 0) start = d;
      streak++;
    } else if (d == today) {
      // today can still be logged
    } else if (streak > 0 && held > 0) {
      held--;
      frozen.add(d);
    } else {
      streak = 0;
      start = null;
    }
    if (streak > best) best = streak;
    held = (held + (earned[d] ?? 0)).clamp(0, 2);
  }
  return StreakResult(current: streak, best: best, held: held, frozenDays: frozen, start: start);
}

/// The frozen day to tell the user about once: the newest, inside the current streak, within 7 days,
/// newer than [lastSeen].
DateTime? freezeNotice(StreakResult s, DateTime today, DateTime? lastSeen) {
  if (s.frozenDays.isEmpty || s.start == null) return null;
  final d = s.frozenDays.last;
  if (d.isBefore(s.start!) || d.isBefore(addDays(today, -7))) return null;
  if (lastSeen != null && !d.isAfter(lastSeen)) return null;
  return d;
}

// ---------------------------------------------------------------- quests

enum QuestKind { log, train, protein, water, sleep, calories, weight, cardio, steps }

class Quest {
  const Quest({
    required this.weekStart,
    required this.slot,
    required this.kind,
    required this.target,
    required this.last,
    required this.why,
    required this.freeze,
    this.completedOn,
    required this.createdDay,
  });
  final DateTime weekStart;
  final int slot, target, last;
  final QuestKind kind;
  final String why;
  final bool freeze; // reward: a streak freeze, else this kind's quest badge
  final DateTime? completedOn;
  final DateTime createdDay; // local day the quest was made

  factory Quest.fromRow(Map<String, dynamic> r, DateTime Function(DateTime instant) localDay) => Quest(
        weekStart: dateOnly(r['week_start'] as String),
        slot: r['slot'] as int,
        kind: QuestKind.values.byName(r['kind'] as String),
        target: r['target'] as int,
        last: r['last'] as int,
        why: r['why'] as String,
        freeze: r['reward'] == 'freeze',
        completedOn: r['completed_on'] == null ? null : dateOnly(r['completed_on'] as String),
        createdDay: localDay(DateTime.parse(r['created_at'] as String)),
      );

  Quest done(DateTime day) => Quest(
      weekStart: weekStart, slot: slot, kind: kind, target: target, last: last, why: why,
      freeze: freeze, completedOn: day, createdDay: createdDay);

  /// A freeze never exists before its quest did (D-102).
  DateTime? get freezeDay => !freeze || completedOn == null
      ? null
      : (completedOn!.isBefore(createdDay) ? createdDay : completedOn);

  String get title => questTitle(kind, target);
}

String questTitle(QuestKind k, int n) => switch (k) {
      QuestKind.log => 'Log something on $n days',
      QuestKind.train => 'Train on $n days',
      QuestKind.protein => 'Hit your protein on $n days',
      QuestKind.water => 'Hit your water on $n days',
      QuestKind.sleep => 'Sleep 7 h or more on $n nights',
      QuestKind.calories => 'Keep calories within 10% on $n days',
      QuestKind.weight => 'Log your weight on $n days',
      QuestKind.cardio => 'Cover $n km of cardio',
      QuestKind.steps => 'Average ${_thousands(n)} steps a day',
    };

String _thousands(int n) => n.toString().replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (_) => ',');

class QuestProgress {
  const QuestProgress({required this.label, required this.fraction, this.completedOn});
  final String label; // "3 / 4", "12.4 / 15 km", "6,200 / 7,000 a day", "—"
  final double fraction; // 0..1 for the bar
  final DateTime? completedOn; // first day the target was reached
}

/// Progress over the quest week from [totals] (any range covering it). Calories count only days
/// before [today], so a day is judged when it is over (D-102).
QuestProgress questProgress(Quest q, Map<DateTime, DayTotal> totals, Targets? t, DateTime today) {
  final needsTargets = q.kind == QuestKind.protein || q.kind == QuestKind.water || q.kind == QuestKind.calories;
  if (needsTargets && t == null) return const QuestProgress(label: '—', fraction: 0);
  final end = addDays(q.weekStart, 6);
  final lastDay = today.isBefore(end) ? today : end;
  double sum = 0;
  DateTime? doneOn;
  final goal = switch (q.kind) {
    QuestKind.cardio => q.target - 1e-9,
    QuestKind.steps => 7.0 * q.target,
    _ => q.target.toDouble(),
  };
  for (var d = q.weekStart; !d.isAfter(lastDay); d = addDays(d, 1)) {
    final x = totals[d];
    if (x == null) continue;
    sum += switch (q.kind) {
      QuestKind.log => x.logged ? 1 : 0,
      QuestKind.train => x.trained ? 1 : 0,
      QuestKind.protein => x.proteinHit(t!) ? 1 : 0,
      QuestKind.water => x.waterHit(t!) ? 1 : 0,
      QuestKind.sleep => x.slept7h() ? 1 : 0,
      QuestKind.calories => d.isBefore(today) && x.caloriesInRange(t!) ? 1 : 0,
      QuestKind.weight => x.weighed ? 1 : 0,
      QuestKind.cardio => x.cardioKm,
      QuestKind.steps => (x.steps ?? 0).toDouble(),
    };
    if (doneOn == null && sum >= goal) doneOn = d;
  }
  final fraction = (sum / (q.kind == QuestKind.steps ? 7.0 * q.target : q.target)).clamp(0.0, 1.0);
  final label = switch (q.kind) {
    QuestKind.cardio => '${_km(sum)} / ${q.target} km',
    QuestKind.steps => () {
        final days = lastDay.difference(q.weekStart).inDays + 1;
        return '${_thousands((sum / (days < 1 ? 1 : days)).round())} / ${_thousands(q.target)} a day';
      }(),
    _ => '${sum.round()} / ${q.target}',
  };
  return QuestProgress(label: label, fraction: fraction, completedOn: doneOn);
}

String _km(double v) => v == v.roundToDouble() ? v.toInt().toString() : v.toStringAsFixed(1);

// ---------------------------------------------------------------- PRs and running (fold of D-066 rules)

class HistoryWorkout {
  const HistoryWorkout(this.performedAt, this.entries);
  final DateTime performedAt; // instant
  final List<WorkoutEntry> entries;
}

class PrStats {
  const PrStats({
    this.prs = 0,
    this.longestRunKm = 0,
    this.runKm = 0,
    this.bwBench = false,
    this.lifts = const {},
    this.runs = const RunBests(),
  });
  final int prs;
  final double longestRunKm, runKm;
  final bool bwBench;
  final Map<String, double> lifts; // heaviest per lift, for Progress PRs
  final RunBests runs;
}

/// [history] in date order (performed_at, created_at). [weights]: every weight entry (instant, kg).
PrStats prStats(List<HistoryWorkout> history, List<(DateTime, double)> weights) {
  var lifts = <String, double>{};
  var runs = const RunBests();
  var prs = 0;
  double runKm = 0;
  var bw = false;
  for (final w in history) {
    prs += newPrs(fresh: w.entries, liftsBefore: lifts, runsBefore: runs).length;
    final mine = liftBests(w.entries);
    lifts = {...lifts};
    mine.forEach((k, v) {
      if (v > (lifts[k] ?? 0)) lifts[k] = v;
    });
    final now = RunBests.from(w.entries);
    runs = RunBests(
      longestKm: _max(runs.longestKm, now.longestKm),
      best5kS: _minN(runs.best5kS, now.best5kS),
      best10kS: _minN(runs.best10kS, now.best10kS),
    );
    for (final e in w.entries) {
      if (!e.isStrength && e.valid && e.exercise.trim().toLowerCase() == 'run' && e.distanceKm != null) {
        runKm += e.distanceKm!;
      }
    }
    final bench = mine['bench press'];
    if (!bw && bench != null) {
      final from = w.performedAt.subtract(const Duration(days: 30));
      double? top;
      for (final (at, kg) in weights) {
        if (!at.isBefore(from) && !at.isAfter(w.performedAt) && (top == null || kg > top)) top = kg;
      }
      if (top != null && bench >= top) bw = true;
    }
  }
  return PrStats(prs: prs, longestRunKm: runs.longestKm ?? 0, runKm: runKm, bwBench: bw, lifts: lifts, runs: runs);
}

double? _max(double? a, double? b) => a == null ? b : (b == null || a >= b ? a : b);
double? _minN(double? a, double? b) => a == null ? b : (b == null || a <= b ? a : b);

// ---------------------------------------------------------------- badges

enum BadgeFamily { consistency, workouts, strength, running, weeks, quests }

extension BadgeFamilyName on BadgeFamily {
  String get label => switch (this) {
        BadgeFamily.consistency => 'Consistency',
        BadgeFamily.workouts => 'Workouts',
        BadgeFamily.strength => 'Strength',
        BadgeFamily.running => 'Running',
        BadgeFamily.weeks => 'Full weeks',
        BadgeFamily.quests => 'Quests',
      };
}

class BadgeDef {
  const BadgeDef(this.key, this.name, this.mark, this.family, this.how);
  final String key, name, mark, how;
  final BadgeFamily family;
}

const _questBadges = [
  ('log', 'Logging', 'LOG'),
  ('train', 'Training', 'TR'),
  ('protein', 'Protein', 'PROT'),
  ('water', 'Water', 'H2O'),
  ('sleep', 'Sleep', 'ZZ'),
  ('calories', 'Calorie', '±10'),
  ('weight', 'Weigh-in', 'KG'),
  ('cardio', 'Cardio', 'KM'),
  ('steps', 'Step', 'STEP'),
];

/// The 28 badges in catalogue order (CALCULATIONS.md, D-102).
final List<BadgeDef> badgeCatalogue = [
  const BadgeDef('first_log', 'First log', '1st', BadgeFamily.consistency, 'Log anything for the first time.'),
  const BadgeDef('streak_7', '7-day streak', '7d', BadgeFamily.consistency, 'Reach a 7-day streak.'),
  const BadgeDef('streak_30', '30-day streak', '30d', BadgeFamily.consistency, 'Reach a 30-day streak.'),
  const BadgeDef('streak_100', '100-day streak', '100d', BadgeFamily.consistency, 'Reach a 100-day streak.'),
  const BadgeDef('first_workout', 'First workout', 'W', BadgeFamily.workouts, 'Log your first workout.'),
  const BadgeDef('workouts_10', '10 workouts', '10×', BadgeFamily.workouts, 'Log 10 workouts in total.'),
  const BadgeDef('workouts_50', '50 workouts', '50×', BadgeFamily.workouts, 'Log 50 workouts in total.'),
  const BadgeDef('workouts_100', '100 workouts', '100×', BadgeFamily.workouts, 'Log 100 workouts in total.'),
  const BadgeDef('first_pr', 'First PR', 'PR', BadgeFamily.strength, 'Set your first personal record.'),
  const BadgeDef('prs_10', '10 PRs', '10PR', BadgeFamily.strength, 'Set 10 personal records.'),
  const BadgeDef('bw_bench', 'Bodyweight bench', 'BW', BadgeFamily.strength, 'Bench press your body weight or more.'),
  const BadgeDef('first_5k', 'First 5K', '5K', BadgeFamily.running, 'Run 5 km in one go.'),
  const BadgeDef('first_10k', 'First 10K', '10K', BadgeFamily.running, 'Run 10 km in one go.'),
  const BadgeDef('run_100', '100 km total', '100K', BadgeFamily.running, 'Run 100 km in total.'),
  const BadgeDef('protein_week', 'Protein week', 'P7', BadgeFamily.weeks, 'Hit your protein target every day, Mon-Sun.'),
  const BadgeDef('water_week', 'Water week', 'H7', BadgeFamily.weeks, 'Hit your water target every day, Mon-Sun.'),
  const BadgeDef('sleep_week', 'Sleep week', 'Z7', BadgeFamily.weeks, 'Sleep 7 h or more every night, Mon-Sun.'),
  const BadgeDef('first_quest', 'First quest', 'Q', BadgeFamily.quests, 'Finish any weekly quest.'),
  const BadgeDef('perfect_week', 'Perfect week', '3/3', BadgeFamily.quests, 'Finish all 3 quests in one week.'),
  for (final (k, name, mark) in _questBadges)
    BadgeDef('q_$k', '$name quest', mark, BadgeFamily.quests, 'Finish a ${name.toLowerCase()} quest that offers this badge.'),
];

BadgeDef? badgeDef(String key) => badgeCatalogue.where((b) => b.key == key).firstOrNull;

/// PR, running and bench badges need the workout history; the app fetches it only while one is unearned.
const historyBadges = {'first_pr', 'prs_10', 'bw_bench', 'first_5k', 'first_10k', 'run_100'};

/// Badge keys whose rule is met and that are not in [earned].
Set<String> newBadges({
  required Set<String> earned,
  required bool anyLog,
  required int bestStreak,
  required int workoutCount,
  required PrStats? pr,
  required Map<DateTime, DayTotal> totals,
  required Targets? targets,
  required List<Quest> quests,
}) {
  final met = <String>{
    if (anyLog) 'first_log',
    for (final n in [7, 30, 100]) if (bestStreak >= n) 'streak_$n',
    if (workoutCount >= 1) 'first_workout',
    for (final n in [10, 50, 100]) if (workoutCount >= n) 'workouts_$n',
    if (pr != null) ...{
      if (pr.prs >= 1) 'first_pr',
      if (pr.prs >= 10) 'prs_10',
      if (pr.bwBench) 'bw_bench',
      if (pr.longestRunKm >= 5) 'first_5k',
      if (pr.longestRunKm >= 10) 'first_10k',
      if (pr.runKm >= 100) 'run_100',
    },
  };
  // Full weeks: every Monday in the window whose 7 days are all there and all hit.
  for (final monday in {for (final d in totals.keys) mondayOf(d)}) {
    final week = [for (var i = 0; i < 7; i++) totals[addDays(monday, i)]];
    if (week.any((d) => d == null)) continue;
    if (week.every((d) => d!.slept7h())) met.add('sleep_week');
    if (targets != null && week.every((d) => d!.proteinHit(targets))) met.add('protein_week');
    if (targets != null && week.every((d) => d!.waterHit(targets))) met.add('water_week');
  }
  final done = quests.where((q) => q.completedOn != null).toList();
  if (done.isNotEmpty) met.add('first_quest');
  final perWeek = <DateTime, int>{};
  for (final q in done) {
    perWeek[q.weekStart] = (perWeek[q.weekStart] ?? 0) + 1;
    if (!q.freeze) met.add('q_${q.kind.name}');
  }
  if (perWeek.values.any((n) => n >= 3)) met.add('perfect_week');
  return met.difference(earned);
}
