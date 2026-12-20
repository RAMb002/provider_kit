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

  /// Why this execution must be ignored, once it is invalidated.
  MutationIgnoreReason? ignoreReason;

  /// Whether this execution's outcome was accepted.
  ///
  /// A committed outcome can no longer be ignored.
  bool isCommitted = false;
}
