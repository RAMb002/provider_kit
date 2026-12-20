import 'package:state_core/src/source/state_source.dart';

/// A change of a [StateSource] from [previous] to [next].
final class StateChange<T> {
  /// Creates a change from [previous] to [next].
  const StateChange({required this.previous, required this.next});

  /// The state before the change.
  final T previous;

  /// The state after the change.
  final T next;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is StateChange<Object?> &&
            other.previous == previous &&
            other.next == next;
  }

  @override
  int get hashCode => Object.hash(previous, next);

  @override
  String toString() => 'StateChange($previous -> $next)';
}
