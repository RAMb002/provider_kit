import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
// The hidden integration of state_widgets, which isn't part of its public API.
// ignore: implementation_imports
import 'package:state_widgets/src/integration/look_up_source.dart';

/// Looks up provided Cubits and Blocs for the state widgets.
extension BlocSourceContext on BuildContext {
  /// Returns the nearest [B] provided above this context.
  ///
  /// The widget depends only on which object [B] is: it rebuilds when a
  /// provider replaces it with another object, never when its state changes.
  /// A state widget subscribes to the state itself:
  ///
  /// ```dart
  /// StateBuilder(
  ///   source: (context) => context.source<CounterCubit>(),
  ///   builder: (context, count, child) => Text('$count'),
  /// );
  /// ```
  ///
  /// The result doesn't have to be the source itself. It can hold one, such
  /// as a mutation: `context.source<AuthCubit>().signInMutation`.
  ///
  /// Use it while a widget builds, including in every callback a state widget
  /// runs: each `source` callback, the `source` callback of a `.combine`
  /// widget, and the `builder` of a `WatchBuilder`. In callbacks such as
  /// `onPressed`, use `context.read<B>()`.
  ///
  /// Throws a [ProviderNotFoundException] when no [B] is provided above this
  /// context.
  B source<B extends Object>() {
    return lookUpSource<B>(
      this,
      read: (context) => context.read<B>(),
      select: (context, selector) => context.select<B, bool>(selector),
    );
  }
}
