// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'widget_sync.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// Pushes today's numbers whenever the game state (which follows every log), meals or targets change.

@ProviderFor(widgetSync)
final widgetSyncProvider = WidgetSyncProvider._();

/// Pushes today's numbers whenever the game state (which follows every log), meals or targets change.

final class WidgetSyncProvider
    extends $FunctionalProvider<AsyncValue<void>, void, FutureOr<void>>
    with $FutureModifier<void>, $FutureProvider<void> {
  /// Pushes today's numbers whenever the game state (which follows every log), meals or targets change.
  WidgetSyncProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'widgetSyncProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$widgetSyncHash();

  @$internal
  @override
  $FutureProviderElement<void> $createElement($ProviderPointer pointer) =>
      $FutureProviderElement(pointer);

  @override
  FutureOr<void> create(Ref ref) {
    return widgetSync(ref);
  }
}

String _$widgetSyncHash() => r'a1e4ce2402e6f1dfa4bb39c38cd1ba33ff46d5f8';
