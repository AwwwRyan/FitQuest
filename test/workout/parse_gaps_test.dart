import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:questfit/core/theme/theme.dart';
import 'package:questfit/features/auth/data/auth_repository.dart';
import 'package:questfit/features/workout/data/workout_repository.dart';
import 'package:questfit/features/workout/domain/workout.dart';
import 'package:questfit/features/workout/presentation/log_workout_screen.dart';

import '../fake_food.dart';

/// The AI heard the exercises but not every number (D-080).
class _GapsRepo extends FakeWorkoutRepository {
  @override
  Future<ParsedWorkout> parse(String text) async => const ParsedWorkout(
    title: null,
    provider: 'gemini',
    model: 'm',
    entries: [
      WorkoutEntry(kind: 'strength', exercise: 'calf raises', weightKg: 40), // no reps
      WorkoutEntry(kind: 'strength', exercise: 'lat pulldown', reps: 10), // no weight
    ],
  );
}

void main() {
  testWidgets('a workout with unread numbers still loads, with the blanks marked', (t) async {
    final handle = t.ensureSemantics();
    t.view.physicalSize = const Size(1080, 2340);
    t.view.devicePixelRatio = 2.75;
    addTearDown(t.view.reset);
    final c = ProviderContainer(
      overrides: [
        authSessionProvider.overrideWith((ref) => Stream.value(null)),
        workoutRepositoryProvider.overrideWithValue(_GapsRepo()),
        planDaysProvider.overrideWith((ref) async => []),
      ],
    );
    addTearDown(c.dispose);
    await t.pumpWidget(
      UncontrolledProviderScope(
        container: c,
        child: MaterialApp(theme: buildTheme(), home: const LogWorkoutScreen()),
      ),
    );
    await t.pumpAndSettle();
    await t.tap(find.text('Describe it'));
    await t.pumpAndSettle();
    await t.enterText(find.byType(TextField), 'calf raises at 40 then lat pull down 10');
    await t.pump();
    await t.tap(find.text('Fill it in for me'));
    await t.pump(const Duration(seconds: 1)); // parse + the finished-checklist hold
    await t.pump(const Duration(milliseconds: 600));

    expect(find.text('Calf raise'), findsOneWidget); // plural mapped to the library name
    expect(find.text('Lat pulldown'), findsOneWidget);
    expect(find.text('Added 2 rows. Fill in the 2 marked ones.'), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp(r'^Not set, reps, set 1')), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp(r'^Not set, weight, set 1')), findsOneWidget);
    handle.dispose();
  });
}
