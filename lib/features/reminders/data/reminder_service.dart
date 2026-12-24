import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart' show Color;
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/timezone.dart' as tz;

import '../../../core/launch_route.dart';
import '../../auth/data/auth_repository.dart';
import '../../food/data/food_repository.dart';
import '../../profile/data/profile_repository.dart';
import '../../quests/data/quest_repository.dart';
import '../../workout/data/workout_repository.dart';
import '../domain/reminders.dart';

part 'reminder_service.g.dart';

// Local reminders (D-114, D-115, D-123). Settings live on the phone, per user id.

final _plugin = FlutterLocalNotificationsPlugin();
Future<void> _queue = Future.value(); // every cancel and schedule runs in order
AndroidFlutterLocalNotificationsPlugin? get _android =>
    _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();

const _details = NotificationDetails(
  android: AndroidNotificationDetails(
    'reminders',
    'Reminders',
    channelDescription: 'The meal, workout and weekly reminders you turn on in Settings.',
    color: Color(0xFF5C469C),
  ),
);

/// Once, before runApp: a tap on a reminder becomes the pending route, also when it started the app.
Future<void> initNotifications() async {
  try {
    await _plugin.initialize(
      settings: const InitializationSettings(android: AndroidInitializationSettings('ic_stat_questfit')),
      onDidReceiveNotificationResponse: (r) => offerRoute(r.payload),
    );
    final launch = await _plugin.getNotificationAppLaunchDetails();
    if (launch?.didNotificationLaunchApp ?? false) offerRoute(launch!.notificationResponse?.payload);
  } catch (e) {
    debugPrint('notifications init failed: $e'); // the app works without reminders
  }
}

/// Sign-out, account deletion or a lost session: nothing of this account may fire on the phone.
/// Queued behind any scheduling run, so an older run can't re-add reminders after it.
Future<void> cancelAllReminders() => _queue = _queue.then((_) => _plugin.cancelAll()).catchError((_) {});

Future<bool> askNotificationPermission() async => await _android?.requestNotificationsPermission() ?? false;

Future<void> openNotificationSettings() async => _android?.openAppNotificationSettings();

/// Whether Android lets the app post notifications (Android 13+ permission, or the app switch).
@riverpod
Future<bool> notificationsAllowed(Ref ref) async => await _android?.areNotificationsEnabled() ?? false;

String _key(String uid) => 'reminders_$uid';

@Riverpod(keepAlive: true)
class Reminders extends _$Reminders {
  @override
  Future<ReminderSettings> build() async {
    final uid = ref.watch(authSessionProvider).value?.user.id;
    if (uid == null) return const ReminderSettings();
    final raw = await SharedPreferencesAsync().getString(_key(uid));
    if (raw == null) return const ReminderSettings();
    try {
      return ReminderSettings.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } catch (_) {
      return const ReminderSettings();
    }
  }

  Future<void> save(ReminderSettings s) async {
    final uid = ref.read(authSessionProvider).value?.user.id;
    if (uid == null) return;
    state = AsyncData(s);
    await SharedPreferencesAsync().setString(_key(uid), jsonEncode(s.toJson()));
  }
}

/// Rebuilds the next 7 days of reminders whenever settings, the time zone, the plan or a log
/// change; resume invalidates it for a new day. Idempotent: cancel all, schedule the plan.
@Riverpod(keepAlive: true)
Future<void> reminderSync(Ref ref) async {
  final uid = ref.watch(authSessionProvider).value?.user.id;
  final auth = ref.read(supabaseProvider).auth;
  final settings = await ref.watch(remindersProvider.future);
  final zone = ref.watch(profileProvider.select((p) => p.value?.timezone));
  if (zone == null || !ref.mounted) return;
  var list = const <PlannedReminder>[];
  if (uid != null && settings.on.isNotEmpty) {
    final plan = await ref.watch(planDaysProvider.future);
    final game = ref.watch(gamificationProvider);
    final mealsAsync = ref.watch(todayMealsProvider);
    // While these reload (a log, or another account) the old value is still shown: wait for the new one.
    if (!ref.mounted || game.isLoading || mealsAsync.isLoading) return;
    final today = game.value?.today;
    final meals = mealsAsync.value ?? const [];
    list = planReminders(
      settings: settings,
      zone: zone,
      now: DateTime.now(),
      planWeekdays: {for (final d in plan) d.weekday},
      today: TodayLog(
        logged: today?.logged ?? false,
        trained: today?.trained ?? false,
        lastMealAt: meals.isEmpty ? null : meals.map((m) => m.eatenAt).reduce((a, b) => a.isAfter(b) ? a : b),
      ),
    );
  }
  // Runs one after another, so an older run can't re-add what a newer one removed.
  _queue = _queue.then((_) async {
    await _plugin.cancelAll();
    if (auth.currentUser?.id != uid) return; // signed out or switched since this run read its data
    for (final r in list) {
      await _plugin.zonedSchedule(
        id: r.id,
        scheduledDate: tz.TZDateTime.from(r.at, tz.UTC),
        notificationDetails: _details,
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        title: r.title,
        body: r.body,
        payload: r.route,
      );
    }
  }).catchError((Object e) {
    debugPrint('reminders failed: $e');
  });
  await _queue;
}
