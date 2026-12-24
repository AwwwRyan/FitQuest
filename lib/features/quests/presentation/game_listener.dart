import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/time.dart';
import '../../../core/widgets/glass_kit.dart';
import '../../body/data/health_sync.dart';
import '../../profile/data/profile_repository.dart';
import '../../progress/data/progress_repository.dart';
import '../data/quest_repository.dart';
import '../domain/gamification.dart';

/// Around the tab shell: shows quest, badge and freeze toasts on any tab, and refreshes the
/// Health Connect sync and the game state when the app comes back (ARCHITECTURE.md "Gamification").
class GameListener extends ConsumerStatefulWidget {
  const GameListener({super.key, required this.child});
  final Widget child;

  @override
  ConsumerState<GameListener> createState() => _GameListenerState();
}

class _GameListenerState extends ConsumerState<GameListener> {
  late final AppLifecycleListener _life;
  DateTime? _day;

  @override
  void initState() {
    super.initState();
    _life = AppLifecycleListener(
      onResume: () {
        ref.invalidate(healthAutoSyncProvider);
        final zone = ref.read(profileProvider).value?.timezone;
        if (zone == null) return;
        final today = todayIn(zone);
        if (_day != null && today != _day) {
          ref.invalidate(gamificationProvider);
          ref.invalidate(progressDaysProvider); // periods and "today" moved on
          ref.invalidate(progressSummaryProvider);
        }
        _day = today;
      },
    );
  }

  @override
  void dispose() {
    _life.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(gamificationProvider, (_, next) {
      final g = next.value;
      if (g == null) return;
      final zone = ref.read(profileProvider).value?.timezone;
      if (zone != null) _day ??= todayIn(zone);
      final msg = gameToast(g);
      if (msg != null) showGlassToast(ScaffoldMessenger.of(context), msg, icon: Icons.emoji_events_outlined);
    });
    return widget.child;
  }
}

/// One toast for everything new in a load (a second toast would hide the first).
String? gameToast(Gamification g) {
  final parts = <String>[];
  final told = <String>{};
  for (final q in g.newlyDone) {
    final badge = 'q_${q.kind.name}';
    if (!q.freeze && g.newlyEarned.contains(badge)) {
      told.add(badge);
      parts.add('Quest done: ${q.title}. Badge earned: ${badgeDef(badge)!.name}.');
    } else {
      parts.add('Quest done: ${q.title}.${q.freeze ? ' Freeze earned.' : ''}');
    }
  }
  final rest = g.newlyEarned.difference(told);
  if (rest.length > 2) {
    parts.add('${rest.length} badges earned. See them in Quests.');
  } else {
    for (final k in rest) {
      parts.add('Badge earned: ${badgeDef(k)!.name}.');
    }
  }
  final f = g.freezeNotice;
  if (f != null) {
    parts.add('A freeze kept your ${g.streak.current}-day streak going on ${DateFormat('EEEE').format(f)}.');
  }
  return parts.isEmpty ? null : parts.join(' ');
}
