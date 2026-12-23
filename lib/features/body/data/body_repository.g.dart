// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'body_repository.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(bodyRepository)
final bodyRepositoryProvider = BodyRepositoryProvider._();

final class BodyRepositoryProvider
    extends $FunctionalProvider<BodyRepository, BodyRepository, BodyRepository>
    with $Provider<BodyRepository> {
  BodyRepositoryProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'bodyRepositoryProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$bodyRepositoryHash();

  @$internal
  @override
  $ProviderElement<BodyRepository> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  BodyRepository create(Ref ref) {
    return bodyRepository(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(BodyRepository value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<BodyRepository>(value),
    );
  }
}

String _$bodyRepositoryHash() => r'2cf67a69b34d663fc8f4ef8733c7ddc2565a9fea';

@ProviderFor(todayWater)
final todayWaterProvider = TodayWaterProvider._();

final class TodayWaterProvider
    extends
        $FunctionalProvider<
          AsyncValue<List<WaterEntry>>,
          List<WaterEntry>,
          FutureOr<List<WaterEntry>>
        >
    with $FutureModifier<List<WaterEntry>>, $FutureProvider<List<WaterEntry>> {
  TodayWaterProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'todayWaterProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$todayWaterHash();

  @$internal
  @override
  $FutureProviderElement<List<WaterEntry>> $createElement(
    $ProviderPointer pointer,
  ) => $FutureProviderElement(pointer);

  @override
  FutureOr<List<WaterEntry>> create(Ref ref) {
    return todayWater(ref);
  }
}

String _$todayWaterHash() => r'f346aae61c38a65b2299c630c3b3532b759ff463';

@ProviderFor(lastNight)
final lastNightProvider = LastNightProvider._();

final class LastNightProvider
    extends
        $FunctionalProvider<
          AsyncValue<SleepNight?>,
          SleepNight?,
          FutureOr<SleepNight?>
        >
    with $FutureModifier<SleepNight?>, $FutureProvider<SleepNight?> {
  LastNightProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'lastNightProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$lastNightHash();

  @$internal
  @override
  $FutureProviderElement<SleepNight?> $createElement(
    $ProviderPointer pointer,
  ) => $FutureProviderElement(pointer);

  @override
  FutureOr<SleepNight?> create(Ref ref) {
    return lastNight(ref);
  }
}

String _$lastNightHash() => r'bcc5313511aeba594a8b885c3c1d1ec08e472fd6';

@ProviderFor(weightTrend)
final weightTrendProvider = WeightTrendProvider._();

final class WeightTrendProvider
    extends
        $FunctionalProvider<
          AsyncValue<List<double?>>,
          List<double?>,
          FutureOr<List<double?>>
        >
    with $FutureModifier<List<double?>>, $FutureProvider<List<double?>> {
  WeightTrendProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'weightTrendProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$weightTrendHash();

  @$internal
  @override
  $FutureProviderElement<List<double?>> $createElement(
    $ProviderPointer pointer,
  ) => $FutureProviderElement(pointer);

  @override
  FutureOr<List<double?>> create(Ref ref) {
    return weightTrend(ref);
  }
}

String _$weightTrendHash() => r'845fb3212d1d56b592bb743ffd8aad24fabfe484';

@ProviderFor(todayActivity)
final todayActivityProvider = TodayActivityProvider._();

final class TodayActivityProvider
    extends
        $FunctionalProvider<
          AsyncValue<({int? kcal, int? steps})?>,
          ({int? kcal, int? steps})?,
          FutureOr<({int? kcal, int? steps})?>
        >
    with
        $FutureModifier<({int? kcal, int? steps})?>,
        $FutureProvider<({int? kcal, int? steps})?> {
  TodayActivityProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'todayActivityProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$todayActivityHash();

  @$internal
  @override
  $FutureProviderElement<({int? kcal, int? steps})?> $createElement(
    $ProviderPointer pointer,
  ) => $FutureProviderElement(pointer);

  @override
  FutureOr<({int? kcal, int? steps})?> create(Ref ref) {
    return todayActivity(ref);
  }
}

String _$todayActivityHash() => r'fb808ea824fea13db6fe625eba8cb1eb6783cbd9';
