import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:questfit/core/time.dart';
import 'package:questfit/features/auth/data/auth_repository.dart';
import 'package:questfit/features/body/data/body_repository.dart';
import 'package:questfit/features/body/data/health_sync.dart';
import 'package:questfit/features/food/data/food_repository.dart';
import 'package:questfit/features/profile/data/profile_repository.dart';
import 'package:questfit/features/profile/domain/profile.dart';
import 'package:questfit/features/profile/domain/targets.dart';
import 'package:questfit/features/quests/data/quest_repository.dart';
import 'package:questfit/features/quests/domain/gamification.dart';
import 'package:questfit/features/workout/data/workout_repository.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// The server makes this week's quests when `generate` finishes.
class _FakeQuests implements QuestRepository {
  _FakeQuests(this.week);
  final DateTime week;
  final gate = Completer<void>();
  var generates = 0;
  var made = <Quest>[];

  @override
  Future<void> generate(Targets? t) async {
    generates++;
    await gate.future;
    made = [
      for (final (i, k) in [QuestKind.log, QuestKind.train, QuestKind.sleep].indexed)
        Quest(weekStart: week, slot: i + 1, kind: k, target: 2, last: 0, why: 'x', freeze: i == 0, createdDay: week),
    ];
  }

  @override
  Future<List<Quest>> quests(String uid, DateTime since, String zone) async => made;
  @override
  Future<List<DateTime>> logDays() async => [];
  @override
  Future<List<DayTotal>> dayTotals(DateTime from, DateTime to) async => [];
  @override
  Future<Map<String, DateTime>> badges(String uid) async => {};
  @override
  Future<Set<String>> award(String uid, Set<String> keys, DateTime day) async => {};
  @override
  Future<List<HistoryWorkout>> history(String uid) async => [];
  @override
  Future<List<(DateTime, double)>> weights(String uid) async => [];
  @override
  dynamic noSuchMethod(Invocation i) => throw UnimplementedError('${i.memberName}');
}

class _Workouts implements WorkoutRepository {
  @override
  Future<int> count(String uid) async => 0;
  @override
  dynamic noSuchMethod(Invocation i) => throw UnimplementedError('${i.memberName}');
}

void main() {
  test('a rebuild while quests are being made waits for that request instead of failing', () async {
    const zone = 'UTC';
    final fake = _FakeQuests(mondayOf(todayIn(zone)));
    final session = Session(
      accessToken: 't',
      tokenType: 'bearer',
      user: const User(id: 'u1', appMetadata: {}, userMetadata: {}, aud: '', createdAt: ''),
    );
    final c = ProviderContainer(
      overrides: [
        authSessionProvider.overrideWith((ref) => Stream.value(session)),
        profileProvider.overrideWith(
          (ref) async => Profile(
            id: 'u1',
            displayName: 'A',
            sex: Sex.male,
            dateOfBirth: DateTime(1995),
            heightCm: 175,
            activityLevel: ActivityLevel.moderate,
            goal: Goal.maintain,
            timezone: zone,
          ),
        ),
        latestWeightProvider.overrideWith((ref) async => 75.0),
        todayMealsProvider.overrideWith((ref) async => []),
        recentMealsProvider.overrideWith((ref) async => []),
        todayWaterProvider.overrideWith((ref) async => []),
        lastNightProvider.overrideWith((ref) async => null),
        recentWorkoutsProvider.overrideWith((ref) async => []),
        healthAutoSyncProvider.overrideWith((ref) async {}),
        questRepositoryProvider.overrideWithValue(fake),
        workoutRepositoryProvider.overrideWithValue(_Workouts()),
      ],
    );
    addTearDown(c.dispose);
    c.listen(gamificationProvider, (_, _) {}); // keep it alive and building
    await c.read(authSessionProvider.future);
    await c.read(profileProvider.future);
    await c.read(latestWeightProvider.future);
    await c.read(healthAutoSyncProvider.future);

    // Let the first load reach generate, then rebuild while it waits (a log provider finishing).
    while (fake.generates == 0) {
      await Future<void>.delayed(Duration.zero);
    }
    c.invalidate(gamificationProvider);
    await Future<void>.delayed(const Duration(milliseconds: 10));
    fake.gate.complete();

    final g = await c.read(gamificationProvider.future);
    expect(fake.generates, 1);
    expect(g!.questsFailed, isFalse);
    expect(g.quests.length, 3);
  });
}
