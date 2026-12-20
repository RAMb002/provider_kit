import 'dart:async';

import 'package:mutations/src/mutation.dart';
import 'package:mutations/src/mutation_callbacks.dart';

/// A single [Mutation.run] call: its operation, callbacks, and result.
final class MutationExecution<T> {
  /// Creates an execution of [action].
  MutationExecution({required this.action, this.onSuccess, this.onError});

  /// The operation to execute.
  final MutationActionCallback<T> action;

  /// Called with the data when the execution succeeds.
  final MutationSuccessCallback<T>? onSuccess;

  /// Called with the error when the execution fails.
  final MutationErrorCallback? onError;

  /// Completes with the result returned by [Mutation.run].
  final Completer<MutationResult<T>> completer = Completer<MutationResult<T>>();

  MutationIgnoreReason? _ignoreReason;
  bool _isCommitted = false;

  /// Completes [whenOutdated]. Created on first use, so executions that
  /// nothing cancels don't allocate it.
  Completer<void>? _outdated;

  /// Why this execution is ignored, or `null` while it isn't.
  MutationIgnoreReason? get ignoreReason => _ignoreReason;

  /// Whether this execution's outcome was accepted.
  ///
  /// A committed execution can no longer be ignored.
  bool get isCommitted => _isCommitted;

  /// Completes when this execution is ignored.
  ///
  /// Never completes once the outcome is committed. It's released with the
  /// execution, so the callbacks attached to it aren't kept afterwards.
  Future<void> get whenOutdated {
    Completer<void>? outdated = _outdated;

    if (outdated == null) {
      outdated = _outdated = Completer<void>();
      if (_ignoreReason != null) outdated.complete();
    }

    return outdated.future;
  }

  /// Accepts the outcome of this execution.
  void commit() {
    assert(_ignoreReason == null, 'An ignored execution was committed.');
    _isCommitted = true;
  }

  /// Ignores this execution for [reason], and completes [whenOutdated].
  ///
  /// Has no effect once the outcome is committed, or when the execution is
  /// already ignored: the first reason is kept.
  void ignore(MutationIgnoreReason reason) {
    if (_isCommitted || _ignoreReason != null) return;

    _ignoreReason = reason;
    _outdated?.complete();
  }
}
