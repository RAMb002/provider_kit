import 'package:state_widgets/state_widgets.dart';

/// A minimal [StateSource]: it holds a state, and reports each change to its
/// subscribers.
///
/// Every state widget works with any class that implements [StateSource].
class Notifier<T> implements StateSource<T> {
  Notifier(this._state);

  T _state;
  final List<StateSourceListener<T>> _listeners = [];

  @override
  T get state => _state;

  set state(T value) {
    if (value == _state) return;
    _state = value;
    for (final StateSourceListener<T> listener in List.of(_listeners)) {
      listener(value);
    }
  }

  @override
  StateSubscription subscribe(StateSourceListener<T> listener) {
    _listeners.add(listener);
    return StateSubscription(() => _listeners.remove(listener));
  }
}
