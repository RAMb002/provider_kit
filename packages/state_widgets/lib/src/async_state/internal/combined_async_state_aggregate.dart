import 'package:async_state/async_state.dart';
import 'package:flutter/foundation.dart';
import 'package:state_core/state_core.dart';
import 'package:state_widgets/src/async_state/internal/async_state_presentation.dart';

/// A source that a `.combine` async widget watches.
typedef AsyncStateSource = StateSource<AsyncState<Object?>>;

/// What the sources of a `.combine` async widget amount to together.
///
/// The sources are taken in the order they were read through `.watch`, with
/// async_state's combine priority: error, then initial, then loading, then
/// data. The first error and the first loading state supply the details,
/// and the progress is the average of the progress values given.
///
/// It holds only what the builders and listeners receive, so that two
/// aggregates can be compared with [isSameAs].
@internal
@immutable
sealed class CombinedAsyncStateAggregate {
  const CombinedAsyncStateAggregate();

  /// Aggregates the current states of [sources].
  factory CombinedAsyncStateAggregate.of(List<AsyncStateSource> sources) {
    AsyncError<Object?>? firstError;
    AsyncLoading<Object?>? firstLoading;
    bool hasInitial = false;
    bool isEmpty = false;

    final List<AsyncStateSource> retrySources = [];
    final List<AsyncStateSource> reloadSources = [];

    double progressTotal = 0;
    int progressCount = 0;

    for (final AsyncStateSource source in sources) {
      switch (source.state) {
        case final AsyncError<Object?> error:
          firstError ??= error;

          if (error.onRetry != null || source is AsyncOperations) {
            retrySources.add(source);
          }

        case AsyncInitial<Object?>():
          hasInitial = true;

        case final AsyncLoading<Object?> loading:
          firstLoading ??= loading;

          if (loading.progress case final double progress) {
            progressTotal += progress;
            progressCount++;
          }

        case AsyncData<Object?>(:final Object? data):
          if (!isEmptyData(data)) continue;

          isEmpty = true;

          if (source is AsyncOperations) reloadSources.add(source);
      }
    }

    if (firstError != null) {
      return _ErrorAggregate(
        firstError,
        retrySources: List.unmodifiable(retrySources),
      );
    }

    if (hasInitial) return const _InitialAggregate();

    if (firstLoading != null) {
      return _LoadingAggregate(
        message: firstLoading.message,
        progress: progressCount == 0 ? null : progressTotal / progressCount,
      );
    }

    return _DataAggregate(
      isEmpty: isEmpty,
      reloadSources: List.unmodifiable(reloadSources),
    );
  }

  /// Whether every source has data.
  bool get isData => this is _DataAggregate;

  /// Whether this aggregate presents the same as [other].
  ///
  /// Only what reaches the builders and listeners is compared: the details
  /// of the first error or loading state, which sources the retry and
  /// reload callbacks reload, and whether the data is empty.
  bool isSameAs(CombinedAsyncStateAggregate other);

  /// Presents [value], the value of the widget's `source` callback.
  AsyncStatePresentation<T> present<T>(T value);
}

final class _ErrorAggregate extends CombinedAsyncStateAggregate {
  const _ErrorAggregate(this.error, {required this.retrySources});

  /// The error of the first source in error.
  final AsyncError<Object?> error;

  /// The sources in error that can be retried, in `.watch` order.
  final List<AsyncStateSource> retrySources;

  @override
  bool isSameAs(CombinedAsyncStateAggregate other) {
    return other is _ErrorAggregate &&
        other.error.errorInfo == error.errorInfo &&
        other.error.error == error.error &&
        other.error.stackTrace == error.stackTrace &&
        _isSameSources(other.retrySources, retrySources);
  }

  @override
  AsyncStatePresentation<T> present<T>(T value) {
    return AsyncStatePresentation<T>(
      AsyncError<T>(error.error, error.stackTrace, errorInfo: error.errorInfo),
      onRetry: retrySources.isEmpty ? null : _retry,
    );
  }

  /// Retries every source in [retrySources] that is still in error: through
  /// the error's own `onRetry`, or else by rebuilding the source.
  void _retry() {
    for (final AsyncStateSource source in retrySources) {
      final AsyncState<Object?> state = source.state;

      if (state is! AsyncError<Object?>) continue;

      final RetryCallback? onRetry = state.onRetry;

      if (onRetry != null) {
        _guard(
          onRetry,
          'while calling AsyncError.onRetry for ${describeIdentity(source)}',
        );
      } else if (source case final AsyncOperations operations) {
        _guard(
          () => operations.rebuild().ignore(),
          'while calling AsyncOperations.rebuild for '
          '${describeIdentity(source)}',
        );
      }
    }
  }
}

final class _InitialAggregate extends CombinedAsyncStateAggregate {
  const _InitialAggregate();

  @override
  bool isSameAs(CombinedAsyncStateAggregate other) =>
      other is _InitialAggregate;

  @override
  AsyncStatePresentation<T> present<T>(T value) {
    return AsyncStatePresentation<T>(AsyncInitial<T>());
  }
}

final class _LoadingAggregate extends CombinedAsyncStateAggregate {
  const _LoadingAggregate({required this.message, required this.progress});

  /// The message of the first loading source.
  final String? message;

  /// The average progress of the loading sources that give one.
  final double? progress;

  @override
  bool isSameAs(CombinedAsyncStateAggregate other) {
    return other is _LoadingAggregate &&
        other.message == message &&
        other.progress == progress;
  }

  @override
  AsyncStatePresentation<T> present<T>(T value) {
    return AsyncStatePresentation<T>(AsyncLoading<T>(message, progress));
  }
}

final class _DataAggregate extends CombinedAsyncStateAggregate {
  const _DataAggregate({required this.isEmpty, required this.reloadSources});

  /// Whether any source has empty data.
  final bool isEmpty;

  /// The sources with empty data that can be reloaded, in `.watch` order.
  final List<AsyncStateSource> reloadSources;

  @override
  bool isSameAs(CombinedAsyncStateAggregate other) {
    return other is _DataAggregate &&
        other.isEmpty == isEmpty &&
        _isSameSources(other.reloadSources, reloadSources);
  }

  @override
  AsyncStatePresentation<T> present<T>(T value) {
    return AsyncStatePresentation<T>(
      AsyncData<T>(value),
      isEmpty: isEmpty,
      onReload: reloadSources.isEmpty ? null : _reload,
    );
  }

  /// Rebuilds every source in [reloadSources] that still has empty data.
  void _reload() {
    for (final AsyncStateSource source in reloadSources) {
      if (source.state case AsyncData<Object?>(:final Object? data)
          when isEmptyData(data)) {
        _guard(
          () => (source as AsyncOperations).rebuild().ignore(),
          'while calling AsyncOperations.rebuild for '
          '${describeIdentity(source)}',
        );
      }
    }
  }
}

/// Calls [callback], and reports what it throws without stopping the
/// callbacks that follow.
void _guard(VoidCallback callback, String description) {
  try {
    callback();
  } catch (error, stackTrace) {
    FlutterError.reportError(
      FlutterErrorDetails(
        exception: error,
        stack: stackTrace,
        library: 'state_widgets',
        context: ErrorDescription(description),
      ),
    );
  }
}

/// Whether [a] and [b] hold the same sources, in the same order.
bool _isSameSources(List<AsyncStateSource> a, List<AsyncStateSource> b) {
  if (a.length != b.length) return false;

  for (int index = 0; index < a.length; index++) {
    if (!identical(a[index], b[index])) return false;
  }

  return true;
}
