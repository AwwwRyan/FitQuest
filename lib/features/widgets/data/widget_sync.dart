import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:home_widget/home_widget.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show Supabase;

import '../../../core/launch_route.dart';
import '../../../core/time.dart';
import '../../auth/data/auth_repository.dart';
import '../../food/data/food_repository.dart';
import '../../food/domain/meal.dart';
import '../../profile/data/profile_repository.dart';
import '../../quests/data/quest_repository.dart';
import '../../quests/domain/gamification.dart' show isoDate;

part 'widget_sync.g.dart';

// Home-screen widget data (D-114, D-115). The Glance widgets (android/.../Widgets.kt) only draw
// what is pushed here. Never weight or calories left.

const _receivers = ['QuickLogWidgetReceiver', 'WaterWidgetReceiver', 'TodayWidgetReceiver', 'MealsWidgetReceiver', 'CalendarWidgetReceiver'];

/// Once, before runApp: a widget tap (questfit://app/log-food and so on) becomes the pending route.
void listenWidgetLaunches() => HomeWidget.launches<String>((u) => u.path).listen(offerRoute, onError: (_) {});

Future<void> _queue = Future.value();

/// One push at a time, so a sign-out clear can't be overtaken by an older update. A push of an
/// account's data ([forUid]) is dropped if that account is no longer the one signed in.
Future<void> _push(Map<String, Object?> data, {String? forUid}) => _queue = _queue.then((_) async {
  if (forUid != null && Supabase.instance.client.auth.currentUser?.id != forUid) return;
  try {
    for (final e in data.entries) {
      await HomeWidget.saveWidgetData(e.key, e.value);
    }
    for (final r in _receivers) {
      await HomeWidget.updateWidget(qualifiedAndroidName: 'dev.aryansrivastava.questfit.$r');
    }
  } catch (e) {
    debugPrint('widget update failed: $e'); // widgets keep their last state
  }
});

/// The values the widgets read, as stored on the phone.
@visibleForTesting
Map<String, Object?> widgetData(Gamification g, String zone, int proteinTarget, int waterTarget, List<Meal> meals) {
  final today = todayIn(zone);
  final newest = [...meals]..sort((a, b) => b.eatenAt.compareTo(a.eatenAt));
  return {
    'signed_in': true,
    'zone': zone,
    'day': isoDate(today),
    'protein': g.today?.proteinG.round() ?? 0,
    'protein_target': proteinTarget,
    'water_ml': g.today?.waterMl ?? 0,
    'water_target': waterTarget,
    'streak': g.streak.current,
    // One meal per line, newest first: "epoch millis|item names" (the widget formats the time).
    'meals': [
      for (final m in newest.take(4))
        '${m.eatenAt.millisecondsSinceEpoch}|${m.items.map((i) => i.name).join(', ').replaceAll('\n', ' ')}',
    ].join('\n'),
    // The workout calendar: this month and the days in it with a workout.
    'month': isoDate(today).substring(0, 7),
    'trained': [
      for (final d in g.trainedDays)
        if (d.year == today.year && d.month == today.month) d.day,
    ].join(','),
  };
}

/// Signed out, account deleted or session lost: the widgets show "Sign in to QuestFit".
Future<void> clearWidgets() => _push({
  for (final k in ['zone', 'day', 'protein', 'protein_target', 'water_ml', 'water_target', 'streak', 'meals', 'month', 'trained', 'quests']) k: null,
  'signed_in': false,
});

/// Pushes today's numbers whenever the game state (which follows every log), meals or targets change.
@Riverpod(keepAlive: true)
Future<void> widgetSync(Ref ref) async {
  final uid = ref.watch(authSessionProvider).value?.user.id;
  final game = ref.watch(gamificationProvider);
  final zone = ref.watch(profileProvider.select((p) => p.value?.timezone));
  final t = ref.watch(targetsProvider);
  final mealsAsync = ref.watch(todayMealsProvider);
  // While these reload (a log, or another account) the old value is still shown: wait for the new one.
  if (uid == null || game.isLoading || mealsAsync.isLoading) return;
  final g = game.value, meals = mealsAsync.value;
  if (g == null || zone == null || t == null || meals == null) return;
  await _push(widgetData(g, zone, t.proteinG.round(), t.waterMl, meals), forUid: uid);
}
