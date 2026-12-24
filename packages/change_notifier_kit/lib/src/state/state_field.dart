import 'package:flutter/foundation.dart';
import 'package:state_core/state_core.dart';

/// {@template change_notifier_kit.state_field}
/// A lightweight observable value.
///
/// A [StateField] stores one value and notifies its listeners when it
/// changes. It is a [StateSource], so it works with the state widgets:
///
/// ```dart
/// final StateField<String> name = StateField<String>('');
///
/// StateBuilder(
///   source: (context) => name,
///   builder: (context, value, child) => Text(value),
/// );
/// ```
///
/// Dispose a [StateField] that you create yourself. One created with
/// `stateField`, from `NotifierResourcesMixin` or `StateResourcesMixin`, is
/// disposed automatically:
///
/// ```dart
/// class LoginNotifier extends ChangeNotifier with NotifierResourcesMixin {
///   late final StateField<String> name = stateField('');
/// }
/// ```
/// {@endtemplate}
class StateField<T> extends ChangeNotifier implements StateSource<T> {
  /// {@macro change_notifier_kit.state_field}
  StateField(this._state);

  T _state;
  bool _disposed = false;

  /// Whether this [StateField] is still active and can be updated.
  ///
  /// Returns `false` after [dispose] has been called.
  bool get mounted => !_disposed;

  /// The current state value.
  @override
  T get state => _state;

  /// Calls [listener] with the new value after every change.
  @override
  StateSubscription subscribe(StateSourceListener<T> listener) {
    void notify() => listener(_state);

    addListener(notify);
    return StateSubscription(() => removeListener(notify));
  }

  /// Updates the state and notifies listeners when the value changes.
  ///
  /// Updating a disposed [StateField] is considered a programming error in
  /// debug builds and is safely ignored in release builds.
  set state(T value) {
    assert(!_disposed, 'StateField<$T> was used after being disposed.');

    if (_disposed || _state == value) return;

    _state = value;
    notifyListeners();
  }

  /// Disposes this [StateField] and releases its listeners.
  ///
  /// A disposed [StateField] must not be used again.
  @override
  void dispose() {
    if (_disposed) return;

    _disposed = true;
    super.dispose();
  }
}
