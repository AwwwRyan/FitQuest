// Visual check tool, not a regression test: SHOTS=1 flutter test --update-goldens test/shots_test.dart
// writes PNGs of every screen to test/_shots (git-ignored). Widget-test render, not a device screenshot.
import 'dart:io';

import 'package:flutter/services.dart';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:questfit/features/quests/data/quest_repository.dart';
import 'a11y_test.dart' as a11y show sampleGame, sampleProgress, samplePrs;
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
import 'package:questfit/features/quests/presentation/quests_screen.dart';
import 'package:questfit/features/workout/presentation/log_workout_screen.dart';
import 'package:questfit/features/workout/presentation/plan_screen.dart';
import 'package:questfit/features/workout/domain/exercises.dart';
import 'package:questfit/core/shell/app_shell.dart';
import 'package:questfit/core/widgets/glass.dart';
import 'package:questfit/core/widgets/loaders.dart';
import 'package:go_router/go_router.dart';

final _p = Profile(
  id: 'u',
  displayName: 'Aryan',
  sex: Sex.male,
  dateOfBirth: DateTime(1995, 6, 15),
  heightCm: 175,
  activityLevel: ActivityLevel.moderate,
  goal: Goal.maintain,
  timezone: 'Asia/Kolkata',
);

Future<void> _loadFonts() async {
  await (FontLoader('MaterialIcons')..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'))).load();
  for (final f in {'SpaceGrotesk': 'SpaceGrotesk.ttf', 'Inter': 'Inter.ttf'}.entries) {
    final l = FontLoader(f.key)..addFont(rootBundle.load('assets/fonts/${f.value}'));
    await l.load();
  }
}

Future<void> _settleWithImages(WidgetTester t) async {
  await t.pumpAndSettle();
  await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 600)));
  await t.pumpAndSettle();
}

