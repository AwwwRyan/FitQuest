import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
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

/// Android tap-target (48 dp) and label guidelines on every screen,
/// at normal and 1.5x text size (no clipping or overflow errors).
Future<void> _loadFonts() async {
  for (final f in {'SpaceGrotesk': 'SpaceGrotesk.ttf', 'Inter': 'Inter.ttf'}.entries) {
    final l = FontLoader(f.key)..addFont(rootBundle.load('assets/fonts/${f.value}'));
    await l.load();
  }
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
    'log workout': const LogWorkoutScreen(),
    'log food': const LogFoodScreen(),
  };

  for (final scale in [1.0, 1.5]) {
    for (final e in screens.entries) {
      testWidgets('${e.key} @${scale}x', (t) async {
        final handle = t.ensureSemantics();
        t.view.physicalSize = const Size(1080, 2340);
        t.view.devicePixelRatio = 2.75;
        addTearDown(t.view.reset);
        final c = ProviderContainer(overrides: [
          authSessionProvider.overrideWith((ref) => Stream.value(null)),
          foodRepositoryProvider.overrideWithValue(FakeFoodRepository()),
          profileProvider.overrideWith((ref) async => profile),
          latestWeightProvider.overrideWith((ref) async => 75.0),
        ]);
        addTearDown(c.dispose);
        await c.read(profileProvider.future);
        await c.read(latestWeightProvider.future);
        await t.pumpWidget(UncontrolledProviderScope(
          container: c,
          child: MediaQuery(
            data: MediaQueryData(
                size: const Size(393, 851), textScaler: TextScaler.linear(scale)),
            child: MaterialApp(theme: buildTheme(), home: Scaffold(body: e.value)),
          ),
        ));
        await t.pumpAndSettle();
        await expectLater(t, meetsGuideline(androidTapTargetGuideline));
        await expectLater(t, meetsGuideline(labeledTapTargetGuideline));
        handle.dispose();
      });
    }
  }
}
