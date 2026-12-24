// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'health_sync.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(healthService)
final healthServiceProvider = HealthServiceProvider._();

final class HealthServiceProvider
    extends $FunctionalProvider<HealthService, HealthService, HealthService>
    with $Provider<HealthService> {
  HealthServiceProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'healthServiceProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$healthServiceHash();

  @$internal
  @override
  $ProviderElement<HealthService> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  HealthService create(Ref ref) {
    return healthService(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(HealthService value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<HealthService>(value),
    );
  }
}

String _$healthServiceHash() => r'6de0971bd14b499e6df0482cd72e555cafba015f';

@ProviderFor(healthState)
final healthStateProvider = HealthStateProvider._();

final class HealthStateProvider
    extends $FunctionalProvider<AsyncValue<HcState>, HcState, FutureOr<HcState>>
    with $FutureModifier<HcState>, $FutureProvider<HcState> {
  HealthStateProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'healthStateProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$healthStateHash();

  @$internal
  @override
  $FutureProviderElement<HcState> $createElement($ProviderPointer pointer) =>
      $FutureProviderElement(pointer);

  @override
  FutureOr<HcState> create(Ref ref) {
    return healthState(ref);
  }
}

String _$healthStateHash() => r'f6cbaeaa771aaa654e324551abcd82ca568ad860';

@ProviderFor(healthSessions)
final healthSessionsProvider = HealthSessionsProvider._();

final class HealthSessionsProvider
    extends
        $FunctionalProvider<
          AsyncValue<List<HcSession>>,
          List<HcSession>,
          FutureOr<List<HcSession>>
        >
    with $FutureModifier<List<HcSession>>, $FutureProvider<List<HcSession>> {
  HealthSessionsProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'healthSessionsProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$healthSessionsHash();

  @$internal
  @override
  $FutureProviderElement<List<HcSession>> $createElement(
    $ProviderPointer pointer,
  ) => $FutureProviderElement(pointer);

  @override
  FutureOr<List<HcSession>> create(Ref ref) {
    return healthSessions(ref);
  }
}

String _$healthSessionsHash() => r'ea21dd796f1aa3ec291c7d97855fbf795933ea83';

/// Syncs once per app process after sign-in and profile load (watched by the shell). Silent on failure.

@ProviderFor(healthAutoSync)
final healthAutoSyncProvider = HealthAutoSyncProvider._();

/// Syncs once per app process after sign-in and profile load (watched by the shell). Silent on failure.

final class HealthAutoSyncProvider
    extends $FunctionalProvider<AsyncValue<void>, void, FutureOr<void>>
    with $FutureModifier<void>, $FutureProvider<void> {
  /// Syncs once per app process after sign-in and profile load (watched by the shell). Silent on failure.
  HealthAutoSyncProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'healthAutoSyncProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$healthAutoSyncHash();

  @$internal
  @override
  $FutureProviderElement<void> $createElement($ProviderPointer pointer) =>
      $FutureProviderElement(pointer);

  @override
  FutureOr<void> create(Ref ref) {
    return healthAutoSync(ref);
  }
}

String _$healthAutoSyncHash() => r'9f857c382d5c1534467a4b27951d193b6210e819';
