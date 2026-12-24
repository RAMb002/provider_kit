import 'dart:async';

import 'package:meta/meta.dart';
import 'package:state_core/state_core.dart' show GenerationGuard;

/// Why a build operation was started.
@internal
enum AsyncBuildReason { initial, refresh, rebuild }

/// Coordinates asynchronous build operations and generation tracking.
///
/// State transitions and error handling remain the task's responsibility.
@internal
final class AsyncBuildManager {
  final GenerationGuard _generationGuard = GenerationGuard();

  /// Operations whose asynchronous execution has not finished.
  final Set<_AsyncBuildOperation> _runningOperations = {};

  /// The operation currently considered active.
  _AsyncBuildOperation? _activeOperation;

  /// An operation scheduled but not yet started.
  _AsyncBuildOperation? _pendingOperation;

  /// The latest requested operation, retained after completion so waiting
  /// rebuilds and refreshes can follow its replacement when necessary.
  _AsyncBuildOperation? _latestOperation;

  bool _hasStarted = false;

  /// Whether [invalidate] was called and no operation has started since.
  bool _isOutOfDate = false;

  bool _disposed = false;

  void Function()? _onInvalidateOperations;

  /// Registers the callback used to invalidate independent async operations.
  void bindOperationInvalidator(void Function() callback) {
    _onInvalidateOperations = callback;
  }

  void _invalidateOperations() {
    _onInvalidateOperations?.call();
  }

  /// Whether [token] belongs to the current generation.
  bool isCurrent(int token) {
    return !_disposed && _generationGuard.isCurrent(token);
  }

  /// Completes when the generation of [token] becomes outdated.
  Future<void> whenOutdated(int token) => _generationGuard.whenOutdated(token);

  /// Whether any operation has started since the last [stop], even if it has
  /// finished since.
  bool get hasStarted => _hasStarted;

  /// Whether a scheduled operation hasn't started yet.
  bool get hasPendingOperation => _pendingOperation != null;

  /// Whether that operation is a rebuild.
  bool get hasPendingRebuild =>
      _pendingOperation?.reason == AsyncBuildReason.rebuild;

  /// Waits for the pending or running operation like [refresh], but never
  /// starts one and leaves captured tokens valid.
  ///
  /// Returns `null` when there is no such operation.
  Future<void>? waitForCurrent() {
    final _AsyncBuildOperation? operation =
        _pendingOperation ?? _activeOperation;

    if (operation == null || !_isCurrentOperation(operation)) return null;

    return _waitForLatestOperation(operation);
  }

  /// Starts the initial operation unless current work already represents it.
  Future<void> startInitial(AsyncBuildExecutor execute) {
    if (_disposed) return Future<void>.value();

    final _AsyncBuildOperation? pending = _pendingOperation;
    if (pending != null) {
      return _waitForLatestOperation(pending);
    }

    final _AsyncBuildOperation? active = _activeOperation;
    if (active != null && _isCurrentOperation(active)) {
      return _waitForLatestOperation(active);
    }

    _invalidateOperations();

    final _AsyncBuildOperation operation = _startNewOperation(
      AsyncBuildReason.initial,
      execute,
    );

    return _waitForLatestOperation(operation);
  }

  /// Invalidates current work and schedules or joins a rebuild.
  ///
  /// Multiple requests made before execution starts share one pending
  /// operation using the newest generation.
  ///
  /// If an operation becomes outdated while this future is waiting, the
  /// future follows its replacement until the latest relevant operation
  /// completes.
  ///
  /// Errors from outdated operations are ignored. Errors from the current
  /// operation are propagated with their original stack traces.
  Future<void> rebuild(AsyncBuildExecutor execute) {
    if (_disposed) return Future<void>.value();

    _invalidateOperations();

    return _schedule(AsyncBuildReason.rebuild, execute);
  }

  /// Marks the data and the running operation as out of date.
  ///
  /// The next [refresh] replaces the running operation instead of joining it.
  void invalidate() {
    if (_disposed) return;

    _invalidateOperations();
    _isOutOfDate = true;
  }

  /// Makes current work outdated, and starts an operation in a microtask.
  Future<void> _schedule(AsyncBuildReason reason, AsyncBuildExecutor execute) {
    final int token = _generationGuard.next();
    final _AsyncBuildOperation? pending = _pendingOperation;

    if (pending != null) {
      // Reuse the pending operation, but make it represent the latest request.
      pending
        ..token = token
        ..reason = reason;
      _latestOperation = pending;

      _supersedeOutdatedRunningOperations();

      return _waitForLatestOperation(pending);
    }

    final _AsyncBuildOperation operation = _AsyncBuildOperation(
      token: token,
      reason: reason,
    );

    _pendingOperation = operation;
    _latestOperation = operation;

    // Wake callers waiting on previously running operations.
    _supersedeOutdatedRunningOperations();

    scheduleMicrotask(() {
      if (!identical(_pendingOperation, operation)) return;

      // The token is fixed once execution starts.
      _pendingOperation = null;

      if (!_isCurrentOperation(operation)) {
        operation.complete();
        return;
      }

      _startOperation(operation, execute);
    });

    return _waitForLatestOperation(operation);
  }

