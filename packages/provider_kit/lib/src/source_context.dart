import 'package:flutter/widgets.dart';
import 'package:provider/provider.dart';
// The hidden integration of state_widgets, which isn't part of its public API.
// ignore: implementation_imports
import 'package:state_widgets/src/integration/look_up_source.dart';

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
    return lookUpSource<P>(
      this,
      read: (context) => Provider.of<P>(context, listen: false),
      select: (context, selector) => context.select<P, bool>(selector),
    );
  }
}
