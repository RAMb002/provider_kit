import 'package:change_notifier_kit/src/base/notifier_base.dart';
import 'package:change_notifier_kit/src/resources/notifier_resources_mixin.dart';
import 'package:flutter/foundation.dart';
import 'package:state_core/state_core.dart';

/// A notifier that holds one state value and notifies its listeners when it
/// changes.
///
/// Extend it and update the state through the protected [state] setter:
///
/// ```dart
/// class CounterNotifier extends StateNotifier<int> {
///   CounterNotifier() : super(0);
///
///   void increment() => state++;
/// }
/// ```
///
/// Show it with the state widgets:
///
/// ```dart
/// StateBuilder(
///   source: (context) => counter,
///   builder: (context, count, child) => Text('$count'),
/// );
/// ```
///
/// It includes [NotifierResourcesMixin], so [mutation], [debounce], and the
/// other methods create resources that are disposed with the notifier.
abstract class StateNotifier<State> extends NotifierBase<State>
    with NotifierResourcesMixin {
  /// Creates a notifier that starts with [state].
  StateNotifier(this._state);

  State _state;

  /// The current state.
  @override
  State get state => _state;

  /// Replaces the state and notifies the listeners.
  ///
  /// Does nothing when [newState] equals the current state, or after
  /// disposal. Setting the state of a disposed notifier throws in debug mode.
  @protected
  set state(State newState) {
    assert(NotifierBase.debugAssertNotDisposed(this, 'set state ($State)'));

    if (!mounted) return;

    try {
      if (_state == newState) return;

      dispatchChange(StateChange<State>(previous: _state, next: newState));

      // The onChange hook or the observer may have disposed this notifier.
      if (!mounted) return;

      _state = newState;
      notifyListeners();
    } catch (error, stackTrace) {
      // A listener may have disposed this notifier, which causes the error.
      if (mounted) dispatchError(error, stackTrace);
      rethrow;
    }
  }

  @override
  String toString() => '${describeIdentity(this)}($state)';
}
