import 'dart:async';

import 'package:meta/meta.dart';
import 'package:mutations/src/internal/outdated_signal.dart';
import 'package:mutations/src/mutation.dart';
import 'package:mutations/src/mutation_callbacks.dart';

/// A single [Mutation.run] call: its operation, callbacks, and result.
@internal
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

  /// Completed when this execution is ignored, for [Mutation.whenOutdated].
  final OutdatedSignal outdated = OutdatedSignal();

  MutationIgnoreReason? _ignoreReason;
  bool _isCommitted = false;

  /// Why this execution is ignored, or `null` while it isn't.
  MutationIgnoreReason? get ignoreReason => _ignoreReason;

  /// Whether this execution's outcome was accepted.
  ///
  /// A committed execution can no longer be ignored.
  bool get isCommitted => _isCommitted;

  /// Accepts the outcome of this execution.
  void commit() {
    assert(_ignoreReason == null, 'An ignored execution was committed.');
    _isCommitted = true;
  }

  /// Ignores this execution for [reason], and completes [outdated].
  ///
  /// Has no effect once the outcome is committed, or when the execution is
  /// already ignored: the first reason is kept.
  void ignore(MutationIgnoreReason reason) {
    if (_isCommitted || _ignoreReason != null) return;

    _ignoreReason = reason;
    outdated.complete();
  }
}
