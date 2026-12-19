part of '../../../state/multi_state/multi_state.dart';

/// {@template change_notifier_kit.multi_view_state.aggregation}
/// ### State priority
///
/// The widget evaluates the states of the watched view-state listenables using
/// the following priority:
///
/// 1. **Error** — when any view-state listenable is in [ErrorState].
/// 2. **Initial** — when no error exists and any view-state listenable is in
///    [InitialState].
/// 3. **Loading** — when no error or initial state exists and any view-state
///    listenable is in [LoadingState].
/// 4. **Empty** — when no error, initial, or loading state exists and any
///    view-state listenable is in [EmptyState].
/// 5. **Data** — when none of the above conditions applies.
///
/// ### Empty state
///
/// A [ViewStateListenable] can expose [EmptyState] when its data represents an
/// empty [Iterable] result.
///
/// If any watched view-state listenable is in [EmptyState], the combined state
/// is [EmptyState]. This guarantees that the data callback is only invoked when
/// all watched view-state listenables are in [DataState].
///
/// ### Multiple view-state listenables in the same state
///
/// When multiple view-state listenables are in the same view-state, the first
/// matching listenable determines the details passed to the corresponding
/// callback. Listenables are considered in the order they are accessed through
/// `.watch`.
///
/// This applies to [ErrorState], [LoadingState], and [EmptyState].
///
/// For example, when multiple view-state listenables are loading, the loading
/// message from the first listenable is used. Likewise, the first listenable in
/// the error or empty state determines the details passed to its callback.
///
/// When the retry callback is invoked, it retries every watched view-state
/// listenable that is currently in [ErrorState] and has a retry operation
/// available.
///
/// ### Loading progress
///
/// Loading progress is calculated from the available progress values. Loading
/// states without progress do not contribute to the average.
///
/// ### Combined Data state
///
/// The data callback is invoked only when all watched view-state listenables are
/// in [DataState]. The combined value returned by [listenables] is passed
/// unchanged to the callback, preserving its original type. Each value is a
/// [ViewState], and its `.data` getter provides the underlying data.
///
/// ### Change detection
///
/// Multi View State widgets do not react to every notification from a watched
/// view-state listenable. A listener or builder is processed only when the
/// combined [ViewState] exposed by the widget changes.
///
/// The previous and current combined states are compared according to the
/// aggregated state:
///
/// - **Error** — a change is detected when the error information from the
///   first view-state listenable accessed through [listenables] that is in
///   [ErrorState] changes, or when the set of view-state listenables with an
///   available retry operation changes.
/// - **Initial** — a change is detected when the combined state enters
///   [InitialState]. Repeated [InitialState] values do not trigger the listener
///   or builder.
/// - **Loading** — a change is detected when the loading message from the
///   first view-state listenable accessed through [listenables] that is in
///   [LoadingState] changes, or when the aggregated loading progress changes.
/// - **Empty** — a change is detected when the empty-state message changes
///   or when the ordered list of listenables with an available refresh
///   operation changes.
/// - **Data** — a change is detected when the combined value returned by
///   [listenables] changes.
///
/// View-state listenables are considered in the order in which they are
/// accessed through `.watch`.
///
/// A notification from a view-state listenable does not trigger the listener
/// or builder when it does not change the combined state exposed by the
/// widget.
///
/// For example, when multiple view-state listenables are in [LoadingState],
/// changing the message of a later loading listenable does not trigger the
/// listener or builder if the first loading listenable's message and the
/// aggregated loading progress remain unchanged.
///
/// After a combined-state change is detected, `listenWhen` and `rebuildWhen`
/// are evaluated as additional user-defined filters.
/// {@endtemplate}

