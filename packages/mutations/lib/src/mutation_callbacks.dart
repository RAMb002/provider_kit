import 'dart:async';

import 'package:mutations/src/mutation.dart';

/// The operation executed by [Mutation.run].
///
/// Its returned value becomes the data of [MutationSuccess] and
/// [MutationSucceeded]. An error it throws becomes [MutationError] and
/// [MutationErrored], and isn't rethrown.
typedef MutationActionCallback<T> = Future<T> Function();

/// Called by [Mutation.run] with the data of a successful execution.
///
/// Called after [MutationSuccess] is published, and awaited before
/// [Mutation.run] completes. If it throws, [Mutation.run] completes with that
/// error.
typedef MutationSuccessCallback<T> = FutureOr<void> Function(T data);

/// Called by [Mutation.run] with the error of a failed execution.
///
/// Called after [MutationError] is published, and awaited before
/// [Mutation.run] completes. If it throws, [Mutation.run] completes with that
/// error.
typedef MutationErrorCallback = FutureOr<void> Function(
  Object error,
  StackTrace stackTrace,
);
