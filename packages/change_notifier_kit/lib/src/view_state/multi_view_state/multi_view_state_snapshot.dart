import 'package:change_notifier_kit/src/errors/error_info.dart';
import 'package:change_notifier_kit/src/view_state/index.dart'
    show
        AsyncViewStateNotifier,
        EmptyState,
        ErrorState,
        ViewState,
        ViewStateListenable;
import 'package:flutter/foundation.dart' show VoidCallback;

/// Represents the overall ViewState status derived from multiple
/// [ViewStateListenable] instances.
///
/// The aggregate follows this priority when determining its status:
///
/// 1. [error] — when any watched listenable is in an error state.
/// 2. [initial] — when no error exists and any listenable is in an initial state.
/// 3. [loading] — when no error or initial state exists and any listenable
///    is in a loading state.
/// 4. [empty] — when no error, initial, or loading state exists and any
///    listenable is in an empty state.
/// 5. [data] — when all watched listenables are in a data state.
///
/// This status describes the overall state of the watched listenables,
/// independently of the combined value returned by the `listenables` callback.
enum MultiViewStateAggregateStatus {
  /// At least one watched listenable is in an error state.
  ///
  /// Error has the highest priority. The error information exposed by the
  /// aggregate comes from the first error-state listenable in `.watch` order.
  ///
  /// The aggregate can also expose [MultiViewStateAggregateSnapshot.onRetry]
  /// when at least one error-state listenable has a retry operation available.
  error,

  /// At least one watched listenable is in an initial state, and none is
  /// currently in an error state.
  ///
  /// Initial has priority over loading, empty, and data.
  initial,

  /// At least one watched listenable is in a loading state, and none is in
  /// an error or initial state.
  ///
  /// The loading message comes from the first loading-state listenable in
  /// `.watch` order.
  ///
  /// Loading progress is calculated as the average of the available progress
  /// values. Loading states without a progress value are excluded.
  loading,

  /// At least one watched listenable is in an empty state, and none is in
  /// an error, initial, or loading state.
  ///
  /// The empty message comes from the first empty-state listenable in
  /// `.watch` order.
  ///
  /// The aggregate can also expose [MultiViewStateAggregateSnapshot.onRefresh]
  /// when at least one empty-state listenable has a refresh operation available.
  empty,

  /// All watched listenables are in a data state.
  ///
  /// In this status, the combined value returned by the `listenables`
  /// callback represents the current data from all watched listenables.
  data,
}

/// Read-only snapshot of the aggregated ViewState information derived from
/// multiple [ViewStateListenable] instances.
///
/// This interface is part of the advanced widget extension API. It is
/// provided to custom Multi View State listener and builder implementations
/// so they can inspect the overall ViewState status and its associated
/// information without depending on the internal aggregation implementation.
///
/// ## Combined state and aggregate snapshot
///
/// Multi View State widgets maintain two separate values:
///
/// - **Combined state** — the value of type `T` returned by the `listenables`
///   callback. It contains the individual [ViewState] values and preserves
///   the return type of the callback. For example, it can be a record,
///   list, or custom object.
/// - **Aggregate snapshot** — this interface describes the overall ViewState
///   status derived from those individual listenables. It contains the
///   information needed to handle the aggregated Error, Initial, Loading,
///   Empty, and Data states.
///
/// The aggregate snapshot does not contain or replace the combined state.
/// Both are provided separately to the listener and builder callbacks.
///
/// ## Aggregation behavior
///
/// The aggregate status is determined using the following priority:
///
/// Error, Initial, Loading, Empty, then Data.
///
/// When multiple listenables are in the same state, their order of access
/// through `.watch` determines which listenable supplies the corresponding
/// error information, loading message, or empty message.
///
/// Loading progress is averaged across all loading-state listenables that
/// provide a progress value.
///
/// ## Retry and refresh operations
///
/// [onRetry] and [onRefresh] expose combined operations for the watched
/// listenables.
///
/// - [onRetry] invokes the retry operation of every currently error-state
///   listenable that supports retry.
/// - [onRefresh] invokes the refresh operation of every currently empty-state
///   listenable that supports refresh.
///
/// An explicit `ErrorState.onRetry` or `EmptyState.onRefresh` callback takes
/// precedence. When an explicit callback is unavailable, an
/// [AsyncViewStateNotifier] can use its `refresh()` operation as a fallback.
///
/// These getters return `null` when no eligible operation is available.
///
/// The returned callbacks operate on the underlying listenables. They do not
/// change the aggregate snapshot itself; subsequent listenable notifications
/// are responsible for updating the widgets.
///
/// ## Intended usage
///
/// This interface is primarily intended for developers extending
/// `MultiViewStateListenerBase` and `MultiViewStateBuilderBase` through the
/// `change_notifier_kit_base.dart` entry point.
///
/// It allows custom implementations to inspect the aggregate and implement
/// their own state handling or rendering behavior without accessing internal
/// listenable collections, identity tracking, or aggregation utilities.
///
/// The interface intentionally exposes read-only information rather than
/// the internal aggregation machinery.
abstract interface class MultiViewStateAggregateSnapshot {
  /// The overall ViewState status derived from the watched listenables.
  ///
  /// Determines which of the aggregate's status-specific information is
  /// available.
  MultiViewStateAggregateStatus get status;

