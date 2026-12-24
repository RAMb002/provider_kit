import 'package:async_state/async_state.dart';
import 'package:meta/meta.dart';

/// The part of the state of a Bloc that a task loads.
@internal
final class StatePart<State, T> {
  /// Creates the part that `select` reads and `update` replaces, or the whole
  /// state when both are `null`.
  ///
  /// Throws an [ArgumentError] when only one of them is passed, and when the
  /// whole state can't be an [AsyncState] of [T].
  StatePart({required this._select, required this._update}) {
    if ((_select == null) != (_update == null)) {
      throw ArgumentError('Pass both select and update, or neither of them.');
    }
    if (_select == null && <AsyncState<T>>[] is! List<State>) {
      throw ArgumentError(
        'The state is a $State, not an AsyncState<$T>. Pass select and '
        'update for the part of it that the task loads.',
      );
    }
  }

  final AsyncState<T> Function(State state)? _select;
  final State Function(State state, AsyncState<T> next)? _update;

  /// Returns this part of [state].
  AsyncState<T> read(State state) {
    final AsyncState<T> Function(State state)? select = _select;
    return select == null ? state as AsyncState<T> : select(state);
  }

  /// Returns [state] with [next] as this part.
  State write(State state, AsyncState<T> next) {
    final State Function(State state, AsyncState<T> next)? update = _update;
    return update == null ? next as State : update(state, next);
  }
}
