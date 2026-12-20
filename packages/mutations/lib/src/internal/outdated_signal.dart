import 'dart:async';

import 'package:meta/meta.dart';

/// Signals that an execution became outdated, for `Mutation.whenOutdated`.
///
/// Kept apart from the execution, so that whatever holds the signal, such as
/// the zone of a timer that an action started, doesn't also hold the
/// execution, its callbacks, and its result. Once [release]d, it doesn't hold
/// what was attached to its [future] either.
@internal
final class OutdatedSignal {
  /// Completes [future]. Created on first use, so signals that nothing
  /// listens to don't allocate it, and dropped by [release].
  Completer<void>? _completer;

  bool _isOutdated = false;
  bool _isReleased = false;

  /// Whether [complete] has been called before [release].
  bool get isOutdated => _isOutdated;

  /// Completes when [complete] is called, or at once if it already was.
  ///
  /// Once [release]d, a signal that isn't outdated returns a new future that
  /// never completes, and doesn't keep it.
  Future<void> get future {
    final Completer<void>? completer = _completer;

    if (completer != null) return completer.future;
    if (_isOutdated) return Future<void>.value();
    if (_isReleased) return Completer<void>().future;

    return (_completer = Completer<void>()).future;
  }

  /// Marks the execution as outdated, and completes [future].
  ///
  /// Has no effect once [release]d, or when called more than once.
  void complete() {
    if (_isOutdated || _isReleased) return;

    _isOutdated = true;
    _completer?.complete();
  }

  /// Drops [future] and everything attached to it, without completing it.
  ///
  /// Called when the execution ends: from then on, the execution can no
  /// longer become outdated.
  void release() {
    _isReleased = true;
    _completer = null;
  }
}