  /// Stops pending and running operations without starting replacements, so
  /// that [startInitial] can start again.
  ///
  /// Waiting callers are released, and future state updates from stopped
  /// operations are rejected.
  void stop() {
    abandon();
    _hasStarted = false;
  }

  /// Stops pending and running operations like [stop], but [hasStarted] stays
  /// as it is.
  void abandon() {
    if (_disposed) return;

    _isOutOfDate = false;

    // Invalidate independent operations, such as captured staleness checks.
    _invalidateOperations();

    // Invalidate managed build generations.
    _generationGuard.next();

    // Cancel any operation that has not started yet.
    final _AsyncBuildOperation? pending = _pendingOperation;
    _pendingOperation = null;
    pending?.stop();

    // Stop running operations and release their waiting callers.
    for (final _AsyncBuildOperation operation in _runningOperations.toList()) {
      operation.stop();
    }

    _activeOperation = null;
    _latestOperation = null;
  }

  /// Waits for an operation, following its replacement if superseded.
  ///
  /// Waiting resumes when the operation completes or becomes outdated.
  /// Consequently, callers can follow a replacement without waiting for
  /// the outdated operation's underlying asynchronous work to finish.
  ///
  /// Errors from operations replaced while still running are ignored.
  /// Errors from operations that finish before being replaced are propagated
  /// to their waiting callers, even if the manager is stopped afterward.
  Future<void> _waitForLatestOperation(
    _AsyncBuildOperation initialOperation,
  ) async {
    _AsyncBuildOperation operation = initialOperation;

    while (!_disposed) {
      await operation.changed;

      if (_disposed || operation.isStopped) return;

      final bool wasReplaced = operation.isSuperseded;
      final bool hasFinished = operation.hasExecutionCompleted;

      // Follow the newer build when this one was replaced.
      // Also follow it when this operation is outdated but hasn't finished.
      if (wasReplaced ||
          // coverage:ignore-start
          (!hasFinished && !_isCurrentOperation(operation))
      // coverage:ignore-end
      ) {
        final _AsyncBuildOperation? replacement = _getLatestReplacement(
          operation,
        );

        if (replacement == null) return;

        operation = replacement;
        continue;
      }

      // Deliver the result of a genuinely completed build.
      if (hasFinished) {
        if (operation.hasError) {
          Error.throwWithStackTrace(operation.error!, operation.stackTrace!);
        }

        return;
      }

      // An operation should not signal a change without reaching
      // a completed, stopped, or replaced state.
      // coverage:ignore-start
      assert(
        operation.isCompleted,
        'A current build was signalled without completing.',
      );
      // coverage:ignore-end

      return;
    }
  }

  _AsyncBuildOperation? _getLatestReplacement(_AsyncBuildOperation operation) {
    final _AsyncBuildOperation? latest = _latestOperation;

    if (latest == null) return null;
    // coverage:ignore-start
    assert(
      !identical(latest, operation) && _isCurrentOperation(latest),
      'A replaced build must have a current replacement operation.',
    );

    if (identical(latest, operation) || !_isCurrentOperation(latest)) {
      return null;
    }
    // coverage:ignore-end

    return latest;
  }

  /// Joins valid work or starts a fresh refresh.
  ///
  /// Work that [invalidate] marked as out of date is replaced. Requests made
  /// before the replacement starts share it.
  ///
  /// When the awaited operation becomes outdated, follows its replacement.
  /// Disposal releases the waiting caller without waiting for underlying
  /// asynchronous work to finish.
  Future<void> refresh(AsyncBuildExecutor execute) async {
    if (_disposed) return;

    _invalidateOperations();

    final _AsyncBuildOperation? pending = _pendingOperation;

    if (pending != null) {
      await _waitForLatestOperation(pending);
      return;
    }

    if (_isOutOfDate) {
      await _schedule(AsyncBuildReason.refresh, execute);
      return;
    }

    final _AsyncBuildOperation? active = _activeOperation;

    if (active != null && _isCurrentOperation(active)) {
      await _waitForLatestOperation(active);
      return;
    }

    // No valid operation is running or pending: refresh starts fresh work.
    final _AsyncBuildOperation operation = _startNewOperation(
      AsyncBuildReason.refresh,
      execute,
    );

    await _waitForLatestOperation(operation);
  }

