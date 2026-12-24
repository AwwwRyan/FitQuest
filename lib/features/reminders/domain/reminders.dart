import '../../../core/time.dart';
import '../../quests/domain/gamification.dart' show addDays;

// Pure reminder rules (D-114, D-115, D-123): what to schedule for the next 7 days.

enum ReminderKind {
  lunch('Lunch', 13 * 60),
  dinner('Dinner', 20 * 60),
  workout('Workout days', 18 * 60),
  streak('Evening check-in', 21 * 60),
  quests('New week quests', 9 * 60);

  const ReminderKind(this.label, this.defaultMinute);
  final String label;
  final int defaultMinute; // minutes after local midnight
}

/// Which reminders are on and at what local time. All off by default (D-114).
class ReminderSettings {
  const ReminderSettings({this.on = const {}, this.minute = const {}});
  final Set<ReminderKind> on;
  final Map<ReminderKind, int> minute;

  int at(ReminderKind k) => minute[k] ?? k.defaultMinute;

  ReminderSettings copyWith(ReminderKind k, {bool? enabled, int? at}) => ReminderSettings(
    on: enabled == null ? on : (enabled ? {...on, k} : ({...on}..remove(k))),
    minute: at == null ? minute : {...minute, k: at},
  );

  Map<String, dynamic> toJson() => {
    'on': [for (final k in on) k.name],
    'minute': {for (final e in minute.entries) e.key.name: e.value},
  };

  factory ReminderSettings.fromJson(Map<String, dynamic> j) {
    ReminderKind? kind(String n) => ReminderKind.values.where((k) => k.name == n).firstOrNull;
    return ReminderSettings(
      on: {for (final n in (j['on'] as List? ?? [])) ?kind(n as String)},
      minute: {
        for (final e in (j['minute'] as Map? ?? {}).entries)
          ?kind(e.key as String): (e.value as num).toInt().clamp(0, 24 * 60 - 1),
      },
    );
  }
}

class PlannedReminder {
  const PlannedReminder(this.id, this.kind, this.at, this.title, this.body, this.route);
  final int id;
  final ReminderKind kind;
  final DateTime at; // UTC instant
  final String title, body, route;
}

/// What a user did today, for skipping today's reminders.
class TodayLog {
  const TodayLog({this.logged = false, this.trained = false, this.lastMealAt});
  final bool logged, trained;
  final DateTime? lastMealAt;
}

/// Lock-screen copy: no numbers and no loss framing (D-115).
(String, String, String) _copy(ReminderKind k) => switch (k) {
  ReminderKind.lunch => ('Lunch', 'Add your lunch when you have a moment.', '/log-food'),
  ReminderKind.dinner => ('Dinner', 'Add your dinner when you have a moment.', '/log-food'),
  ReminderKind.workout => ('Workout day', 'Your plan has a session today.', '/log-workout'),
  ReminderKind.streak => ('Still time today', 'Log anything today: food, water or a workout.', '/home'),
  ReminderKind.quests => ('A new week', 'A new week: see your quests.', '/quests'),
};

/// The reminders for today and the next 6 days in [zone], after [now]. Today's are skipped when
/// already done: a meal logged in the 2 hours before a meal reminder, a workout on a workout day,
/// anything logged before the evening check-in. [planWeekdays] are ISO weekdays (Mon = 1).
List<PlannedReminder> planReminders({
  required ReminderSettings settings,
  required String zone,
  required DateTime now,
  required Set<int> planWeekdays,
  TodayLog today = const TodayLog(),
}) {
  final first = localDateOf(zone, now);
  final out = <PlannedReminder>[];
  for (var d = 0; d < 7; d++) {
    final date = addDays(first, d);
    for (final k in ReminderKind.values) {
      if (!settings.on.contains(k)) continue;
      if (k == ReminderKind.workout && !planWeekdays.contains(date.weekday)) continue;
      if (k == ReminderKind.quests && date.weekday != DateTime.monday) continue;
      final m = settings.at(k);
      final at = instantIn(zone, date, m ~/ 60, m % 60);
      if (!at.isAfter(now)) continue;
      if (d == 0) {
        final meal = today.lastMealAt;
        final skip = switch (k) {
          ReminderKind.lunch || ReminderKind.dinner => meal != null && at.difference(meal) <= const Duration(hours: 2),
          ReminderKind.workout => today.trained,
          ReminderKind.streak => today.logged,
          ReminderKind.quests => false,
        };
        if (skip) continue;
      }
      final (title, body, route) = _copy(k);
      out.add(PlannedReminder(k.index * 10 + d, k, at, title, body, route)); // ids are rebuilt each time
    }
  }
  return out;
}
