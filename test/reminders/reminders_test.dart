import 'package:flutter_test/flutter_test.dart';
import 'package:questfit/core/launch_route.dart';
import 'package:questfit/features/reminders/domain/reminders.dart';

void main() {
  const zone = 'Asia/Kolkata'; // UTC+5:30, no DST
  DateTime ist(int d, int h, [int m = 0]) => DateTime.utc(2026, 12, d, h, m).subtract(const Duration(hours: 5, minutes: 30));
  final all = ReminderSettings(on: ReminderKind.values.toSet());

  // 2026-12-23 is a Wednesday; the next Monday is the 28th.
  List<PlannedReminder> plan(DateTime now, {TodayLog today = const TodayLog(), ReminderSettings? s}) =>
      planReminders(settings: s ?? all, zone: zone, now: now, planWeekdays: {DateTime.monday, DateTime.wednesday}, today: today);

  test('7 days: meals and check-in daily, workouts on plan days, quests on Monday', () {
    final r = plan(ist(23, 10));
    expect(r.length, 4 + 6 * 3 + 2);
    expect(r.where((x) => x.kind == ReminderKind.workout).map((x) => x.at), [ist(23, 18), ist(28, 18)]);
    expect(r.where((x) => x.kind == ReminderKind.quests).map((x) => x.at), [ist(28, 9)]);
    expect(r.map((x) => x.id).toSet().length, r.length);
    expect(r.first.route, '/log-food');
  });

  test("today's reminders are skipped once done, and past times are dropped", () {
    final done = plan(ist(23, 12, 30), today: TodayLog(logged: true, trained: true, lastMealAt: ist(23, 12)));
    expect(done.where((x) => x.at.isBefore(ist(24, 0))).map((x) => x.kind), [ReminderKind.dinner]);
    expect(plan(ist(23, 14)).where((x) => x.at.isBefore(ist(24, 0))).map((x) => x.kind).contains(ReminderKind.lunch), isFalse);
    // A meal 3 hours before lunch doesn't count as lunch.
    final early = plan(ist(23, 10), today: TodayLog(lastMealAt: ist(23, 9, 59)));
    expect(early.first.kind, ReminderKind.lunch);
  });

  test('copy carries no numbers', () {
    for (final r in plan(ist(23, 0, 1))) {
      expect('${r.title} ${r.body}', isNot(matches(RegExp(r'\d'))));
    }
  });

  test('settings: custom time, off by default, JSON round trip ignores unknown kinds', () {
    final s = const ReminderSettings().copyWith(ReminderKind.lunch, enabled: true, at: 12 * 60 + 30);
    expect(s.on, {ReminderKind.lunch});
    final back = ReminderSettings.fromJson({
      ...s.toJson(),
      'on': ['lunch', 'gone'],
    });
    expect(back.on, {ReminderKind.lunch});
    expect(back.at(ReminderKind.lunch), 750);
    expect(back.at(ReminderKind.dinner), 20 * 60);
    expect(plan(ist(23, 10), s: const ReminderSettings()), isEmpty);
  });

  test('only allow-listed routes become pending', () {
    offerRoute('/settings');
    expect(pendingRoute.value, isNull);
    offerRoute('/log-food');
    expect(pendingRoute.value, '/log-food');
    pendingRoute.value = null;
  });
}
