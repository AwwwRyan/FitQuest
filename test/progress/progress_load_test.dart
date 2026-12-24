import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:questfit/core/time.dart';
import 'package:questfit/features/auth/data/auth_repository.dart';
import 'package:questfit/features/body/data/body_repository.dart';
import 'package:questfit/features/food/data/food_repository.dart';
import 'package:questfit/features/profile/data/profile_repository.dart';
import 'package:questfit/features/profile/domain/profile.dart';
import 'package:questfit/features/profile/domain/targets.dart';
import 'package:questfit/features/progress/data/progress_repository.dart';
import 'package:questfit/features/progress/domain/progress.dart';
import 'package:questfit/features/quests/data/quest_repository.dart';
import 'package:questfit/features/quests/domain/gamification.dart';
import 'package:questfit/features/workout/data/workout_repository.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Answers day_totals with one logged row per day asked for, and counts the calls.
class _Fake implements QuestRepository {
  final calls = <(DateTime, DateTime)>[];

  @override
  Future<List<DayTotal>> dayTotals(DateTime from, DateTime to) async {
    calls.add((from, to));
    return [for (var d = from; !d.isAfter(to); d = addDays(d, 1)) DayTotal(day: d, logged: true)];
  }

  @override
  Future<List<(DateTime, double)>> weights(String uid) async => [];
  @override
  dynamic noSuchMethod(Invocation i) => throw UnimplementedError('${i.memberName}');
}

void main() {
  test('every range is cut from one load: no calls on switch, each day in the right period', () async {
    const zone = 'UTC';
    final fake = _Fake();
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
        questRepositoryProvider.overrideWithValue(fake),
      ],
    );
    addTearDown(c.dispose);
    c.listen(progressDaysProvider, (_, _) {}); // the screen keeps it alive
    await c.read(authSessionProvider.future);
    await c.read(profileProvider.future);

    final today = todayIn(zone);
    await c.read(progressDaysProvider.future);
    final first = fake.calls.length;
    for (final r in ProgressRange.values) {
      final d = (await c.read(progressProvider(r).future))!;
      final p = periodFor(r, today), cmp = comparisonOf(r, p);
      // Logged every day up to today: each list is exactly its period's days.
      expect(d.current.length, today.difference(p.start).inDays + 1, reason: '$r current');
      expect(d.previous.length, cmp.end.difference(cmp.start).inDays + 1, reason: '$r previous');
      expect(d.current.every((t) => !t.day.isBefore(p.start) && !t.day.isAfter(today)), isTrue);
    }
    expect(fake.calls.length, first); // switching ranges made no calls
    for (final (a, b) in fake.calls) {
      expect(b.difference(a).inDays, lessThan(400)); // day_totals' cap
    }
  });
}
