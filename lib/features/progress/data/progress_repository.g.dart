// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'progress_repository.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(progressRepository)
final progressRepositoryProvider = ProgressRepositoryProvider._();

final class ProgressRepositoryProvider
    extends
        $FunctionalProvider<
          ProgressRepository,
          ProgressRepository,
          ProgressRepository
        >
    with $Provider<ProgressRepository> {
  ProgressRepositoryProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'progressRepositoryProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$progressRepositoryHash();

  @$internal
  @override
  $ProviderElement<ProgressRepository> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  ProgressRepository create(Ref ref) {
    return progressRepository(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(ProgressRepository value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<ProgressRepository>(value),
    );
  }
}

String _$progressRepositoryHash() =>
    r'519614d80e052bfafb4889b6e22966d542d326a4';

/// The selected range, kept for the app session (DESIGN.md "Progress").

@ProviderFor(ProgressRangeSetting)
final progressRangeSettingProvider = ProgressRangeSettingProvider._();

/// The selected range, kept for the app session (DESIGN.md "Progress").
final class ProgressRangeSettingProvider
    extends $NotifierProvider<ProgressRangeSetting, ProgressRange> {
  /// The selected range, kept for the app session (DESIGN.md "Progress").
  ProgressRangeSettingProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'progressRangeSettingProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$progressRangeSettingHash();

  @$internal
  @override
  ProgressRangeSetting create() => ProgressRangeSetting();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(ProgressRange value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<ProgressRange>(value),
    );
  }
}

String _$progressRangeSettingHash() =>
    r'ff86cd9b5dc1296b4f884a41b22589dd408c1515';

/// The selected range, kept for the app session (DESIGN.md "Progress").

abstract class _$ProgressRangeSetting extends $Notifier<ProgressRange> {
  ProgressRange build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<ProgressRange, ProgressRange>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<ProgressRange, ProgressRange>,
              ProgressRange,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}

/// Every day any range, its comparison or the grid can show, read once when Progress opens so
/// switching range never waits on the network (CALCULATIONS.md "Progress").

@ProviderFor(progressDays)
final progressDaysProvider = ProgressDaysProvider._();

/// Every day any range, its comparison or the grid can show, read once when Progress opens so
/// switching range never waits on the network (CALCULATIONS.md "Progress").

final class ProgressDaysProvider
    extends
        $FunctionalProvider<
          AsyncValue<
            ({
              Map<DateTime, DayTotal> days,
              DateTime today,
              List<(DateTime, double)> weights,
            })?
          >,
          ({
            Map<DateTime, DayTotal> days,
            DateTime today,
            List<(DateTime, double)> weights,
          })?,
          FutureOr<
            ({
              Map<DateTime, DayTotal> days,
              DateTime today,
              List<(DateTime, double)> weights,
            })?
          >
        >
    with
        $FutureModifier<
          ({
            Map<DateTime, DayTotal> days,
            DateTime today,
            List<(DateTime, double)> weights,
          })?
        >,
        $FutureProvider<
          ({
            Map<DateTime, DayTotal> days,
            DateTime today,
            List<(DateTime, double)> weights,
          })?
        > {
  /// Every day any range, its comparison or the grid can show, read once when Progress opens so
  /// switching range never waits on the network (CALCULATIONS.md "Progress").
  ProgressDaysProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'progressDaysProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$progressDaysHash();

  @$internal
  @override
  $FutureProviderElement<
    ({
      Map<DateTime, DayTotal> days,
      DateTime today,
      List<(DateTime, double)> weights,
    })?
  >
  $createElement($ProviderPointer pointer) => $FutureProviderElement(pointer);

  @override
  FutureOr<
    ({
      Map<DateTime, DayTotal> days,
      DateTime today,
      List<(DateTime, double)> weights,
    })?
  >
  create(Ref ref) {
    return progressDays(ref);
  }
}

String _$progressDaysHash() => r'b382ea75d8f414d72cf3cc0f9a597d985430f846';

/// Totals for the range and the period before it, plus the workout grid, cut from [progressDays].

@ProviderFor(progress)
final progressProvider = ProgressFamily._();

/// Totals for the range and the period before it, plus the workout grid, cut from [progressDays].

