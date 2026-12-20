import 'package:async_state/src/state/async_state.dart';
import 'package:async_state/src/state/async_state_callbacks.dart';
import 'package:meta/meta.dart';

/// Combines [states] into a single [AsyncState].
///
/// The result is the first of these that applies:
///
/// 1. [AsyncError] when any state is an error.
/// 2. [AsyncInitial] when any state is initial.
/// 3. [AsyncLoading] when any state is loading.
/// 4. [AsyncData] with the value of [combineData] when every state has data.
///
/// [combineData] is called only in the last case, so it can read the data of
/// every state directly.
@internal
AsyncState<R> combineAsyncStates<R>(
  List<AsyncState<Object?>> states,
  R Function() combineData,
) {
  final List<AsyncError<Object?>> errors = states
      .whereType<AsyncError<Object?>>()
      .toList();
  if (errors.isNotEmpty) return _combineErrors(errors);

  if (states.any((AsyncState<Object?> state) => state.isInitial)) {
    return AsyncInitial<R>();
  }

  final List<AsyncLoading<Object?>> loadings = states
      .whereType<AsyncLoading<Object?>>()
      .toList();
  if (loadings.isNotEmpty) return _combineLoadings(loadings);

  return _combineData(combineData);
}

/// The first error, retried together with every other error.
AsyncError<R> _combineErrors<R>(List<AsyncError<Object?>> errors) {
  final AsyncError<Object?> first = errors.first;

  return AsyncError<R>(
    first.error,
    first.stackTrace,
    errorInfo: first.errorInfo,
    onRetry: _combineRetries(<RetryCallback>{
      for (final AsyncError<Object?> error in errors) ?error.onRetry,
    }),
  );
}

/// The first message, with the average progress of the states that report
/// one.
AsyncLoading<R> _combineLoadings<R>(List<AsyncLoading<Object?>> loadings) {
  final List<double> progresses = <double>[
    for (final AsyncLoading<Object?> loading in loadings) ?loading.progress,
  ];

  return AsyncLoading<R>(loadings.first.message, _average(progresses));
}

/// The average of [values], or `null` when there are none.
double? _average(List<double> values) {
  if (values.isEmpty) return null;

  return values.reduce((double sum, double value) => sum + value) /
      values.length;
}

/// The combined data, or the failure of combining it.
AsyncState<R> _combineData<R>(R Function() combineData) {
  try {
    return AsyncData<R>(combineData());
  } catch (error, stackTrace) {
    return AsyncError<R>(error, stackTrace);
  }
}

/// A single callback that runs every distinct retry.
///
/// A lone retry is returned as is, so combining the same error twice gives
/// equal results.
RetryCallback? _combineRetries(Set<RetryCallback> retries) {
  return switch (retries.toList(growable: false)) {
    [] => null,
    [final RetryCallback retry] => retry,
    final List<RetryCallback> all => () => _retryAll(all),
  };
}

/// Runs every retry, even when one throws, then rethrows the first error.
void _retryAll(List<RetryCallback> retries) {
  (Object, StackTrace)? firstFailure;

  for (final RetryCallback retry in retries) {
    try {
      retry();
    } catch (error, stackTrace) {
      firstFailure ??= (error, stackTrace);
    }
  }

  if (firstFailure case (final Object error, final StackTrace stackTrace)) {
    Error.throwWithStackTrace(error, stackTrace);
  }
}
