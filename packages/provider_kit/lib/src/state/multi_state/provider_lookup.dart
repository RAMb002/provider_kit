// ignore: implementation_imports
import 'package:change_notifier_kit/src/state/multi_state/multi_state.dart'
    show resolveMultiStateDependency;
import 'package:flutter/foundation.dart' show ChangeNotifier;
import 'package:provider/provider.dart';

/// Resolves a Provider-managed [ChangeNotifier] inside a supported
/// dependency-collecting callback.
///
/// The resolved instance is tracked by identity so the owning widget can
/// detect when Provider supplies a replacement.
///
/// This does not automatically subscribe to state changes on the resolved
/// object. Use `.watch` on a [StateListenable] exposed by that object
/// to observe its state.
///
/// Supported inside callbacks such as:
///
/// - `WatchBuilder.builder`
/// - `StateBuilder.multi`
/// - `StateListener.multi`
/// - `StateConsumer.multi`
///
/// ```dart
/// WatchBuilder(
///   builder: (context, child) {
///     final counter = of<CounterNotifier>().watch;
///     return Text('$counter');
///   },
/// )
/// ```
P of<P extends ChangeNotifier>() {
  return resolveMultiStateDependency<P>(
    key: P,
    resolve: (context) => context.read<P>(),
    registerDependency: (context, resolved) {
      context.select<P, bool>((provided) => identical(provided, resolved));
    },
  );
}
