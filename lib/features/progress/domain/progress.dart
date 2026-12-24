import '../../quests/domain/gamification.dart';

// Progress rules (CALCULATIONS.md "Progress", D-104). Dates are date-only, profile time zone.

enum ProgressRange { week, month, m3, m6, year }

extension ProgressRangeX on ProgressRange {
  String get short => const ['Week', 'Month', '3M', '6M', 'Year'][index];
  String get label => const ['this week', 'this month', 'last 3 months', 'last 6 months', 'this year'][index];
  String get previous =>
      const ['last week', 'last month', 'the 3 months before', 'the 6 months before', 'last year'][index];
  String get unit => const ['day', 'week', 'month', 'month', 'month'][index];
  String get api => const ['week', 'month', '3m', '6m', 'year'][index];
}

class Period {
  const Period(this.start, this.end);
  final DateTime start, end; // inclusive
  int get days => daysBetween(start, end) + 1; // UTC maths: a local DST day can be 23 h
  bool contains(DateTime d) => !d.isBefore(start) && !d.isAfter(end);
}

int daysBetween(DateTime a, DateTime b) =>
    DateTime.utc(b.year, b.month, b.day).difference(DateTime.utc(a.year, a.month, a.day)).inDays;

Period periodFor(ProgressRange r, DateTime today) => Period(switch (r) {
  ProgressRange.week => mondayOf(today),
  ProgressRange.month => DateTime(today.year, today.month),
  ProgressRange.m3 => DateTime(today.year, today.month - 2),
  ProgressRange.m6 => DateTime(today.year, today.month - 5),
  ProgressRange.year => DateTime(today.year),
}, today);

/// Starts where the previous period starts, same number of days, never past the day before [p] starts.
Period comparisonOf(ProgressRange r, Period p) {
  final s = p.start;
  final start = switch (r) {
    ProgressRange.week => addDays(s, -7),
    ProgressRange.month => DateTime(s.year, s.month - 1),
    ProgressRange.m3 => DateTime(s.year, s.month - 3),
    ProgressRange.m6 => DateTime(s.year, s.month - 6),
    ProgressRange.year => DateTime(s.year - 1),
  };
  final end = addDays(start, p.days - 1), cap = addDays(s, -1);
  return Period(start, end.isAfter(cap) ? cap : end);
}

class Bucket {
  const Bucket(this.label, this.start, this.end);
  final String label;
  final DateTime start, end; // inclusive, clipped to the period (end may be after today: empty future days)
}

const _days = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
const _monthShort = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];

/// Bars: Week = 7 days, Month = ISO weeks inside the month, 3M / 6M / Year = calendar months.
List<Bucket> bucketsFor(ProgressRange r, Period p) {
  switch (r) {
    case ProgressRange.week:
      return [for (var i = 0; i < 7; i++) Bucket(_days[i], addDays(p.start, i), addDays(p.start, i))];
    case ProgressRange.month:
      final monthEnd = DateTime(p.start.year, p.start.month + 1, 0);
      final out = <Bucket>[];
      for (var s = p.start, i = 1; !s.isAfter(monthEnd); i++) {
        final sunday = addDays(mondayOf(s), 6);
        final e = sunday.isAfter(monthEnd) ? monthEnd : sunday;
        out.add(Bucket('W$i', s, e));
        s = addDays(e, 1);
      }
      return out;
    case ProgressRange.m3 || ProgressRange.m6 || ProgressRange.year:
      final n = r == ProgressRange.m3
          ? 3
          : r == ProgressRange.m6
          ? 6
          : 12;
      return [
        for (var i = 0; i < n; i++)
          Bucket(
            _monthShort[DateTime(p.start.year, p.start.month + i).month - 1],
            DateTime(p.start.year, p.start.month + i),
            DateTime(p.start.year, p.start.month + i + 1, 0),
          ),
      ];
  }
}

// ---------------------------------------------------------------- tiles

class Avg {
  const Avg(this.value, this.count);
  final double? value; // null = nothing logged
  final int count; // days that counted
}

double runKm(Iterable<DayTotal> ts) => ts.fold(0.0, (a, t) => a + t.runKm);
int workoutCount(Iterable<DayTotal> ts) => ts.fold(0, (a, t) => a + t.workouts);