  // Error information.

  /// The error information associated with the first error-state listenable
  /// in `.watch` order.
  ///
  /// Available when [status] is [MultiViewStateAggregateStatus.error].
  ///
  /// Used by the default Multi View State error handling implementation to
  /// resolve and present the appropriate error information.
  ErrorInfo? get errorInfo;

  /// The error object from the first error-state listenable in `.watch` order.
  ///
  /// Available when [status] is [MultiViewStateAggregateStatus.error].
  Object? get error;

  /// The stack trace associated with the first error-state listenable
  /// in `.watch` order.
  ///
  /// Available when [status] is [MultiViewStateAggregateStatus.error].
  StackTrace? get stackTrace;

  // Loading information.

  /// The loading message from the first loading-state listenable in
  /// `.watch` order.
  ///
  /// Available when [status] is [MultiViewStateAggregateStatus.loading].
  String? get loadingMessage;

  /// The average progress of all loading-state listenables that provide
  /// a progress value.
  ///
  /// Loading states without progress are excluded from the average.
  ///
  /// Available when [status] is [MultiViewStateAggregateStatus.loading].
  ///
  /// Returns `null` when none of the loading-state listenables provide progress.
  double? get loadingProgress;

  // Empty information.

  /// The empty-state message from the first empty-state listenable in
  /// `.watch` order.
  ///
  /// Available when [status] is [MultiViewStateAggregateStatus.empty].
  String? get emptyMessage;

  // Combined operations.

  /// Returns a callback that retries all currently retryable error-state
  /// listenables.
  ///
  /// A listenable is eligible when its current [ErrorState] provides an
  /// `onRetry` callback or it is an [AsyncViewStateNotifier] that supports
  /// the implicit `refresh()` fallback.
  ///
  /// Explicit retry callbacks take precedence over the asynchronous fallback.
  /// The combined callback invokes every eligible operation rather than
  /// retrying only the first error-state listenable.
  ///
  /// Returns `null` when no watched error-state listenable supports retry.
  ///
  /// Available when [status] is [MultiViewStateAggregateStatus.error].
  VoidCallback? get onRetry;

  /// Returns a callback that refreshes all currently refreshable empty-state
  /// listenables.
  ///
  /// A listenable is eligible when its current [EmptyState] provides an
  /// `onRefresh` callback or it is an [AsyncViewStateNotifier] that supports
  /// the implicit `refresh()` fallback.
  ///
  /// Explicit refresh callbacks take precedence over the asynchronous fallback.
  /// The combined callback invokes every eligible operation rather than
  /// refreshing only the first empty-state listenable.
  ///
  /// Returns `null` when no watched empty-state listenable supports refresh.
  ///
  /// Available when [status] is [MultiViewStateAggregateStatus.empty].
  VoidCallback? get onRefresh;
}
