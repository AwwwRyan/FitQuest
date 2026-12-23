// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'workout_repository.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(workoutRepository)
final workoutRepositoryProvider = WorkoutRepositoryProvider._();

final class WorkoutRepositoryProvider
    extends
        $FunctionalProvider<
          WorkoutRepository,
          WorkoutRepository,
          WorkoutRepository
        >
    with $Provider<WorkoutRepository> {
  WorkoutRepositoryProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'workoutRepositoryProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$workoutRepositoryHash();

  @$internal
  @override
  $ProviderElement<WorkoutRepository> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  WorkoutRepository create(Ref ref) {
    return workoutRepository(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(WorkoutRepository value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<WorkoutRepository>(value),
    );
  }
}

String _$workoutRepositoryHash() => r'cbef37ae8b0f2665c0d6e66da486b27a631b6293';

@ProviderFor(recentWorkouts)
final recentWorkoutsProvider = RecentWorkoutsProvider._();

final class RecentWorkoutsProvider
    extends
        $FunctionalProvider<
          AsyncValue<List<Workout>>,
          List<Workout>,
          FutureOr<List<Workout>>
        >
    with $FutureModifier<List<Workout>>, $FutureProvider<List<Workout>> {
  RecentWorkoutsProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'recentWorkoutsProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$recentWorkoutsHash();

  @$internal
  @override
  $FutureProviderElement<List<Workout>> $createElement(
    $ProviderPointer pointer,
  ) => $FutureProviderElement(pointer);

  @override
  FutureOr<List<Workout>> create(Ref ref) {
    return recentWorkouts(ref);
  }
}

String _$recentWorkoutsHash() => r'126cb058fb1bc968cc118106a3f183bc07f11f40';

/// Profile stat; re-reads whenever the recent list is refreshed (save and delete both do that).

@ProviderFor(workoutCount)
final workoutCountProvider = WorkoutCountProvider._();

/// Profile stat; re-reads whenever the recent list is refreshed (save and delete both do that).

final class WorkoutCountProvider
    extends $FunctionalProvider<AsyncValue<int>, int, FutureOr<int>>
    with $FutureModifier<int>, $FutureProvider<int> {
  /// Profile stat; re-reads whenever the recent list is refreshed (save and delete both do that).
  WorkoutCountProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'workoutCountProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$workoutCountHash();

  @$internal
  @override
  $FutureProviderElement<int> $createElement($ProviderPointer pointer) =>
      $FutureProviderElement(pointer);

  @override
  FutureOr<int> create(Ref ref) {
    return workoutCount(ref);
  }
}

String _$workoutCountHash() => r'd303261590d10732bf3ac3cbfc42f743e69ec16e';

@ProviderFor(planDays)
final planDaysProvider = PlanDaysProvider._();

final class PlanDaysProvider
    extends
        $FunctionalProvider<
          AsyncValue<List<PlanDay>>,
          List<PlanDay>,
          FutureOr<List<PlanDay>>
        >
    with $FutureModifier<List<PlanDay>>, $FutureProvider<List<PlanDay>> {
  PlanDaysProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'planDaysProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$planDaysHash();

  @$internal
  @override
  $FutureProviderElement<List<PlanDay>> $createElement(
    $ProviderPointer pointer,
  ) => $FutureProviderElement(pointer);

  @override
  FutureOr<List<PlanDay>> create(Ref ref) {
    return planDays(ref);
  }
}

String _$planDaysHash() => r'e165e6731d595a32e19ebb837bbef2ec25502c6d';
