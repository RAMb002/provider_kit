import 'package:flutter/foundation.dart';
import 'package:state_core/state_core.dart';
import 'package:state_widgets/src/state/state_widget_callbacks.dart';

/// A [StateSource] whose state is the part of [source]'s state that
/// [selector] returns.
///
/// The `.select` widgets create one on every build, so the engine always
/// selects with the latest [selector]. A new one makes the engine subscribe
/// again and take the selected value as its baseline, without calling the
/// listener.
@internal
final class SelectedStateSource<S, T> implements StateSource<T> {
  /// Selects part of [source]'s state with [selector].
  const SelectedStateSource(this.source, this.selector);

  /// The source whose state is selected from.
  final StateSource<S> source;

  /// Returns the selected part of a state of [source].
  final StateSelector<S, T> selector;

  @override
  T get state => selector(source.state);

  @override
  StateSubscription subscribe(StateSourceListener<T> listener) {
    return source.subscribe((state) => listener(selector(state)));
  }
}