final class ProgressProvider
    extends
        $FunctionalProvider<
          AsyncValue<ProgressData?>,
          ProgressData?,
          FutureOr<ProgressData?>
        >
    with $FutureModifier<ProgressData?>, $FutureProvider<ProgressData?> {
  /// Totals for the range and the period before it, plus the workout grid, cut from [progressDays].
  ProgressProvider._({
    required ProgressFamily super.from,
    required ProgressRange super.argument,
  }) : super(
         retry: null,
         name: r'progressProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$progressHash();

  @override
  String toString() {
    return r'progressProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  $FutureProviderElement<ProgressData?> $createElement(
    $ProviderPointer pointer,
  ) => $FutureProviderElement(pointer);

  @override
  FutureOr<ProgressData?> create(Ref ref) {
    final argument = this.argument as ProgressRange;
    return progress(ref, argument);
  }

  @override
  bool operator ==(Object other) {
    return other is ProgressProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$progressHash() => r'53de4c5b1e371696edcdd53470cd9aaa4db94583';

/// Totals for the range and the period before it, plus the workout grid, cut from [progressDays].

final class ProgressFamily extends $Family
    with $FunctionalFamilyOverride<FutureOr<ProgressData?>, ProgressRange> {
  ProgressFamily._()
    : super(
        retry: null,
        name: r'progressProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  /// Totals for the range and the period before it, plus the workout grid, cut from [progressDays].

  ProgressProvider call(ProgressRange range) =>
      ProgressProvider._(argument: range, from: this);

  @override
  String toString() => r'progressProvider';
}

/// Lift and run bests over all workouts. Shares gamification's cached fold (GameMemo), so the
/// history is read once per workouts change; weights are read too so the cached bench rule stays right.

@ProviderFor(personalRecords)
final personalRecordsProvider = PersonalRecordsProvider._();

/// Lift and run bests over all workouts. Shares gamification's cached fold (GameMemo), so the
/// history is read once per workouts change; weights are read too so the cached bench rule stays right.

final class PersonalRecordsProvider
    extends
        $FunctionalProvider<AsyncValue<PrStats?>, PrStats?, FutureOr<PrStats?>>
    with $FutureModifier<PrStats?>, $FutureProvider<PrStats?> {
  /// Lift and run bests over all workouts. Shares gamification's cached fold (GameMemo), so the
  /// history is read once per workouts change; weights are read too so the cached bench rule stays right.
  PersonalRecordsProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'personalRecordsProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$personalRecordsHash();

  @$internal
  @override
  $FutureProviderElement<PrStats?> $createElement($ProviderPointer pointer) =>
      $FutureProviderElement(pointer);

  @override
  FutureOr<PrStats?> create(Ref ref) {
    return personalRecords(ref);
  }
}

String _$personalRecordsHash() => r'd9558ed365a7be7a596e676f5ffc1975fb2c1c4e';

/// The saved summary for this range and period; null when there is none or it can't be read.

@ProviderFor(progressSummary)
final progressSummaryProvider = ProgressSummaryFamily._();

/// The saved summary for this range and period; null when there is none or it can't be read.

final class ProgressSummaryProvider
    extends
        $FunctionalProvider<AsyncValue<Summary?>, Summary?, FutureOr<Summary?>>
    with $FutureModifier<Summary?>, $FutureProvider<Summary?> {
  /// The saved summary for this range and period; null when there is none or it can't be read.
  ProgressSummaryProvider._({
    required ProgressSummaryFamily super.from,
    required ProgressRange super.argument,
  }) : super(
         retry: null,
         name: r'progressSummaryProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$progressSummaryHash();

  @override
  String toString() {
    return r'progressSummaryProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  $FutureProviderElement<Summary?> $createElement($ProviderPointer pointer) =>
      $FutureProviderElement(pointer);

  @override
  FutureOr<Summary?> create(Ref ref) {
    final argument = this.argument as ProgressRange;
    return progressSummary(ref, argument);
  }

  @override
  bool operator ==(Object other) {
    return other is ProgressSummaryProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$progressSummaryHash() => r'2ae687dbab5c534f03c5df6d68a8ee68f60fc1a5';

/// The saved summary for this range and period; null when there is none or it can't be read.

final class ProgressSummaryFamily extends $Family
    with $FunctionalFamilyOverride<FutureOr<Summary?>, ProgressRange> {
  ProgressSummaryFamily._()
    : super(
        retry: null,
        name: r'progressSummaryProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  /// The saved summary for this range and period; null when there is none or it can't be read.

  ProgressSummaryProvider call(ProgressRange range) =>
      ProgressSummaryProvider._(argument: range, from: this);

  @override
  String toString() => r'progressSummaryProvider';
}