  _AsyncBuildOperation _startNewOperation(
    AsyncBuildReason reason,
    AsyncBuildExecutor execute,
  ) {
    final _AsyncBuildOperation operation = _AsyncBuildOperation(
      token: _generationGuard.next(),
      reason: reason,
    );

    _latestOperation = operation;

    // A new generation may have made existing operations obsolete.
    _supersedeOutdatedRunningOperations();

    _startOperation(operation, execute);

    return operation;
  }

  /// Signals running operations that no longer belong to the current
  /// generation so their waiting callers can follow the replacement.
  void _supersedeOutdatedRunningOperations() {
    for (final _AsyncBuildOperation operation in _runningOperations.toList()) {
      if (!_isCurrentOperation(operation)) {
        operation.markSuperseded();
      }
    }
  }

  void _startOperation(
    _AsyncBuildOperation operation,
    AsyncBuildExecutor execute,
  ) {
    if (!_isCurrentOperation(operation)) {
      operation.complete();
      return;
    }

    _hasStarted = true;
    _isOutOfDate = false;
    _activeOperation = operation;
    _runningOperations.add(operation);

    unawaited(_executeOperation(operation, execute));
  }

  Future<void> _executeOperation(
    _AsyncBuildOperation operation,
    AsyncBuildExecutor execute,
  ) async {
    final int token = operation.token;

    try {
      await execute(token, operation.reason);
      operation.completeExecution();
    } catch (error, stackTrace) {
      operation.completeExecutionError(error, stackTrace);
    } finally {
      _runningOperations.remove(operation);

      if (identical(_activeOperation, operation)) {
        _activeOperation = null;
      }
    }
  }

  bool _isCurrentOperation(_AsyncBuildOperation operation) {
    return isCurrent(operation.token);
  }

  void dispose() {
    if (_disposed) return;

    _disposed = true;
    _onInvalidateOperations = null;
    _generationGuard.invalidate();

    // Release pending callers.
    _pendingOperation?.complete();
    _pendingOperation = null;

    // Release callers awaiting running operations. The underlying asynchronous
    // work may continue, but its results are no longer valid.
    for (final _AsyncBuildOperation operation in _runningOperations.toList()) {
      operation.complete();
    }

    _runningOperations.clear();
    _activeOperation = null;
    _latestOperation = null;
  }
}

/// Runs one build operation identified by [token], started for [reason].
@internal
typedef AsyncBuildExecutor = Future<void> Function(
  int token,
  AsyncBuildReason reason,
);

/// Represents one asynchronous build operation and its completion signals.
///
/// Its token can change while pending. Once execution starts, its token
/// remains fixed for the lifetime of the operation.
final class _AsyncBuildOperation {
  _AsyncBuildOperation({required this.token, required this.reason});

  int token;

  AsyncBuildReason reason;

  final Completer<void> _changedCompleter = Completer<void>();

  bool _isCompleted = false;
  bool _hasError = false;

  Object? _error;
  StackTrace? _stackTrace;

  bool _isStopped = false;

  bool _isSuperseded = false;
  bool _hasExecutionCompleted = false;

  bool get isSuperseded => _isSuperseded;
  bool get hasExecutionCompleted => _hasExecutionCompleted;

  bool get isStopped => _isStopped;

  /// Stops the operation and releases its waiting callers.
  void stop() {
    if (_isStopped) return;

    _isStopped = true;
    complete();
  }

  /// Completes when the operation first finishes or becomes outdated.
  Future<void> get changed => _changedCompleter.future;

  bool get isCompleted => _isCompleted; // coverage:ignore-line
  bool get hasError => _hasError;

  Object? get error => _error;
  StackTrace? get stackTrace => _stackTrace;

  /// Wakes waiting callers so they can follow the replacement operation.
  void markSuperseded() {
    if (_isSuperseded || _isStopped || _isCompleted) return;

    _isSuperseded = true;
    _signalChanged();
  }

  void complete() {
    if (_isCompleted) return;

    _isCompleted = true;
    _signalChanged();
  }

  void completeExecution() {
    if (_isCompleted) return;

    _hasExecutionCompleted = true;
    complete();
  }

  void completeExecutionError(Object error, StackTrace stackTrace) {
    if (_isCompleted) return;

    _hasExecutionCompleted = true;
    _hasError = true;
    _error = error;
    _stackTrace = stackTrace;

    complete();
  }

  void _signalChanged() {
    if (!_changedCompleter.isCompleted) {
      _changedCompleter.complete();
    }
  }
}
