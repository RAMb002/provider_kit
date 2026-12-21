import 'package:flutter/foundation.dart';

/// Whether a change from [previous] to [current] passes [when].
///
/// Without [when], the change passes when the states aren't equal.
@internal
bool shouldNotify<T>(
  T previous,
  T current,
  bool Function(T previous, T current)? when,
) {
  return when?.call(previous, current) ?? previous != current;
}
