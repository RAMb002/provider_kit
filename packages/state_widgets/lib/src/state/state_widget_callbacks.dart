import 'package:flutter/widgets.dart';

/// Decides whether a listener is called for a state change.
///
/// Receives the [previous] and [current] state, and returns `true` to call
/// the listener.
typedef ListenWhen<T> = bool Function(T previous, T current);

/// Decides whether a builder rebuilds for a state change.
///
/// Receives the [previous] and [current] state, and returns `true` to
/// rebuild.
typedef BuildWhen<T> = bool Function(T previous, T current);

/// Reads state sources through `.watch` and returns the combined state of a
/// `.multi` widget.
///
/// Every source read through `.watch` is tracked, and the callback runs
/// again whenever one of them changes.
typedef MultiStateSource<T> = T Function();

/// Returns the part of [state] that a `.select` widget builds from or
/// listens to.
///
/// The widget reacts only when the returned value changes, so return a value
/// with value equality, such as a field or a record, rather than a new list.
typedef StateSelector<S, T> = T Function(S state);

/// Builds a widget from [state].
///
/// [child] is the widget's `child`, which isn't rebuilt when the state
/// changes.
typedef StateWidgetBuilder<T> = Widget Function(
  BuildContext context,
  T state,
  Widget? child,
);

/// Called with the new [state] when the state changes.
typedef StateWidgetListener<T> = void Function(BuildContext context, T state);
