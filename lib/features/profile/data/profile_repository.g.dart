// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'profile_repository.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(profileRepository)
final profileRepositoryProvider = ProfileRepositoryProvider._();

final class ProfileRepositoryProvider
    extends
        $FunctionalProvider<
          ProfileRepository,
          ProfileRepository,
          ProfileRepository
        >
    with $Provider<ProfileRepository> {
  ProfileRepositoryProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'profileRepositoryProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$profileRepositoryHash();

  @$internal
  @override
  $ProviderElement<ProfileRepository> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  ProfileRepository create(Ref ref) {
    return profileRepository(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(ProfileRepository value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<ProfileRepository>(value),
    );
  }
}

String _$profileRepositoryHash() => r'4b04cfc997a616c42ca53641b46202ae1dedcbc5';

@ProviderFor(profile)
final profileProvider = ProfileProvider._();

final class ProfileProvider
    extends
        $FunctionalProvider<AsyncValue<Profile?>, Profile?, FutureOr<Profile?>>
    with $FutureModifier<Profile?>, $FutureProvider<Profile?> {
  ProfileProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'profileProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$profileHash();

  @$internal
  @override
  $FutureProviderElement<Profile?> $createElement($ProviderPointer pointer) =>
      $FutureProviderElement(pointer);

  @override
  FutureOr<Profile?> create(Ref ref) {
    return profile(ref);
  }
}

String _$profileHash() => r'2ba66ab3537162f37f6da872d758733838b0ce85';

@ProviderFor(latestWeight)
final latestWeightProvider = LatestWeightProvider._();

final class LatestWeightProvider
    extends $FunctionalProvider<AsyncValue<double?>, double?, FutureOr<double?>>
    with $FutureModifier<double?>, $FutureProvider<double?> {
  LatestWeightProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'latestWeightProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$latestWeightHash();

  @$internal
  @override
  $FutureProviderElement<double?> $createElement($ProviderPointer pointer) =>
      $FutureProviderElement(pointer);

  @override
  FutureOr<double?> create(Ref ref) {
    return latestWeight(ref);
  }
}

String _$latestWeightHash() => r'a0808a429eccb25364d07c48ed51d9c12656155a';

/// Derived on read, never stored (D-037).

@ProviderFor(targets)
final targetsProvider = TargetsProvider._();

/// Derived on read, never stored (D-037).

final class TargetsProvider
    extends $FunctionalProvider<Targets?, Targets?, Targets?>
    with $Provider<Targets?> {
  /// Derived on read, never stored (D-037).
  TargetsProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'targetsProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$targetsHash();

  @$internal
  @override
  $ProviderElement<Targets?> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  Targets? create(Ref ref) {
    return targets(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(Targets? value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<Targets?>(value),
    );
  }
}

String _$targetsHash() => r'a2bb04aa28c6ae640a5e61490d33a2978e30b339';

/// The avatar photo, downloaded once per `avatar_updated_at` (null = no photo, the initial shows).

@ProviderFor(avatarImage)
final avatarImageProvider = AvatarImageProvider._();

/// The avatar photo, downloaded once per `avatar_updated_at` (null = no photo, the initial shows).

final class AvatarImageProvider
    extends
        $FunctionalProvider<
          AsyncValue<Uint8List?>,
          Uint8List?,
          FutureOr<Uint8List?>
        >
    with $FutureModifier<Uint8List?>, $FutureProvider<Uint8List?> {
  /// The avatar photo, downloaded once per `avatar_updated_at` (null = no photo, the initial shows).
  AvatarImageProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'avatarImageProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$avatarImageHash();

  @$internal
  @override
  $FutureProviderElement<Uint8List?> $createElement($ProviderPointer pointer) =>
      $FutureProviderElement(pointer);

  @override
  FutureOr<Uint8List?> create(Ref ref) {
    return avatarImage(ref);
  }
}

String _$avatarImageHash() => r'b345a755dd30ba904a33d8f82af08e087abb6b1b';
