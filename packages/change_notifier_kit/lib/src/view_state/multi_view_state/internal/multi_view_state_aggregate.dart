part of '../../../state/multi_state/multi_state.dart';

/// Internal snapshot of the values that are observable from the aggregated
/// Multi View State.
///
/// This is intentionally different from the individual listenable states.
/// It contains only the information that affects the combined state exposed
/// by Multi View State widgets.
@internal
@immutable
final class MultiViewStateAggregate implements MultiViewStateAggregateSnapshot {
  const MultiViewStateAggregate._({
    required this.status,
    this.errorInfo,
    this.error,
    this.stackTrace,
    this.retryableListenables,
    this.loadingMessage,
    this.loadingProgress,
    this.emptyMessage,
    this.refreshableListenables,
  });

  const MultiViewStateAggregate.error({
    required ErrorInfo errorInfo,
    required Object error,
    required StackTrace stackTrace,
    required List<ViewStateListenable<dynamic>> retryableListenables,
  }) : this._(
         status: MultiViewStateAggregateStatus.error,
         errorInfo: errorInfo,
         error: error,
         stackTrace: stackTrace,
         retryableListenables: retryableListenables,
       );

  const MultiViewStateAggregate.initial()
    : this._(status: MultiViewStateAggregateStatus.initial);

  const MultiViewStateAggregate.loading({
    required String? message,
    required double? progress,
  }) : this._(
         status: MultiViewStateAggregateStatus.loading,
         loadingMessage: message,
         loadingProgress: progress,
       );

  const MultiViewStateAggregate.empty({
    required String? message,
    required List<ViewStateListenable<dynamic>> refreshableListenables,
  }) : this._(
         status: MultiViewStateAggregateStatus.empty,
         emptyMessage: message,
         refreshableListenables: refreshableListenables,
       );

  const MultiViewStateAggregate.data()
    : this._(status: MultiViewStateAggregateStatus.data);

  @override
  final MultiViewStateAggregateStatus status;

  // Error aggregate.
  @override
  final ErrorInfo? errorInfo;
  @override
  final Object? error;
  @override
  final StackTrace? stackTrace;

  /// Listenables that contribute to the combined retry operation.
  ///
  /// Listenable identity matters here because two different listenables may have
  /// identical state values but represent different retry operations.
  final List<ViewStateListenable<dynamic>>? retryableListenables;

  // Loading aggregate.
  @override
  final String? loadingMessage;
  @override
  final double? loadingProgress;

  // Empty aggregate.
  @override
  final String? emptyMessage;

  /// Listenables that contribute to the combined refresh operation.
  ///
  /// Listenable identity matters because different listenables may expose
  /// identical empty-state messages but represent different refresh operations.
  final List<ViewStateListenable<dynamic>>? refreshableListenables;

  @override
  VoidCallback? get onRetry => MultiViewStateUtils._createRetryCallback(
    retryableListenables ?? const [],
  );

  @override
  VoidCallback? get onRefresh => MultiViewStateUtils._createRefreshCallback(
    refreshableListenables ?? const [],
  );

  /// Returns whether this aggregate represents the same observable state as
  /// [other].
  ///
  /// The comparison intentionally checks only values that can affect the
  /// corresponding Multi View State callback or builder.
  bool isSameAs(MultiViewStateAggregate other) {
    if (status != other.status) {
      return false;
    }

    return switch (status) {
      MultiViewStateAggregateStatus.initial ||
      MultiViewStateAggregateStatus.data => true,

      MultiViewStateAggregateStatus.loading =>
        loadingMessage == other.loadingMessage &&
            loadingProgress == other.loadingProgress,

      MultiViewStateAggregateStatus.empty =>
        emptyMessage == other.emptyMessage &&
            _sameRefreshableListenables(other),

      MultiViewStateAggregateStatus.error =>
        errorInfo == other.errorInfo &&
            error == other.error &&
            stackTrace == other.stackTrace &&
            _sameRetryableListenables(other),
    };
  }

  bool _sameRetryableListenables(MultiViewStateAggregate other) {
    return _sameListenables(retryableListenables, other.retryableListenables);
  }

  bool _sameRefreshableListenables(MultiViewStateAggregate other) {
    return _sameListenables(
      refreshableListenables,
      other.refreshableListenables,
    );
  }

  static bool _sameListenables(
    List<ViewStateListenable<dynamic>>? previous,
    List<ViewStateListenable<dynamic>>? current,
  ) {
    if (identical(previous, current)) {
      return true;
    }

    if (previous == null || current == null) {
      return false;
    }

    if (previous.length != current.length) {
      return false;
    }

    for (var index = 0; index < previous.length; index++) {
      if (!identical(previous[index], current[index])) {
        return false;
      }
    }

    return true;
  }
}
