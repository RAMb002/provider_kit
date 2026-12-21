import 'package:flutter/foundation.dart';
import 'package:state_core/state_core.dart';

/// A [StateObserver] that prints every event with [debugPrint].
///
/// ```dart
/// ChangeNotifierKit.configure(observer: DebugNotifierObserver());
/// ```
class DebugNotifierObserver extends StateObserver {
  /// Creates an observer that prints every event.
  const DebugNotifierObserver();

  @override
  void onCreate(StateSource<Object?> source) {
    super.onCreate(source);

    debugPrint('[ChangeNotifierKit] Created: ${source.runtimeType}');
  }

  @override
  void onChange(StateSource<Object?> source, StateChange<Object?> change) {
    super.onChange(source, change);

    debugPrint(
      '[ChangeNotifierKit] ${source.runtimeType}: '
      '${change.previous.runtimeType} → ${change.next.runtimeType}',
    );
    debugPrint('  Previous: ${change.previous}');
    debugPrint('  Current:  ${change.next}');
  }

  @override
  void onError(
    StateSource<Object?> source,
    Object error,
    StackTrace stackTrace,
  ) {
    super.onError(source, error, stackTrace);

    debugPrint('[ChangeNotifierKit] Error in ${source.runtimeType}: $error');
    debugPrint(stackTrace.toString());
  }

  @override
  void onDispose(StateSource<Object?> source) {
    super.onDispose(source);

    debugPrint('[ChangeNotifierKit] Disposed: ${source.runtimeType}');
  }
}
