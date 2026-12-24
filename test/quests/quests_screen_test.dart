import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:questfit/core/theme/theme.dart';
import 'package:questfit/features/auth/data/auth_repository.dart';
import 'package:questfit/features/profile/data/profile_repository.dart';
import 'package:questfit/features/profile/domain/profile.dart';
import 'package:questfit/features/profile/domain/targets.dart';
import 'package:questfit/features/quests/data/quest_repository.dart';
import 'package:questfit/features/quests/domain/gamification.dart';
import 'package:questfit/features/quests/presentation/game_listener.dart';
import 'package:questfit/features/quests/presentation/quests_screen.dart';

final week = DateTime(2026, 12, 21);
Quest q(int slot, QuestKind k, int target, {bool freeze = false, DateTime? done}) => Quest(
  weekStart: week,
  slot: slot,
  kind: k,
  target: target,
  last: 1,
  why: 'One more than last week.',
  freeze: freeze,
  completedOn: done,
  createdDay: week,
);

Gamification game({
  List<Quest>? quests,
  Set<String> newly = const {},
  List<Quest> done = const [],
  DateTime? notice,
  bool failed = false,
}) {
  final qs = quests ?? [q(1, QuestKind.train, 4, freeze: true), q(2, QuestKind.protein, 5), q(3, QuestKind.sleep, 3)];
  return Gamification(
    streak: const StreakResult(current: 12, best: 12, held: 1, frozenDays: []),
    week: week,
    quests: qs,
    progress: {for (final x in qs) x.slot: const QuestProgress(label: '3 / 4', fraction: 0.75)},
    badges: {'streak_7': DateTime(2026, 12, 8)},
    newlyEarned: newly,
    newlyDone: done,
    freezeNotice: notice,
    questsFailed: failed,
  );
}

Future<void> pump(WidgetTester t, Gamification g) async {
  t.view.physicalSize = const Size(1080, 2340);
  t.view.devicePixelRatio = 2.75;
  addTearDown(t.view.reset);
  await t.pumpWidget(
    ProviderScope(
      overrides: [
        authSessionProvider.overrideWith((ref) => Stream.value(null)),
        profileProvider.overrideWith(
          (ref) async => Profile(
            id: 'u',
            displayName: 'A',
            sex: Sex.male,
            dateOfBirth: DateTime(1995),
            heightCm: 175,
            activityLevel: ActivityLevel.moderate,
            goal: Goal.maintain,
            timezone: 'Asia/Kolkata',
          ),
        ),
        gamificationProvider.overrideWith((ref) async => g),
      ],
      child: MaterialApp(
        theme: buildTheme(),
        home: const Scaffold(body: QuestsScreen()),
      ),
    ),
  );
  await t.pumpAndSettle();
}

void main() {
  group('gameToast', () {
    test('nothing new, nothing to say', () => expect(gameToast(game()), isNull));
    test('a badge quest names its badge once', () {
      final done = q(2, QuestKind.protein, 5, done: week);
      expect(
        gameToast(game(done: [done], newly: {'q_protein'})),
        'Quest done: Hit your protein on 5 days. Badge earned: Protein quest.',
      );
    });
    test('a freeze quest says so; more than 2 badges become one line', () {
      final done = q(1, QuestKind.train, 4, freeze: true, done: week);
      expect(
        gameToast(game(done: [done], newly: {'first_log', 'streak_7', 'first_workout'})),
        'Quest done: Train on 4 days. Freeze earned. 3 badges earned. See them in Quests.',
      );
    });
    test('freeze notice names the day and the streak', () {
      expect(gameToast(game(notice: DateTime(2026, 12, 22))), 'A freeze kept your 12-day streak going on Tuesday.');
    });
  });

  testWidgets('quest cards read as one line each, with their reward', (t) async {
    final h = t.ensureSemantics();
    await pump(t, game());
    expect(find.text('0 / 3'), findsOneWidget);
    expect(find.text('Freezes: 1 of 2'), findsOneWidget);
    expect(find.bySemanticsLabel('Train on 4 days, 3 of 4, reward streak freeze'), findsOneWidget);
    expect(find.bySemanticsLabel('Hit your protein on 5 days, 3 of 4, reward Protein quest badge'), findsOneWidget);
    expect(find.text('1 of 28'), findsOneWidget);
    h.dispose();
  });

  testWidgets('a badge opens its sheet with how to earn it', (t) async {
    final h = t.ensureSemantics();
    await pump(t, game());
    final badge = find.bySemanticsLabel('7-day streak, earned 8 December 2026');
    await t.ensureVisible(badge);
    await t.pumpAndSettle();
    await t.tap(badge);
    await t.pumpAndSettle();
    expect(find.text('Reach a 7-day streak.'), findsOneWidget);
    expect(find.text('Earned 8 Dec 2026'), findsOneWidget);
    h.dispose();
  });

  testWidgets('failed quests show Retry', (t) async {
    await pump(t, game(quests: const [], failed: true));
    expect(find.text("Couldn't load this week's quests."), findsOneWidget);
    expect(find.text('Retry'), findsOneWidget);
  });
}
