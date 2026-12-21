import 'package:flutter/foundation.dart';
import 'package:state_core/state_core.dart';

/// Keeps one subscription to each source of a set that changes over time.
///
/// [sync] subscribes only to the sources that are new, and cancels only the
/// subscriptions of the sources that are gone.
@internal
final class DependencySubscription {
  /// Creates subscriptions that call [onChange] when any source changes.
  DependencySubscription({required this.onChange});

  /// Called when any subscribed source changes.
  final VoidCallback onChange;

  Map<StateSource<Object?>, StateSubscription> _subscriptions = Map.identity();

  /// Subscribes to the new sources in [sources], and cancels the
  /// subscriptions of the sources that are no longer in it.
  ///
  /// Returns whether the set of sources changed.
  bool sync(Set<StateSource<Object?>> sources) {
    final Map<StateSource<Object?>, StateSubscription> remaining =
        _subscriptions;
    final Map<StateSource<Object?>, StateSubscription> next = Map.identity();

    bool changed = false;

    for (final StateSource<Object?> source in sources) {
      final StateSubscription? subscription = remaining.remove(source);

      if (subscription != null) {
        next[source] = subscription;
        continue;
      }

      changed = true;
      next[source] = source.subscribe(_handleChange);
    }

    for (final StateSubscription subscription in remaining.values) {
      changed = true;
      subscription.cancel();
    }

    _subscriptions = next;

    return changed;
  }

  /// Cancels every subscription.
  void dispose() {
    for (final StateSubscription subscription in _subscriptions.values) {
      subscription.cancel();
    }

    _subscriptions.clear();
  }

  void _handleChange(Object? _) => onChange();
}