@internal
final class MultiViewStateUtils {
  static MultiViewStateAggregate _aggregate(
    List<ViewStateListenable<dynamic>> listenables,
  ) {
    ErrorState<dynamic>? firstErrorState;
    LoadingState<dynamic>? firstLoadingState;
    EmptyState<dynamic>? firstEmptyState;

    final List<ViewStateListenable<dynamic>> retryableListenables = [];
    final List<ViewStateListenable<dynamic>> refreshableListenables = [];

    bool hasInitialState = false;

    double loadingProgressTotal = 0.0;
    int loadingProgressCount = 0;

    for (final ViewStateListenable<dynamic> listenable in listenables) {
      final ViewState<dynamic> state = listenable.state;

      if (state is ErrorState<dynamic>) {
        firstErrorState ??= state;

        if (state.onRetry != null ||
            listenable is AsyncViewStateNotifier<dynamic>) {
          retryableListenables.add(listenable);
        }
        continue;
      }

      if (state is InitialState<dynamic>) {
        hasInitialState = true;
        continue;
      }

      if (state is LoadingState<dynamic>) {
        firstLoadingState ??= state;

        final double? progress = state.progress;

        if (progress != null) {
          loadingProgressTotal += progress;
          loadingProgressCount++;
        }

        continue;
      }

      if (state is EmptyState<dynamic>) {
        firstEmptyState ??= state;

        if (state.onRefresh != null ||
            listenable is AsyncViewStateNotifier<dynamic>) {
          refreshableListenables.add(listenable);
        }

        continue;
      }
    }

    if (firstErrorState != null) {
      return MultiViewStateAggregate.error(
        errorInfo: firstErrorState.errorInfo,
        error: firstErrorState.error,
        stackTrace: firstErrorState.stackTrace,
        retryableListenables: List.unmodifiable(retryableListenables),
      );
    }

    if (hasInitialState) {
      return const MultiViewStateAggregate.initial();
    }

    if (firstLoadingState != null) {
      final double? loadingProgress = loadingProgressCount == 0
          ? null
          : loadingProgressTotal / loadingProgressCount;

      return MultiViewStateAggregate.loading(
        message: firstLoadingState.message,
        progress: loadingProgress,
      );
    }

    if (firstEmptyState != null) {
      return MultiViewStateAggregate.empty(
        message: firstEmptyState.message,
        refreshableListenables: List.unmodifiable(refreshableListenables),
      );
    }

    return const MultiViewStateAggregate.data();
  }

  static VoidCallback? _createRetryCallback(
    List<ViewStateListenable<dynamic>> listenables,
  ) {
    return _createStateActionCallback(
      listenables: listenables,
      matchesState: (state) => state is ErrorState<dynamic>,
      getStateCallback: (state) {
        return state is ErrorState<dynamic> ? state.onRetry : null;
      },
      callbackErrorMessage:
          'While invoking ErrorState.onRetry in the MultiViewState retry operation.',
    );
  }

  static VoidCallback? _createRefreshCallback(
    List<ViewStateListenable<dynamic>> listenables,
  ) {
    return _createStateActionCallback(
      listenables: listenables,
      matchesState: (state) => state is EmptyState<dynamic>,
      getStateCallback: (state) {
        return state is EmptyState<dynamic> ? state.onRefresh : null;
      },
      callbackErrorMessage:
          'While invoking EmptyState.onRefresh in the MultiViewState refresh operation.',
    );
  }

  static VoidCallback? _createStateActionCallback({
    required List<ViewStateListenable<dynamic>> listenables,
    required bool Function(ViewState<dynamic> state) matchesState,
    required VoidCallback? Function(ViewState<dynamic> state) getStateCallback,
    required String callbackErrorMessage,
  }) {
    bool canPerformAction(ViewStateListenable<dynamic> listenable) {
      final state = listenable.state;

      return matchesState(state) &&
          (getStateCallback(state) != null ||
              listenable is AsyncViewStateNotifier<dynamic>);
    }

    if (!listenables.any(canPerformAction)) {
      return null;
    }

    return () {
      for (final ViewStateListenable<dynamic> listenable in listenables) {
        final state = listenable.state;

        if (!matchesState(state)) {
          continue;
        }

        final callback = getStateCallback(state);

        if (callback != null) {
          try {
            callback();
          } catch (error, stackTrace) {
            reportErrorToFlutter(
              error,
              stackTrace,
              message:
                  '$callbackErrorMessage '
                  'ViewStateListenable: ${listenable.runtimeType}; '
                  'state: ${state.runtimeType}.',
            );
          }
        } else if (listenable is AsyncViewStateNotifier<dynamic>) {
          listenable.refresh().ignore();
        }
      }
    };
  }

