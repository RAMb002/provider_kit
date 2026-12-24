part of 'async_build_manager.dart';

/// What the callers that wait for an [_AsyncBuildOperation] can expect.
enum _AsyncBuildStatus {
  /// The operation is scheduled or running.
  active,

  /// The work has ended, with or without an error.
  finished,

  /// A newer operation took over, so waiting callers follow that one.
  replaced,

  /// The operation was stopped, so waiting callers are released.
  stopped,
}

/// One build operation, from its request to its end.
final class _AsyncBuildOperation {
  _AsyncBuildOperation({required this.token, required this.reason});

  /// The generation of this operation.
  ///
  /// Like [reason], a newer request can change it until the work starts.
  int token;

  AsyncBuildReason reason;

  _AsyncBuildStatus _status = _AsyncBuildStatus.active;

  ({Object error, StackTrace stackTrace})? _failure;

  final Completer<void> _ended = Completer<void>();

  /// Completes, never with an error, when the operation is no longer active.
  Future<void> get ended => _ended.future;

  bool get isReplaced => _status == _AsyncBuildStatus.replaced;

  /// Marks the work as completed.
  void finish() => _end(_AsyncBuildStatus.finished);

  /// Marks the work as failed, for [throwIfFailed].
  void fail(Object error, StackTrace stackTrace) {
    if (_status != _AsyncBuildStatus.active) return;

    _failure = (error: error, stackTrace: stackTrace);
    _end(_AsyncBuildStatus.finished);
  }

  /// Lets waiting callers follow the operation that replaces this one.
  void replace() => _end(_AsyncBuildStatus.replaced);

  /// Releases waiting callers, also those about to follow a replacement.
  void stop() {
    _end(_AsyncBuildStatus.stopped);
    _status = _AsyncBuildStatus.stopped;
  }

  /// Throws the error that the work failed with, if any.
  void throwIfFailed() {
    if (_failure case (:final Object error, :final StackTrace stackTrace)) {
      Error.throwWithStackTrace(error, stackTrace);
    }
  }

  void _end(_AsyncBuildStatus status) {
    if (_status != _AsyncBuildStatus.active) return;

    _status = status;
    _ended.complete();
  }
}
