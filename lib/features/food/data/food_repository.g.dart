// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'food_repository.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(photoPicker)
final photoPickerProvider = PhotoPickerProvider._();

final class PhotoPickerProvider
    extends $FunctionalProvider<PhotoPicker, PhotoPicker, PhotoPicker>
    with $Provider<PhotoPicker> {
  PhotoPickerProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'photoPickerProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$photoPickerHash();

  @$internal
  @override
  $ProviderElement<PhotoPicker> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  PhotoPicker create(Ref ref) {
    return photoPicker(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(PhotoPicker value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<PhotoPicker>(value),
    );
  }
}

String _$photoPickerHash() => r'2fffb4503a5205807fcf6a90ec3a81d7dda388c7';

@ProviderFor(foodRepository)
final foodRepositoryProvider = FoodRepositoryProvider._();

final class FoodRepositoryProvider
    extends $FunctionalProvider<FoodRepository, FoodRepository, FoodRepository>
    with $Provider<FoodRepository> {
  FoodRepositoryProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'foodRepositoryProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$foodRepositoryHash();

  @$internal
  @override
  $ProviderElement<FoodRepository> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  FoodRepository create(Ref ref) {
    return foodRepository(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(FoodRepository value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<FoodRepository>(value),
    );
  }
}

String _$foodRepositoryHash() => r'fc865b93c46209075d165793d644a76530de19a7';

@ProviderFor(todayMeals)
final todayMealsProvider = TodayMealsProvider._();

final class TodayMealsProvider
    extends
        $FunctionalProvider<
          AsyncValue<List<Meal>>,
          List<Meal>,
          FutureOr<List<Meal>>
        >
    with $FutureModifier<List<Meal>>, $FutureProvider<List<Meal>> {
  TodayMealsProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'todayMealsProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$todayMealsHash();

  @$internal
  @override
  $FutureProviderElement<List<Meal>> $createElement($ProviderPointer pointer) =>
      $FutureProviderElement(pointer);

  @override
  FutureOr<List<Meal>> create(Ref ref) {
    return todayMeals(ref);
  }
}

String _$todayMealsHash() => r'c27684d6a811822afd9f89c41f50b803800d39d7';

@ProviderFor(recentMeals)
final recentMealsProvider = RecentMealsProvider._();

final class RecentMealsProvider
    extends
        $FunctionalProvider<
          AsyncValue<List<Meal>>,
          List<Meal>,
          FutureOr<List<Meal>>
        >
    with $FutureModifier<List<Meal>>, $FutureProvider<List<Meal>> {
  RecentMealsProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'recentMealsProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$recentMealsHash();

  @$internal
  @override
  $FutureProviderElement<List<Meal>> $createElement($ProviderPointer pointer) =>
      $FutureProviderElement(pointer);

  @override
  FutureOr<List<Meal>> create(Ref ref) {
    return recentMeals(ref);
  }
}

String _$recentMealsHash() => r'98a6482716bc8d72e1dd7edbfbe8d74aa4c2a880';