  static void handleListener<T>(
    BuildContext context,
    T state,
    MultiViewStateAggregateSnapshot aggregate,
    ErrorStateListener? errorStateListener,
    InitialStateListener? initialStateListener,
    LoadingStateListener? loadingStateListener,
    EmptyStateListener? emptyStateListener,
    DataStateListener<T>? dataStateListener,
  ) {
    switch (aggregate.status) {
      case MultiViewStateAggregateStatus.error:
        final VoidCallback? onRetry = aggregate.onRetry;

        final errorDetails = ErrorStateDetails(
          errorInfo: ViewStateWidgetUtils.resolveErrorInfo(
            context,
            aggregate.errorInfo!,
          ),
          error: aggregate.error!,
          stackTrace: aggregate.stackTrace!,
          onRetry: onRetry,
        );

        errorStateListener?.call(context, errorDetails);

      case MultiViewStateAggregateStatus.initial:
        initialStateListener?.call(context);

      case MultiViewStateAggregateStatus.loading:
        final loadingDetails = LoadingStateDetails(
          message: context.resolveViewStateMessage(aggregate.loadingMessage),
          progress: aggregate.loadingProgress,
        );
        loadingStateListener?.call(context, loadingDetails);

      case MultiViewStateAggregateStatus.empty:
        final VoidCallback? onRefresh = aggregate.onRefresh;

        final emptyStateDetails = EmptyStateDetails(
          message: context.resolveViewStateMessage(aggregate.emptyMessage),
          onRefresh: onRefresh,
        );

        emptyStateListener?.call(context, emptyStateDetails);

      case MultiViewStateAggregateStatus.data:
        dataStateListener?.call(context, state);
    }
  }

  static Widget handleBuilder<T>(
    T state,
    MultiViewStateAggregateSnapshot aggregate,
    ErrorStateBuilder? errorBuilder,
    BuildContext context,
    bool isSliver,
    InitialStateBuilder? initialBuilder,
    LoadingStateBuilder? loadingBuilder,
    EmptyStateBuilder? emptyBuilder,
    DataStateBuilder<T> dataBuilder,
    Widget? child,
  ) {
    switch (aggregate.status) {
      case MultiViewStateAggregateStatus.error:
        return _buildErrorWidget(aggregate, errorBuilder, context, isSliver);

      case MultiViewStateAggregateStatus.initial:
        return ViewStateWidgetUtils.buildInitialWidget(
          context,
          initialBuilder,
          isSliver,
        );

      case MultiViewStateAggregateStatus.loading:
        return ViewStateWidgetUtils.buildLoadingWidget(
          context,
          loadingBuilder,
          aggregate.loadingMessage,
          aggregate.loadingProgress,
          isSliver,
        );

      case MultiViewStateAggregateStatus.empty:
        return _buildEmptyWidget(aggregate, emptyBuilder, context, isSliver);

      case MultiViewStateAggregateStatus.data:
        return dataBuilder(context, state, child);
    }
  }

  static Widget _buildEmptyWidget(
    MultiViewStateAggregateSnapshot aggregate,
    EmptyStateBuilder? emptyBuilder,
    BuildContext context,
    bool isSliver,
  ) {

    final details = EmptyStateDetails(
      message: context.resolveViewStateMessage(aggregate.emptyMessage),
      onRefresh: aggregate.onRefresh,
    );

    return emptyBuilder?.call(context, details) ??
        context.emptyStateWidget(context, details, isSliver);
  }

  static Widget _buildErrorWidget(
    MultiViewStateAggregateSnapshot aggregate,
    ErrorStateBuilder? errorBuilder,
    BuildContext context,
    bool isSliver,
  ) {
    final details = ErrorStateDetails(
      errorInfo: ViewStateWidgetUtils.resolveErrorInfo(
        context,
        aggregate.errorInfo!,
      ),
      error: aggregate.error!,
      stackTrace: aggregate.stackTrace!,
      onRetry: aggregate.onRetry,
    );

    return errorBuilder?.call(context, details) ??
        context.errorStateWidget(context, details, isSliver);
  }
}
