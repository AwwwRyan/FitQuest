// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'quest_repository.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(questRepository)
final questRepositoryProvider = QuestRepositoryProvider._();

final class QuestRepositoryProvider
    extends
        $FunctionalProvider<QuestRepository, QuestRepository, QuestRepository>
    with $Provider<QuestRepository> {
  QuestRepositoryProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'questRepositoryProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$questRepositoryHash();

  @$internal
  @override
  $ProviderElement<QuestRepository> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  QuestRepository create(Ref ref) {
    return questRepository(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(QuestRepository value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<QuestRepository>(value),
    );
  }
}

String _$questRepositoryHash() => r'708a58674e7959869db6efc8d272ea1bffbd6160';

@ProviderFor(gameMemo)
final gameMemoProvider = GameMemoProvider._();

final class GameMemoProvider
    extends $FunctionalProvider<GameMemo, GameMemo, GameMemo>
    with $Provider<GameMemo> {
  GameMemoProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'gameMemoProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$gameMemoHash();

  @$internal
  @override
  $ProviderElement<GameMemo> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  GameMemo create(Ref ref) {
    return gameMemo(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(GameMemo value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<GameMemo>(value),
    );
  }
}

String _$gameMemoHash() => r'6a4179c094ba22ad68d4b3f6f6a7ab632aacdcc2';

/// Streak, quests and badges for the signed-in user (ARCHITECTURE.md "Gamification").

@ProviderFor(gamification)
final gamificationProvider = GamificationProvider._();

/// Streak, quests and badges for the signed-in user (ARCHITECTURE.md "Gamification").

final class GamificationProvider
    extends
        $FunctionalProvider<
          AsyncValue<Gamification?>,
          Gamification?,
          FutureOr<Gamification?>
        >
    with $FutureModifier<Gamification?>, $FutureProvider<Gamification?> {
  /// Streak, quests and badges for the signed-in user (ARCHITECTURE.md "Gamification").
  GamificationProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'gamificationProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$gamificationHash();

  @$internal
  @override
  $FutureProviderElement<Gamification?> $createElement(
    $ProviderPointer pointer,
  ) => $FutureProviderElement(pointer);

  @override
  FutureOr<Gamification?> create(Ref ref) {
    return gamification(ref);
  }
}

String _$gamificationHash() => r'faac357d3f3920af44c668f292aad68ff6ac0ac2';
