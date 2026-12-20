part of '../async_task.dart';

/// The [AsyncTaskToken] returned by [_AsyncTaskEngine.token].
final class _AsyncTaskToken implements AsyncTaskToken {
  _AsyncTaskToken(this._task, this._generation);

  final _AsyncTaskEngine<Object?> _task;

  /// The task's token generation when this token was captured.
  final int _generation;

  @override
  bool get isOutdated {
    return _task._isDisposed || !_task._tokenGuard.isCurrent(_generation);
  }
}