void main() {
  final on = Platform.environment['SHOTS'] == '1';
  setUpAll(_loadFonts);
  Future<void> shot(
    WidgetTester t,
    String name,
    Widget screen, {
    double scale = 1,
    List<PlanDay>? plan,
    Future<void> Function()? act,
  }) async {
    t.view.physicalSize = Size(1080 * scale, 2340 * scale);
    t.view.devicePixelRatio = 2.75 * scale;
    addTearDown(t.view.reset);
    final c = ProviderContainer(
      overrides: [
        authSessionProvider.overrideWith((ref) => Stream.value(null)),
        foodRepositoryProvider.overrideWithValue(FakeFoodRepository()),
        workoutRepositoryProvider.overrideWithValue(FakeWorkoutRepository()),
        profileProvider.overrideWith((ref) async => _p),
        latestWeightProvider.overrideWith((ref) async => 75.0),
        if (plan != null) planDaysProvider.overrideWith((ref) async => plan),
      ],
    );
    addTearDown(c.dispose);
    await c.read(profileProvider.future);
    await c.read(latestWeightProvider.future);
    await t.pumpWidget(
      UncontrolledProviderScope(
        container: c,
        child: MaterialApp(theme: buildTheme(), debugShowCheckedModeBanner: false, home: screen),
      ),
    );
    await _settleWithImages(t);
    if (act != null) {
      await act();
      await _settleWithImages(t);
    }
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('_shots/$name.png'));
  }

  Widget shell(String path) {
    final r = GoRouter(
      initialLocation: path,
      routes: [
        StatefulShellRoute.indexedStack(
          builder: (_, _, s) => AppShell(shell: s),
          branches: [
            StatefulShellBranch(
              routes: [GoRoute(path: '/home', builder: (_, _) => const HomeScreen())],
            ),
            StatefulShellBranch(
              routes: [GoRoute(path: '/body', builder: (_, _) => const BodyScreen())],
            ),
            StatefulShellBranch(
              routes: [GoRoute(path: '/quests', builder: (_, _) => const QuestsScreen())],
            ),
            StatefulShellBranch(
              routes: [GoRoute(path: '/progress', builder: (_, _) => const ProgressScreen())],
            ),
          ],
        ),
      ],
    );
    return MaterialApp.router(theme: buildTheme(), routerConfig: r, debugShowCheckedModeBanner: false);
  }

  final screens = <String, Widget>{
    'sign_in': const SignInScreen(),
    'profile_form': const ProfileFormScreen(),
    'log_workout': const LogWorkoutScreen(),
    'log_food': const LogFoodScreen(),
  };
  for (final e in screens.entries) {
    testWidgets('shot ${e.key}', (t) => shot(t, e.key, e.value), skip: !on);
  }
  // Weekly plan (D-070) and exercise icons (D-073), with the Push / Pull / Legs plan applied.
  final ppl = builtInPlans.firstWhere((p) => p.name == 'Push / Pull / Legs').days;
  // Loaders keep ticking, so this one pumps a fixed time instead of settling.
  testWidgets('shot loaders', (t) async {
    t.view.physicalSize = const Size(1080, 2340);
    t.view.devicePixelRatio = 2.75;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      MaterialApp(
        theme: buildTheme(),
        debugShowCheckedModeBanner: false,
        home: const Scaffold(
          body: Padding(
            padding: EdgeInsets.fromLTRB(20, 60, 20, 0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                StepLoader(
                  title: 'Analysing your meal',
                  steps: ['Uploading your photo', 'Estimating each item', 'Ready to review'],
                  step: 1,
                  phrases: ['Eyeballing the portions…'],
                ),
                SizedBox(height: 24),
                GlossyButton(label: 'Save workout', busyLabel: 'Saving workout', busy: true, onPressed: null),
                SizedBox(height: 24),
                SkeletonList(label: 'Loading'),
              ],
            ),
          ),
        ),
      ),
    );
    await t.pump(const Duration(milliseconds: 2900 + 450)); // sweep mid-pill
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('_shots/loaders.png'));
  }, skip: !on);
  testWidgets('shot plan_week', (t) => shot(t, 'plan_week', const PlanScreen(), plan: ppl), skip: !on);
  testWidgets('shot plan_empty', (t) => shot(t, 'plan_empty', const PlanScreen(), plan: const []), skip: !on);
  testWidgets(
    'shot plan_day_sheet',
    (t) => shot(
      t,
      'plan_day_sheet',
      const PlanScreen(),
      plan: ppl,
      act: () async {
        await t.ensureVisible(find.text('Legs').first);
        await t.pumpAndSettle();
        await t.tap(find.text('Legs').first);
      },
    ),
    skip: !on,
  );
  testWidgets('shot log_no_plan', (t) => shot(t, 'log_no_plan', const LogWorkoutScreen(), plan: const []), skip: !on);
  testWidgets('shot log_today', (t) => shot(t, 'log_today', const LogWorkoutScreen(), plan: ppl), skip: !on);
  testWidgets(
    'shot log_today_started',
    (t) => shot(
      t,
      'log_today_started',
      const LogWorkoutScreen(),
      plan: ppl,
      act: () async {
        await t.tap(find.textContaining('Start '));
        await t.pumpAndSettle();
        await t.tap(find.text('Add set').first); // shows Remove set (D-077)
      },
    ),
    skip: !on,
  );
  testWidgets(
    'shot picker_cardio',
    (t) => shot(
      t,
      'picker_cardio',
      const LogWorkoutScreen(),
      plan: const [],
      act: () async {
        await t.tap(find.text('Add exercises'));
        await _settleWithImages(t);
        await t.ensureVisible(find.text('Cardio').last);
        await t.pumpAndSettle();
        await t.tap(find.text('Cardio').last);
      },
    ),
    skip: !on,
  );
  testWidgets(
    'shot picker_all',
    (t) =>
        shot(t, 'picker_all', const LogWorkoutScreen(), plan: const [], act: () => t.tap(find.text('Add exercises'))),
    skip: !on,
  );
  for (final (name, height) in [('quests_game', 2340.0), ('quests_badges', 5200.0)]) {
    testWidgets('shot $name', (t) async {
      t.view.physicalSize = Size(1080, height);
      t.view.devicePixelRatio = 2.75;
      addTearDown(t.view.reset);
      final c = ProviderContainer(
        overrides: [
          authSessionProvider.overrideWith((ref) => Stream.value(null)),
          profileProvider.overrideWith((ref) async => _p),
          latestWeightProvider.overrideWith((ref) async => 75.0),
          gamificationProvider.overrideWith((ref) async => a11y.sampleGame()),
        ],
      );
      addTearDown(c.dispose);
      await c.read(profileProvider.future);
      await t.pumpWidget(
        UncontrolledProviderScope(
          container: c,
          child: MaterialApp(
            theme: buildTheme(),
            debugShowCheckedModeBanner: false,
            home: const Scaffold(body: QuestsScreen()),
          ),
        ),
      );
      await _settleWithImages(t);
      await expectLater(find.byType(MaterialApp), matchesGoldenFile('_shots/$name.png'));
    }, skip: !on);
  }
  // Progress with sample data, one shot per range, tall enough for the whole page; plus Food over time.
  for (final (name, range, screen) in [
    ('progress_week', ProgressRange.week, const ProgressScreen() as Widget),
    ('progress_3m', ProgressRange.m3, const ProgressScreen() as Widget),
    ('progress_year', ProgressRange.year, const ProgressScreen() as Widget),
    ('progress_food', ProgressRange.month, const FoodOverTimeScreen() as Widget),
  ]) {
    testWidgets('shot $name', (t) async {
      t.view.physicalSize = const Size(1080, 6400);
      t.view.devicePixelRatio = 2.75;
      addTearDown(t.view.reset);
      final c = ProviderContainer(
        overrides: [
          authSessionProvider.overrideWith((ref) => Stream.value(null)),
          profileProvider.overrideWith((ref) async => _p),
          latestWeightProvider.overrideWith((ref) async => 75.0),
          progressProvider.overrideWith((ref, r) async => a11y.sampleProgress(r)),
          personalRecordsProvider.overrideWith((ref) async => a11y.samplePrs),
          progressSummaryProvider.overrideWith((ref, r) async => null),
        ],
      );
      addTearDown(c.dispose);
      await c.read(profileProvider.future);
      await c.read(latestWeightProvider.future);
      c.read(progressRangeSettingProvider.notifier).set(range);
      await t.pumpWidget(
        UncontrolledProviderScope(
          container: c,
          child: MaterialApp(
            theme: buildTheme(),
            debugShowCheckedModeBanner: false,
            home: Scaffold(body: screen),
          ),
        ),
      );
      await _settleWithImages(t);
      await expectLater(find.byType(MaterialApp), matchesGoldenFile('_shots/$name.png'));
    }, skip: !on);
  }
  for (final tab in ['home', 'body', 'quests', 'progress']) {
    testWidgets('shot $tab', (t) async {
      t.view.physicalSize = const Size(1080, 2340);
      t.view.devicePixelRatio = 2.75;
      addTearDown(t.view.reset);
      final c = ProviderContainer(
        overrides: [
          authSessionProvider.overrideWith((ref) => Stream.value(null)),
          foodRepositoryProvider.overrideWithValue(FakeFoodRepository()),
          workoutRepositoryProvider.overrideWithValue(FakeWorkoutRepository()),
          profileProvider.overrideWith((ref) async => _p),
          latestWeightProvider.overrideWith((ref) async => 75.0),
        ],
      );
      addTearDown(c.dispose);
      await c.read(profileProvider.future);
      await c.read(latestWeightProvider.future);
      await t.pumpWidget(UncontrolledProviderScope(container: c, child: shell('/$tab')));
      await _settleWithImages(t);
      await expectLater(find.byType(MaterialApp), matchesGoldenFile('_shots/$tab.png'));
    }, skip: !on);
  }
}
