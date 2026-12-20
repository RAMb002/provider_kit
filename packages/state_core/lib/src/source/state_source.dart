import 'package:state_core/src/source/state_subscription.dart';

/// Receives the new state from a [StateSource].
typedef StateSourceListener<T> = void Function(T state);

/// An object that holds a state and notifies subscribers when it changes.
///
/// ```dart
/// final StateSubscription subscription = source.subscribe((int state) {
///   print('New state: $state');
/// });
///
/// // Later, when the updates are no longer needed:
/// subscription.cancel();
/// ```
///
/// ### Rules for implementations
///
/// - [subscribe] doesn't deliver the current state; read [state] for it.
/// - Each call to [subscribe] creates an independent subscription, even for
///   the same listener.
/// - After [StateSubscription.cancel] returns, the listener is never called
///   again, even when it is cancelled during a notification.
/// - A listener subscribed during a notification is called from the next
///   change on.
/// - A source may notify with a state equal to the previous one. Consumers
///   that care compare the states themselves.
/// - A listener that throws doesn't stop the other listeners from being
///   notified.
/// - Listeners may be called synchronously or later. Use the state passed
///   to the listener rather than reading [state] inside it.
abstract interface class StateSource<T> {
  /// The current state.
  T get state;

  /// Calls [listener] with the new state after each change.
  ///
  /// Returns a [StateSubscription]; call [StateSubscription.cancel] to stop.
  StateSubscription subscribe(StateSourceListener<T> listener);
}
