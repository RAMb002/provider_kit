import 'package:nested/nested.dart';

/// {@template state_widgets.nested_state_listener}
/// Nests several listeners around one [child], without the indentation of
/// wrapping each one in the next.
///
/// It accepts any listener of this package: `StateListener`,
/// `AsyncStateListener`, and their `.combine` versions.
///
/// ```dart
/// NestedStateListener(
///   listeners: [
///     StateListener(
///       source: (context) => session,
///       listener: (context, user) => showWelcome(context, user),
///     ),
///     AsyncStateListener(
///       source: (context) => orders,
///       onError: (context, details) => showErrorMessage(context, details),
///     ),
///     StateListener.combine(
///       source: (context) => (cart: cart.watch, checkout: checkout.watch),
///       listener: (context, state) => updateBadge(context, state),
///     ),
///   ],
///   child: const HomePage(),
/// );
/// ```
///
/// The first listener in [listeners] is the outermost.
/// {@endtemplate}
class NestedStateListener extends Nested {
  /// {@macro state_widgets.nested_state_listener}
  NestedStateListener({
    super.key,
    required List<SingleChildWidget> listeners,
    required super.child,
  }) : super(children: listeners);
}
