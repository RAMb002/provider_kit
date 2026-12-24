import 'package:flutter/widgets.dart';
import 'package:state_core/state_core.dart';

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

/// Returns the [StateSource] a widget observes.
///
/// It runs each time the widget builds, with the widget's own [context], so
/// it can look the source up from the widget tree. When it returns a
/// different source, the widget moves to it.
///
/// Return an existing source: one created inside the callback would be a
/// new one on every build.
typedef StateSourceResolver<T> = StateSource<T> Function(BuildContext context);

/// Reads state sources through `.watch` and returns the combined state of a
/// `.combine` widget.
///
/// Every source read through `.watch` is tracked, and the callback runs
/// again whenever one of them changes.
///
/// [context] is the widget's own context. The callback also runs when a
/// watched source changes, outside the widget's build, so it can't use
/// lookups that only work during a build.
typedef CombinedStateSource<T> = T Function(BuildContext context);

/// Returns the part of [state] that a `.select` widget builds from or
/// listens to.
///
/// The widget reacts only when the returned value changes, so return a value
/// with value equality, such as a single value or a record, rather than a new
/// list.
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
