import 'package:flutter/widgets.dart';
import 'package:provider/provider.dart';
// The hidden integration of state_widgets, which isn't part of its public API.
// ignore: implementation_imports
import 'package:state_widgets/src/integration/resolve_tracked_dependency.dart';

/// Looks up provided notifiers for the state widgets.
extension ProviderSourceContext on BuildContext {
  /// Returns the nearest [P] provided above this context.
  ///
  /// The widget depends only on which object [P] is: it rebuilds when a
  /// provider replaces it with another object, never when its state changes.
  /// A state widget subscribes to the state itself:
  ///
  /// ```dart
  /// StateBuilder(
  ///   source: (context) => context.source<CounterNotifier>(),
  ///   builder: (context, count, child) => Text('$count'),
  /// );
  /// ```
  ///
  /// [P] doesn't have to be a source. It can hold one, such as a mutation:
  /// `context.source<AuthNotifier>().signIn`.
  ///
  /// Use it while a widget builds, including in every callback a state widget
  /// runs: each `source` callback, the `source` callback of a `.combine`
  /// widget, and the `builder` of a `WatchBuilder`. In callbacks such as
  /// `onPressed`, use `context.read<P>()`.
  ///
  /// Throws a [ProviderNotFoundException] when no [P] is provided above this
  /// context.
  P source<P extends Object>() {
    // A `.combine` source callback also runs when a watched source changes,
    // outside a build, so the widget running it registers the dependency
    // while it builds.
    if (isTrackingDependencies) {
      return resolveTrackedDependency<P>(
        key: P,
        resolve: (context) => Provider.of<P>(context, listen: false),
        registerDependency: (context, value, isTracked) {
          // Provider keeps a selector until the widget selects again, so a
          // selector for an object the widget no longer reads must ignore
          // changes.
          context.select<P, bool>(
            (provided) => !isTracked() || identical(provided, value),
          );
        },
      );
    }

    assert(
      widget is LayoutBuilder || debugDoingBuild,
      'context.source<$P>() was called outside of a build.\n\n'
      'Use it while a widget builds, such as in the source callback of a '
      'state widget. In callbacks such as onPressed, use '
      'context.read<$P>() instead.',
    );

    final P value = Provider.of<P>(this, listen: false);
    _dependOnIdentity<P>(this, value);

    return value;
  }
}

/// Makes [context] rebuild when the provider of [P] replaces [value] with
/// another object, and not when [value] notifies its listeners.
void _dependOnIdentity<P extends Object>(BuildContext context, P value) {
  context.select<P, bool>((provided) => identical(provided, value));
}
