import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:questfit/features/food/data/food_repository.dart';
import 'package:questfit/features/workout/data/workout_repository.dart';
import 'fake_food.dart';
import 'package:questfit/core/theme/theme.dart';
import 'package:questfit/features/auth/data/auth_repository.dart';
import 'package:questfit/features/auth/presentation/sign_in_screen.dart';
import 'package:questfit/features/body/presentation/body_screen.dart';
import 'package:questfit/features/food/presentation/log_food_screen.dart';
import 'package:questfit/features/home/presentation/home_screen.dart';
import 'package:questfit/features/profile/data/profile_repository.dart';
import 'package:questfit/features/profile/domain/profile.dart';
import 'package:questfit/features/profile/domain/targets.dart';
import 'package:questfit/features/profile/presentation/profile_form_screen.dart';
import 'package:questfit/features/progress/data/progress_repository.dart';
import 'package:questfit/features/progress/domain/progress.dart';
import 'package:questfit/features/progress/presentation/food_over_time_screen.dart';
import 'package:questfit/features/progress/presentation/progress_screen.dart';
import 'package:questfit/features/workout/domain/workout.dart';
import 'package:questfit/features/quests/data/quest_repository.dart';
import 'package:questfit/features/quests/domain/gamification.dart';
import 'package:questfit/features/quests/presentation/quests_screen.dart';
import 'package:questfit/features/workout/presentation/plan_screen.dart';
import 'package:questfit/features/workout/domain/exercises.dart';
import 'package:questfit/features/workout/presentation/log_workout_screen.dart';

/// Android tap-target (48 dp) and label guidelines on every screen,
/// at normal and 1.5x text size (no clipping or overflow errors).
Future<void> _loadFonts() async {
  for (final f in {'SpaceGrotesk': 'SpaceGrotesk.ttf', 'Inter': 'Inter.ttf'}.entries) {
    final l = FontLoader(f.key)..addFont(rootBundle.load('assets/fonts/${f.value}'));
    await l.load();
  }
}

/// Progress for [r] ending 23 Dec 2026: workouts, runs, meals, sleep and two weigh-ins.
ProgressData sampleProgress(ProgressRange r) {
  final today = DateTime(2026, 12, 23);
  final p = periodFor(r, today), cmp = comparisonOf(r, p);
  DayTotal day(DateTime d) => DayTotal(
    day: d,
    logged: d.day % 3 != 0,
    meals: d.day % 3 != 0 ? 3 : 0,
    kcal: 2100,
    proteinG: 115,
    sleepMin: d.day.isEven ? 430 : null,
    trained: d.day % 2 == 1,
    workouts: d.day % 2,
    runKm: d.day % 4 == 1 ? 5.2 : 0,
  );
  List<DayTotal> span(DateTime a, DateTime b) => [for (var d = a; !d.isAfter(b); d = addDays(d, 1)) day(d)];
  final grid = span(gridFrom(today), today);
  return ProgressData(
    range: r,
    today: today,
    period: p,
    comparison: cmp,
    current: span(p.start, p.end),
    previous: span(cmp.start, cmp.end),
    grid: {for (final t in grid) t.day: t},
    weights: [(DateTime(2026, 12, 10), 72.6), (DateTime(2026, 12, 22), 72.4)],
  );
}

const samplePrs = PrStats(
  lifts: {'bench press': 62.5, 'squat': 80},
  runs: RunBests(longestKm: 10.2, best5kS: 1660, best10kS: 3420),
);

