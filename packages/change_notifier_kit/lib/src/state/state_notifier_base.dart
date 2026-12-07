import 'package:change_notifier_kit/src/base/state_listenable.dart';
import 'package:change_notifier_kit/src/core/change_notifier_kit_core.dart';
import 'package:change_notifier_kit/src/observer/change.dart';
import 'package:flutter/foundation.dart';

abstract class StateNotifierBase<State> extends NotifierBase<State>
    implements StateListenable<State> {
  StateNotifierBase(this._state);

  /// The current state stored in this notifier.
  ///
  /// When the state is replaced with a value that is not equal to the current
  /// state, listeners are notified.
  @override
  State get state => _state;

  State _state;

  @protected
  set state(State newState) {
    assert(NotifierBase.debugAssertNotDisposed(this, 'set state ($State)'));

    // Runtime protection (important for async notifiers in release).
    if (!mounted) {
      return;
    }

    try {
      if (_state == newState) return;

      dispatchChange(Change<State>(currentState: _state, nextState: newState));

      if (!mounted) return;

      _state = newState;
      notifyListeners();
    } catch (error, stackTrace) {
      dispatchError(error, stackTrace);
      rethrow;
    }
  }

  @override
  String toString() => '${describeIdentity(this)}($state)';
}
