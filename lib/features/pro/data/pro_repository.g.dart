// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'pro_repository.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(proStatus)
final proStatusProvider = ProStatusProvider._();

final class ProStatusProvider
    extends
        $FunctionalProvider<
          AsyncValue<ProStatus>,
          ProStatus,
          FutureOr<ProStatus>
        >
    with $FutureModifier<ProStatus>, $FutureProvider<ProStatus> {
  ProStatusProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'proStatusProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$proStatusHash();

  @$internal
  @override
  $FutureProviderElement<ProStatus> $createElement($ProviderPointer pointer) =>
      $FutureProviderElement(pointer);

  @override
  FutureOr<ProStatus> create(Ref ref) {
    return proStatus(ref);
  }
}

String _$proStatusHash() => r'210f53a617487bbc6d78783fc0e2df91804ca05a';

/// Plans with Play's own localized prices, in [proPlans] order. Empty when Play has none (not on a
/// testing track yet, no Play Store, offline).

@ProviderFor(proProducts)
final proProductsProvider = ProProductsProvider._();

/// Plans with Play's own localized prices, in [proPlans] order. Empty when Play has none (not on a
/// testing track yet, no Play Store, offline).

final class ProProductsProvider
    extends
        $FunctionalProvider<
          AsyncValue<List<GooglePlayProductDetails>>,
          List<GooglePlayProductDetails>,
          FutureOr<List<GooglePlayProductDetails>>
        >
    with
        $FutureModifier<List<GooglePlayProductDetails>>,
        $FutureProvider<List<GooglePlayProductDetails>> {
  /// Plans with Play's own localized prices, in [proPlans] order. Empty when Play has none (not on a
  /// testing track yet, no Play Store, offline).
  ProProductsProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'proProductsProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$proProductsHash();

  @$internal
  @override
  $FutureProviderElement<List<GooglePlayProductDetails>> $createElement(
    $ProviderPointer pointer,
  ) => $FutureProviderElement(pointer);

  @override
  FutureOr<List<GooglePlayProductDetails>> create(Ref ref) {
    return proProducts(ref);
  }
}

String _$proProductsHash() => r'c8be383dd85a8e6fcbd3bac18a79a700df9699b7';

/// Listens to Play purchases for the whole session (started by the app shell), verifies each with
/// the server before completing it (D-117), and exposes what the paywall should show.

@ProviderFor(ProPurchase)
final proPurchaseProvider = ProPurchaseProvider._();

/// Listens to Play purchases for the whole session (started by the app shell), verifies each with
/// the server before completing it (D-117), and exposes what the paywall should show.
final class ProPurchaseProvider
    extends $NotifierProvider<ProPurchase, PurchaseUi> {
  /// Listens to Play purchases for the whole session (started by the app shell), verifies each with
  /// the server before completing it (D-117), and exposes what the paywall should show.
  ProPurchaseProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'proPurchaseProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$proPurchaseHash();

  @$internal
  @override
  ProPurchase create() => ProPurchase();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(PurchaseUi value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<PurchaseUi>(value),
    );
  }
}

String _$proPurchaseHash() => r'74b010219ad8a3f514bd24cdc058eb24ff662ab1';

/// Listens to Play purchases for the whole session (started by the app shell), verifies each with
/// the server before completing it (D-117), and exposes what the paywall should show.

abstract class _$ProPurchase extends $Notifier<PurchaseUi> {
  PurchaseUi build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<PurchaseUi, PurchaseUi>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<PurchaseUi, PurchaseUi>,
              PurchaseUi,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}