/// A week in progress: one freeze quest done, two open, a few badges.
Gamification sampleGame() {
  final week = DateTime(2026, 12, 21);
  Quest q(int slot, QuestKind k, int target, {bool freeze = false, DateTime? done}) => Quest(
    weekStart: week,
    slot: slot,
    kind: k,
    target: target,
    last: target - 1,
    why: 'You did ${target - 1} last week. One more.',
    freeze: freeze,
    completedOn: done,
    createdDay: week,
  );
  final qs = [
    q(1, QuestKind.train, 4, freeze: true),
    q(2, QuestKind.protein, 5),
    q(3, QuestKind.sleep, 3, done: DateTime(2026, 12, 23)),
  ];
  return Gamification(
    streak: const StreakResult(current: 12, best: 12, held: 1, frozenDays: []),
    week: week,
    quests: qs,
    progress: {
      1: const QuestProgress(label: '3 / 4', fraction: 0.75),
      2: const QuestProgress(label: '2 / 5', fraction: 0.4),
      3: QuestProgress(label: '3 / 3', fraction: 1, completedOn: DateTime(2026, 12, 23)),
    },
    badges: {'first_log': DateTime(2026, 12, 1), 'streak_7': DateTime(2026, 12, 8), 'first_pr': DateTime(2026, 12, 10)},
  );
}

