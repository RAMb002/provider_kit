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

  @override
  Future<void> get whenOutdated {
    // A token captured after disposal is outdated from the start.
    if (_task._isDisposed) return Future<void>.value();

    return _task._tokenGuard.whenOutdated(_generation);
  }
}
