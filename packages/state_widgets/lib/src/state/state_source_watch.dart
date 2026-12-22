import 'package:state_core/state_core.dart';
import 'package:state_widgets/src/engine/dependency_tracker.dart';

/// Reads a [StateSource] so that the widget running the callback tracks it.
extension StateSourceWatch<T> on StateSource<T> {
  /// The current state of this source, read so that it's tracked.
  ///
  /// Use it inside the `source` callback of a `.combine` widget, or inside the
  /// `builder` of a `WatchBuilder`. The widget subscribes to every source
  /// read this way, and runs the callback again when one of them changes.
  ///
  /// ```dart
  /// StateBuilder.combine(
  ///   source: (context) => (user: session.watch, cart: cart.watch),
  ///   builder: (context, state, child) =>
  ///       Text('${state.user.name}: ${state.cart.length} items'),
  /// );
  /// ```
  ///
  /// Reading `.watch` anywhere else is a mistake, caught by an assertion.
  T get watch {
    assert(
      DependencyTracker.isCollecting,
      '$runtimeType.watch can only be used inside the `source` callback of '
      'a `.combine` widget, or inside the `builder` of a WatchBuilder.',
    );

    DependencyTracker.record(this);

    return state;
  }
}