/// Averages leave out days with nothing logged (D-099) and today, which is half-logged (D-105).
Avg avgProtein(Iterable<DayTotal> ts, DateTime today) => _avg([
  for (final t in ts)
    if (t.meals > 0 && t.day.isBefore(today)) t.proteinG,
]);
Avg avgKcal(Iterable<DayTotal> ts, DateTime today) => _avg([
  for (final t in ts)
    if (t.meals > 0 && t.day.isBefore(today)) t.kcal,
]);
Avg avgSleep(Iterable<DayTotal> ts) => _avg([
  for (final t in ts)
    if (t.sleepMin != null) t.sleepMin!.toDouble(),
]);

Avg _avg(List<double> xs) => Avg(xs.isEmpty ? null : xs.reduce((a, b) => a + b) / xs.length, xs.length);

/// Latest weight in the period and its change from the latest entry before it (or the period's first entry);
/// [since] is the day of that base entry, so the tile can say what the change is measured from (D-108).
/// [weights] are (local day, kg) sorted oldest first.
({double? latest, double? change, DateTime? since}) weightTile(List<(DateTime, double)> weights, Period p) {
  final inside = [
    for (final w in weights)
      if (p.contains(w.$1)) w,
  ];
  if (inside.isEmpty) return (latest: null, change: null, since: null);
  final before = [
    for (final w in weights)
      if (w.$1.isBefore(p.start)) w,
  ];
  if (before.isEmpty && inside.length < 2) return (latest: inside.last.$2, change: null, since: null);
  final base = before.isNotEmpty ? before.last : inside.first;
  return (latest: inside.last.$2, change: ((inside.last.$2 - base.$2) * 10).round() / 10, since: base.$1);
}

String signed(double v, String unit, {int digits = 1}) {
  final s = v.abs().toStringAsFixed(digits).replaceFirst(RegExp(r'\.0+$'), '');
  if (v.abs() < 0.05) return 'no change';
  return '${v > 0 ? '+' : '−'}$s $unit';
}

String hm(double minutes) {
  final m = minutes.round();
  return '${m ~/ 60}h ${(m % 60).toString().padLeft(2, '0')}m';
}

// ---------------------------------------------------------------- workout grid (D-095)

/// First days of the months the workout grid shows (D-107): Month this month, 3M/6M the period's months, Year all 12.
/// Every period but Week starts on the 1st.
List<DateTime> gridMonths(ProgressRange r, DateTime today) {
  final first = periodFor(r, today).start;
  final n = r == ProgressRange.year ? 12 : (today.year - first.year) * 12 + today.month - first.month + 1;
  return [for (var i = 0; i < n; i++) DateTime(first.year, first.month + i)];
}

/// The first day the grid data must cover: 1 Jan or the 6M period's first month, whichever is earlier.
DateTime gridFrom(DateTime today) {
  final dates = [DateTime(today.year), periodFor(ProgressRange.m6, today).start];
  return dates.reduce((a, b) => a.isBefore(b) ? a : b);
}

/// Rows of 7 days (Mon-Sun) covering [month]'s month; days outside it are null.
List<List<DateTime?>> monthGrid(DateTime month) {
  final first = DateTime(month.year, month.month), last = DateTime(month.year, month.month + 1, 0);
  final rows = <List<DateTime?>>[];
  for (var m = mondayOf(first); !m.isAfter(last); m = addDays(m, 7)) {
    rows.add([for (var i = 0; i < 7; i++) (addDays(m, i).month == first.month ? addDays(m, i) : null)]);
  }
  return rows;
}

// ---------------------------------------------------------------- bars and food over time

bool anyLogged(Iterable<DayTotal> ts) => ts.any((t) => t.logged);

/// Workouts per bucket.
List<int> workoutBars(List<Bucket> bs, Iterable<DayTotal> ts) => [
  for (final b in bs) workoutCount(ts.where((t) => !t.day.isBefore(b.start) && !t.day.isAfter(b.end))),
];

/// Per bucket, over finished days with meals: average kcal and protein (null = none), and meals.
List<({Avg kcal, Avg protein, int meals})> foodBars(List<Bucket> bs, Iterable<DayTotal> ts, DateTime today) => [
  for (final b in bs)
    () {
      final inB = ts.where((t) => !t.day.isBefore(b.start) && !t.day.isAfter(b.end)).toList();
      return (
        kcal: avgKcal(inB, today),
        protein: avgProtein(inB, today),
        meals: inB.where((t) => t.day.isBefore(today)).fold(0, (a, t) => a + t.meals),
      );
    }(),
];

/// "Workouts per day: Mon 1, Tue 0, ..." for screen readers.
String barsLabel(String title, List<Bucket> bs, List<num> values, String Function(num) fmt) =>
    '$title: ${[for (var i = 0; i < bs.length; i++) '${bs[i].label} ${fmt(values[i])}'].join(', ')}';