void main() {
  setUpAll(_loadFonts);
  final profile = Profile(
    id: 'u',
    displayName: 'Aryan',
    sex: Sex.male,
    dateOfBirth: DateTime(1995, 6, 15),
    heightCm: 175,
    activityLevel: ActivityLevel.moderate,
    goal: Goal.maintain,
    timezone: 'Asia/Kolkata',
  );
  final screens = <String, Widget>{
    'sign in': const SignInScreen(),
    'profile form': const ProfileFormScreen(),
    'home': const HomeScreen(),
    'body': const BodyScreen(),
    'quests': const QuestsScreen(),
    'progress': const ProgressScreen(),
    'food over time': const FoodOverTimeScreen(),
    'log workout': const LogWorkoutScreen(),
    'log food': const LogFoodScreen(),
    'weekly plan': const PlanScreen(),
  };

  for (final scale in [1.0, 1.5]) {
    for (final e in screens.entries) {
      testWidgets('${e.key} @${scale}x', (t) async {
        final handle = t.ensureSemantics();
        t.view.physicalSize = const Size(1080, 2340);
        t.view.devicePixelRatio = 2.75;
        addTearDown(t.view.reset);
        final c = ProviderContainer(
          overrides: [
            authSessionProvider.overrideWith((ref) => Stream.value(null)),
            foodRepositoryProvider.overrideWithValue(FakeFoodRepository()),
            workoutRepositoryProvider.overrideWithValue(FakeWorkoutRepository()),
            profileProvider.overrideWith((ref) async => profile),
            latestWeightProvider.overrideWith((ref) async => 75.0),
            gamificationProvider.overrideWith((ref) async => sampleGame()),
            progressProvider.overrideWith((ref, r) async => sampleProgress(r)),
            personalRecordsProvider.overrideWith((ref) async => samplePrs),
            progressSummaryProvider.overrideWith(
              (ref, r) async => Summary(const [
                'You trained 2 more days than last week.',
                'Protein landed near your target on most days with meals.',
                'Sleep averaged just over 7 hours.',
              ], DateTime(2026, 12, 23, 9)),
            ),
          ],
        );
        addTearDown(c.dispose);
        await c.read(profileProvider.future);
        await c.read(latestWeightProvider.future);
        await t.pumpWidget(
          UncontrolledProviderScope(
            container: c,
            child: MediaQuery(
              data: MediaQueryData(size: const Size(393, 851), textScaler: TextScaler.linear(scale)),
              child: MaterialApp(
                theme: buildTheme(),
                home: Scaffold(body: e.value),
              ),
            ),
          ),
        );
        await t.pumpAndSettle();
        await expectLater(t, meetsGuideline(androidTapTargetGuideline));
        await expectLater(t, meetsGuideline(labeledTapTargetGuideline));
        handle.dispose();
      });
    }
  }

  // Today's plan started: session cards with steppers, at the larger text size.
  // Also a narrow 360 dp phone with a three-digit weight, where the steppers are tightest.
  for (final (w, scale) in [(393.0, 1.5), (360.0, 1.3)]) {
    testWidgets('log workout session ${w.toInt()} dp @${scale}x', (t) async {
      final handle = t.ensureSemantics();
      t.view.physicalSize = Size(w * 2.75, 2340);
      t.view.devicePixelRatio = 2.75;
      addTearDown(t.view.reset);
      final c = ProviderContainer(
        overrides: [
          authSessionProvider.overrideWith((ref) => Stream.value(null)),
          workoutRepositoryProvider.overrideWithValue(FakeWorkoutRepository()),
          profileProvider.overrideWith((ref) async => profile),
          latestWeightProvider.overrideWith((ref) async => 75.0),
          planDaysProvider.overrideWith(
            (ref) async => [
              for (var w = 1; w <= 7; w++) PlanDay(weekday: w, title: 'Push', exercises: const ['bench press', 'run']),
            ],
          ),
        ],
      );
      addTearDown(c.dispose);
      await c.read(profileProvider.future);
      await c.read(planDaysProvider.future);
      await t.pumpWidget(
        UncontrolledProviderScope(
          container: c,
          child: MediaQuery(
            data: MediaQueryData(size: Size(w, 851), textScaler: TextScaler.linear(scale)),
            child: MaterialApp(theme: buildTheme(), home: const LogWorkoutScreen()),
          ),
        ),
      );
      await t.pumpAndSettle();
      await t.tap(find.text('Start Push'));
      await t.pumpAndSettle();
      expect(find.text('Bench press'), findsWidgets);
      await t.tap(find.bySemanticsLabel('Increase reps, set 1'));
      await t.pumpAndSettle();
      expect(find.text('9'), findsOneWidget);
      for (var i = 0; i < 41; i++) {
        await t.tap(find.bySemanticsLabel(RegExp(r'^Increase weight, set 1$')));
        await t.pump();
      }
      await t.pumpAndSettle();
      expect(find.text('102.5'), findsOneWidget);
      // Add a set, then remove it again (D-077).
      final add = find.text('Add set').first;
      await Scrollable.ensureVisible(t.element(add), alignment: 0.5); // clear of the save bar
      await t.pumpAndSettle();
      await t.tap(add);
      await t.pumpAndSettle();
      expect(find.bySemanticsLabel('Increase reps, set 2'), findsOneWidget);
      final remove = find.bySemanticsLabel('Remove set 2 of Bench press');
      await Scrollable.ensureVisible(t.element(remove), alignment: 0.5);
      await t.pumpAndSettle();
      await t.tap(remove);
      await t.pumpAndSettle();
      expect(find.bySemanticsLabel('Increase reps, set 2'), findsNothing);
      expect(find.bySemanticsLabel(RegExp(r'^Remove set \d of Bench press$')), findsNothing); // one set left
      // Text described but not added: Save asks first (D-078).
      final run = find.byTooltip('Remove Run'); // an empty cardio row keeps Save disabled
      await Scrollable.ensureVisible(t.element(run), alignment: 0.5);
      await t.pump(const Duration(milliseconds: 600));
      await t.tap(run);
      await t.pump(const Duration(milliseconds: 600));
      await Scrollable.ensureVisible(t.element(find.text('Describe it')), alignment: 0.5);
      await t.pump(const Duration(milliseconds: 600));
      await t.tap(find.text('Describe it'));
      await t.pump(const Duration(milliseconds: 600));
      await t.enterText(find.widgetWithText(TextField, 'Describe your workout'), 'then 3x10 dips');
      await t.tap(find.text('Save workout'));
      await t.pump(const Duration(milliseconds: 600));
      expect(find.text('Add what you described?'), findsOneWidget);
      await t.tap(find.text('Save without it'));
      await t.pump(const Duration(milliseconds: 600));
      expect(find.text('then 3x10 dips'), findsNothing); // cleared; the fake repo then fails the save
      expect(find.textContaining("couldn't save"), findsOneWidget);
      await expectLater(t, meetsGuideline(androidTapTargetGuideline));
      await expectLater(t, meetsGuideline(labeledTapTargetGuideline));
      handle.dispose();
    });
  }
}
