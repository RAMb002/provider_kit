import 'dart:async';

import 'package:meta/meta.dart';
import 'package:state_core/state_core.dart' show GenerationGuard;

part 'async_build_operation.dart';

/// Why a build operation was started.
@internal
enum AsyncBuildReason { initial, refresh, rebuild }

/// Runs one build operation identified by [token], started for [reason].
@internal
typedef AsyncBuildExecutor = Future<void> Function(
  int token,
  AsyncBuildReason reason,
);

/// Decides which build operation runs, and what its callers wait for.
///
/// At most one operation is current: the scheduled one, or else the active
/// one. A request either joins it or replaces it. The work of a replaced
/// operation continues, but its token is outdated.
///
/// State transitions and error handling remain the task's responsibility.
@internal
final class AsyncBuildManager {
  final GenerationGuard _generationGuard = GenerationGuard();

  /// The operation that starts in the next microtask.
  _AsyncBuildOperation? _pendingOperation;

  /// The operation that started last, while its work is running.
  _AsyncBuildOperation? _activeOperation;

  /// The operation requested last, kept after its end for callers that still
  /// have to follow it.
  _AsyncBuildOperation? _latestOperation;

  bool _hasStarted = false;

  /// Whether [invalidate] was called and no operation has started since.
  bool _isOutOfDate = false;

  bool _isDisposed = false;

  void Function()? _onInvalidateOperations;

  bool get isDisposed => _isDisposed;

  /// Whether any operation has started since the last [stop], even if it has
  /// finished since.
  bool get hasStarted => _hasStarted;

  /// Whether a scheduled operation hasn't started yet.
  bool get hasPendingOperation => _pendingOperation != null;

  /// Whether that operation is a rebuild.
  bool get hasPendingRebuild =>
      _pendingOperation?.reason == AsyncBuildReason.rebuild;

  /// Whether [token] belongs to the current generation.
  bool isCurrent(int token) {
    return !_isDisposed && _generationGuard.isCurrent(token);
  }

  /// Completes when the generation of [token] becomes outdated.
  Future<void> whenOutdated(int token) => _generationGuard.whenOutdated(token);

  /// Registers the callback used to invalidate independent async operations.
  void bindOperationInvalidator(void Function() callback) {
    _onInvalidateOperations = callback;
  }

  void _invalidateOperations() => _onInvalidateOperations?.call();

  /// Waits for the current operation like [refresh], but never starts one and
  /// leaves captured tokens valid.
  ///
  /// Returns `null` when there is no such operation.
  Future<void>? waitForCurrent() {
    final _AsyncBuildOperation? current = _pendingOperation ?? _activeOperation;

    return current == null ? null : _waitFor(current);
  }

  /// Joins the current operation, or starts the initial one.
  Future<void> startInitial(AsyncBuildExecutor execute) {
    final Future<void>? current = waitForCurrent();
    if (current != null) return current;

    _invalidateOperations();

    return _start(AsyncBuildReason.initial, execute);
  }

  /// Joins the current operation, or starts a refresh.
  ///
  /// An active operation that [invalidate] marked as out of date is replaced
  /// instead. Requests made before the replacement starts share it.
  Future<void> refresh(AsyncBuildExecutor execute) async {
    _invalidateOperations();

    if (_isOutOfDate && !hasPendingOperation) {
      await _schedule(AsyncBuildReason.refresh, execute);
      return;
    }

    await (waitForCurrent() ?? _start(AsyncBuildReason.refresh, execute));
  }

  /// Replaces the current operation with a rebuild.
  ///
  /// Requests made before the rebuild starts share it.
  Future<void> rebuild(AsyncBuildExecutor execute) {
    _invalidateOperations();

    return _schedule(AsyncBuildReason.rebuild, execute);
  }

  /// Marks the data and the active operation as out of date.
  ///
  /// The next [refresh] replaces that operation instead of joining it.
  void invalidate() {
    if (_isDisposed) return;

    _invalidateOperations();
    _isOutOfDate = true;
  }

  /// Stops the current operation without a replacement, so that
  /// [startInitial] can start again.
  ///
  /// Waiting callers are released, and the stopped token is outdated.
  void stop() {
    abandon();
    _hasStarted = false;
  }

  /// Stops the current operation like [stop], but [hasStarted] stays as it is.
  void abandon() {
    if (_isDisposed) return;

    _isOutOfDate = false;
    _invalidateOperations();
    _generationGuard.next();
    _releaseOperations();
  }

  void dispose() {
    if (_isDisposed) return;

    _isDisposed = true;
    _onInvalidateOperations = null;
    _generationGuard.invalidate();
    _releaseOperations();
  }

  /// Releases every waiting caller, without waiting for running work to end.
  void _releaseOperations() {
    _pendingOperation?.stop();
    _activeOperation?.stop();

    _pendingOperation = null;
    _activeOperation = null;
    _latestOperation = null;
  }

  /// Starts an operation at once. There must be no current one.
  Future<void> _start(AsyncBuildReason reason, AsyncBuildExecutor execute) {
    if (_isDisposed) return Future<void>.value();

    final _AsyncBuildOperation operation = _createOperation(reason);
    unawaited(_run(operation, execute));

    return _waitFor(operation);
  }

  /// Replaces the current operation with one that starts in a microtask.
  Future<void> _schedule(AsyncBuildReason reason, AsyncBuildExecutor execute) {
    if (_isDisposed) return Future<void>.value();

    final _AsyncBuildOperation? pending = _pendingOperation;
    if (pending != null) {
      // It hasn't started yet, so it can represent the newer request too.
      pending
        ..token = _generationGuard.next()
        ..reason = reason;

      return _waitFor(pending);
    }

    final _AsyncBuildOperation operation = _createOperation(reason);
    _pendingOperation = operation;
    _activeOperation?.replace();

    scheduleMicrotask(() {
      // It was stopped in the meantime.
      if (!identical(_pendingOperation, operation)) return;

      _pendingOperation = null;
      unawaited(_run(operation, execute));
    });

    return _waitFor(operation);
  }

  _AsyncBuildOperation _createOperation(AsyncBuildReason reason) {
    return _latestOperation = _AsyncBuildOperation(
      token: _generationGuard.next(),
      reason: reason,
    );
  }

  Future<void> _run(
    _AsyncBuildOperation operation,
    AsyncBuildExecutor execute,
  ) async {
    _hasStarted = true;
    _isOutOfDate = false;
    _activeOperation = operation;

    try {
      await execute(operation.token, operation.reason);
      operation.finish();
    } catch (error, stackTrace) {
      operation.fail(error, stackTrace);
    } finally {
      if (identical(_activeOperation, operation)) _activeOperation = null;
    }
  }

  /// Waits until [operation] ends, and throws its error if it failed.
  ///
  /// When it is replaced, waits for the latest operation instead, without
  /// waiting for the outdated work. Errors of replaced operations are ignored.
  Future<void> _waitFor(_AsyncBuildOperation operation) async {
    _AsyncBuildOperation? current = operation;

    while (current != null && !_isDisposed) {
      await current.ended;
      if (_isDisposed) return;
      if (!current.isReplaced) {
        current.throwIfFailed();
        return;
      }

      current = _latestOperation;
    }
  }
}
