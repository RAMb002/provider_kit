import 'package:async_state/async_state.dart';
import 'package:flutter/foundation.dart';
import 'package:state_widgets/src/async_state/async_state_widget_callbacks.dart';

/// An [AsyncState] the way an async widget presents it: with the retry
/// callback its error details carry, whether its data counts as empty, and
/// the reload callback of empty data.
///
/// A single source and the sources of a `.combine` widget both turn into a
/// presentation, so the two are built and listened to the same way.
@internal
@immutable
final class AsyncStatePresentation<T> {
  /// Creates the presentation of [state].
  const AsyncStatePresentation(
    this.state, {
    this.onRetry,
    this.isEmpty = false,
    this.onReload,
  });

  /// Presents a single [state].
  ///
  /// An error retries through its own `onRetry`, or else by refreshing
  /// [source]. Data is empty when [emptyWhen] says so, or without it, when
  /// it's an empty [Iterable] or [Map]. Empty data reloads by rebuilding
  /// [source]. A [source] that doesn't implement [AsyncOperations] does
  /// neither.
  factory AsyncStatePresentation.single(
    AsyncState<T> state, {
    required Object? source,
    EmptyWhen<T>? emptyWhen,
  }) {
    return switch (state) {
      AsyncError<T>(:final RetryCallback? onRetry) => AsyncStatePresentation(
        state,
        onRetry: onRetry ?? _refreshCallback(source),
      ),
      AsyncData<T>(:final T data)
          when emptyWhen?.call(data) ?? isEmptyData(data) =>
        AsyncStatePresentation(
          state,
          isEmpty: true,
          onReload: _rebuildCallback(source),
        ),
      _ => AsyncStatePresentation(state),
    };
  }

  /// The state to present.
  final AsyncState<T> state;

  /// Retries when [state] is an error, or `null` when nothing can.
  final VoidCallback? onRetry;

  /// Whether [state] is data that counts as empty.
  final bool isEmpty;

  /// Reloads when [state] is empty data, or `null` when nothing can.
  final VoidCallback? onReload;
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

/// Retries an error of [source], when it implements [AsyncOperations].
///
/// The refresh isn't awaited, and its errors are ignored: the source reports
/// them through its state.
VoidCallback? _refreshCallback(Object? source) {
  if (source is! AsyncOperations) return null;

  return () => source.refresh().ignore();
}

/// Reloads the empty data of [source], when it implements [AsyncOperations].
///
/// It rebuilds rather than refreshes, because a refresh keeps the current
/// data on screen, and that data is empty. A rebuild shows the loading state
/// until the result arrives.
VoidCallback? _rebuildCallback(Object? source) {
  if (source is! AsyncOperations) return null;

  return () => source.rebuild().ignore();
}
