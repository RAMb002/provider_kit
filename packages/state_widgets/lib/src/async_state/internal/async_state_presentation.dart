import 'package:async_state/async_state.dart';
import 'package:flutter/foundation.dart';
import 'package:state_widgets/src/async_state/async_state_widget_callbacks.dart';

/// An [AsyncState] the way an async widget presents it: with the retry
/// callback its error details carry, whether its data counts as empty, and
/// the refresh callback of empty data.
///
/// A single source and the sources of a `.multi` widget both turn into a
/// presentation, so the two are built and listened to the same way.
@internal
@immutable
final class AsyncStatePresentation<T> {
  /// Creates the presentation of [state].
  const AsyncStatePresentation(
    this.state, {
    this.onRetry,
    this.isEmpty = false,
    this.onRefresh,
  });

  /// Presents a single [state].
  ///
  /// An error retries through its own `onRetry`, or else through
  /// [onRefresh]. Data is empty when [emptyWhen] says so, or without it,
  /// when it's an empty [Iterable] or [Map]. Empty data refreshes through
  /// [onRefresh].
  factory AsyncStatePresentation.single(
    AsyncState<T> state, {
    VoidCallback? onRefresh,
    EmptyWhen<T>? emptyWhen,
  }) {
    return switch (state) {
      AsyncError<T>(:final RetryCallback? onRetry) => AsyncStatePresentation(
        state,
        onRetry: onRetry ?? onRefresh,
      ),
      AsyncData<T>(:final T data)
          when emptyWhen?.call(data) ?? isEmptyData(data) =>
        AsyncStatePresentation(state, isEmpty: true, onRefresh: onRefresh),
      _ => AsyncStatePresentation(state),
    };
  }

  /// The state to present.
  final AsyncState<T> state;

  /// Retries when [state] is an error, or `null` when nothing can.
  final VoidCallback? onRetry;

  /// Whether [state] is data that counts as empty.
  final bool isEmpty;

  /// Refreshes when [state] is empty data, or `null` when nothing can.
  final VoidCallback? onRefresh;
}

/// Whether [data] is an empty [Iterable] or [Map].
@internal
bool isEmptyData(Object? data) {
  return switch (data) {
    Iterable<Object?>() => data.isEmpty,
    Map<Object?, Object?>() => data.isEmpty,
    _ => false,
  };
}

/// A callback that refreshes [source] when it implements [AsyncOperations],
/// or `null` otherwise.
///
/// The refresh isn't awaited, and its errors are ignored: the source reports
/// them through its state.
@internal
VoidCallback? refreshCallback(Object? source) {
  if (source is! AsyncOperations) return null;

  return () => source.refresh().ignore();
}
