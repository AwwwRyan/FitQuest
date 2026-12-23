// Visual check tool, not a regression test: SHOTS=1 flutter test --update-goldens test/shots_test.dart
// writes PNGs of every screen to test/_shots (git-ignored). Widget-test render, not a device screenshot.
import 'dart:io';

import 'package:flutter/services.dart';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:questfit/features/food/data/food_repository.dart';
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
import 'package:questfit/features/progress/presentation/progress_screen.dart';
import 'package:questfit/features/quests/presentation/quests_screen.dart';
import 'package:questfit/features/workout/presentation/log_workout_screen.dart';
import 'package:questfit/core/shell/app_shell.dart';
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
  Future<void> shot(WidgetTester t, String name, Widget screen, {double scale = 1}) async {
    t.view.physicalSize = Size(1080 * scale, 2340 * scale);
    t.view.devicePixelRatio = 2.75 * scale;
    addTearDown(t.view.reset);
    final c = ProviderContainer(overrides: [
      authSessionProvider.overrideWith((ref) => Stream.value(null)),
          foodRepositoryProvider.overrideWithValue(FakeFoodRepository()),
      profileProvider.overrideWith((ref) async => _p),
      latestWeightProvider.overrideWith((ref) async => 75.0),
    ]);
    addTearDown(c.dispose);
    await c.read(profileProvider.future);
    await c.read(latestWeightProvider.future);
    await t.pumpWidget(UncontrolledProviderScope(
      container: c,
      child: MaterialApp(theme: buildTheme(), debugShowCheckedModeBanner: false, home: screen),
    ));
    await _settleWithImages(t);
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('_shots/$name.png'));
  }

  Widget shell(String path) {
    final r = GoRouter(initialLocation: path, routes: [
      StatefulShellRoute.indexedStack(
        builder: (_, _, s) => AppShell(shell: s),
        branches: [
          StatefulShellBranch(routes: [GoRoute(path: '/home', builder: (_, _) => const HomeScreen())]),
          StatefulShellBranch(routes: [GoRoute(path: '/body', builder: (_, _) => const BodyScreen())]),
          StatefulShellBranch(routes: [GoRoute(path: '/quests', builder: (_, _) => const QuestsScreen())]),
          StatefulShellBranch(routes: [GoRoute(path: '/progress', builder: (_, _) => const ProgressScreen())]),
        ],
      ),
    ]);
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
  for (final tab in ['home', 'body', 'quests', 'progress']) {
    testWidgets('shot $tab', (t) async {
      t.view.physicalSize = const Size(1080, 2340);
      t.view.devicePixelRatio = 2.75;
      addTearDown(t.view.reset);
      final c = ProviderContainer(overrides: [
        authSessionProvider.overrideWith((ref) => Stream.value(null)),
          foodRepositoryProvider.overrideWithValue(FakeFoodRepository()),
        profileProvider.overrideWith((ref) async => _p),
        latestWeightProvider.overrideWith((ref) async => 75.0),
      ]);
      addTearDown(c.dispose);
      await c.read(profileProvider.future);
      await c.read(latestWeightProvider.future);
      await t.pumpWidget(UncontrolledProviderScope(container: c, child: shell('/$tab')));
      await _settleWithImages(t);
      await expectLater(find.byType(MaterialApp), matchesGoldenFile('_shots/$tab.png'));
    }, skip: !on);
  }
}
