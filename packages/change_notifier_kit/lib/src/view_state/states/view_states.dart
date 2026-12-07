import 'package:change_notifier_kit/src/core/change_notifier_kit_core.dart';
import 'package:change_notifier_kit/src/errors/error_info.dart';
import 'package:change_notifier_kit/src/view_state/type_defs/view_state_callbacks.dart';
import 'package:flutter/widgets.dart';

/// {@template change_notifier_kit.view_state}
/// A sealed class representing the different states of a view.
///
/// [ViewState] provides a common type for representing the lifecycle of
/// view-related data, including initial, loading, data, empty, and error
/// states.
///
/// Use the concrete state classes such as [InitialState], [LoadingState],
/// [DataState], [EmptyState], and [ErrorState] to represent the current state.
///
/// Messages carried by [LoadingState] and [EmptyState], along with
/// [ErrorInfo.message] in [ErrorState], are stored as provided. This class
/// does not localize them. ChangeNotifierKit's view-state widgets resolve these
/// messages for display using the configured
/// `ViewStateWidgetsProvider.messageResolver`.
/// {@endtemplate}
sealed class ViewState<T> {
  /// {@macro change_notifier_kit.view_state}
  const ViewState();

  /// Executes the callback corresponding to the current state.
  ///
  /// All state callbacks are required, so every possible state must be handled.
  ///
  /// Use [when] when you want to provide behavior for every state.
  ///
  /// ### Example
  ///
  /// ```dart
  /// final text = state.when(
  ///   initialState: () => 'Initial',
  ///   loadingState: (message, progress) => 'Loading',
  ///   dataState: (data) => 'Data: $data',
  ///   emptyState: (message, onRefresh) => 'No data',
  ///   errorState: (errorInfo, error, stackTrace, onRetry) =>
  ///       errorInfo.message,
  /// );
  /// ```
  R when<R extends Object?>({
    required InitialStateCallback<R> initialState,
    required LoadingStateCallback<R> loadingState,
    required DataStateCallback<T, R> dataState,
    required EmptyStateCallback<R> emptyState,
    required ErrorStateCallback<R> errorState,
  }) {
    final ViewState<T> state = this;
    return switch (state) {
      InitialState<T>() => initialState(),
      LoadingState<T>() => loadingState(state.message, state.progress),
      DataState<T>() => dataState(state.data),
      EmptyState<T>() => emptyState(state.message, state.onRefresh),
      ErrorState<T>() => errorState(
        state.errorInfo,
        state.error,
        state.stackTrace,
        state.onRetry,
      ),
    };
  }

  /// Executes the callback corresponding to the current state.
  ///
  /// Only the callbacks you provide are invoked. If the current state does
  /// not have a matching callback, [orElse] is invoked instead.
  ///
  /// Use [maybeWhen] when you want to handle only specific states and provide
  /// your own fallback behavior for all other states.
  ///
  /// ### Example
  ///
  /// ```dart
  /// state.maybeWhen(
  ///   errorState: (errorInfo, error, stackTrace, onRetry) {
  ///     showError(errorInfo.message);
  ///   },
  ///   orElse: () {
  ///     showContent();
  ///   },
  /// );
  /// ```
  R maybeWhen<R extends Object?>({
    required R Function() orElse,
    InitialStateCallback<R>? initialState,
    LoadingStateCallback<R>? loadingState,
    DataStateCallback<T, R>? dataState,
    EmptyStateCallback<R>? emptyState,
    ErrorStateCallback<R>? errorState,
  }) {
    final ViewState<T> state = this;
    return switch (state) {
      InitialState<T>() => initialState == null ? orElse() : initialState(),
      LoadingState<T>() =>
        loadingState == null
            ? orElse()
            : loadingState(state.message, state.progress),
      DataState<T>() => dataState == null ? orElse() : dataState(state.data),
      EmptyState<T>() =>
        emptyState == null
            ? orElse()
            : emptyState(state.message, state.onRefresh),
      ErrorState<T>() =>
        errorState == null
            ? orElse()
            : errorState(
                state.errorInfo,
                state.error,
                state.stackTrace,
                state.onRetry,
              ),
    };
  }

  /// Executes the callback corresponding to the current state.
  ///
  /// Only the callbacks you provide are invoked. If the current state does
  /// not have a matching callback, this method returns `null`.
  ///
  /// Use [whenOrNull] when you want to handle only specific states and do not
  /// need custom fallback behavior for the remaining states.
  ///
  /// ### Example
  ///
  /// ```dart
  /// state.whenOrNull(
  ///   errorState: (errorInfo, error, stackTrace, onRetry) {
  ///     showError(errorInfo.message);
  ///   },
  /// );
  /// ```
  ///
  /// In this example, `errorState` is invoked only for [ErrorState].
  /// For all other states, `whenOrNull` returns `null`.
  R? whenOrNull<R extends Object?>({
    InitialStateCallback<R>? initialState,
    LoadingStateCallback<R>? loadingState,
    DataStateCallback<T, R>? dataState,
    EmptyStateCallback<R>? emptyState,
    ErrorStateCallback<R>? errorState,
  }) {
    final ViewState<T> state = this;
    return switch (state) {
      InitialState<T>() => initialState?.call(),
      LoadingState<T>() => loadingState?.call(state.message, state.progress),
      DataState<T>() => dataState?.call(state.data),
      EmptyState<T>() => emptyState?.call(state.message, state.onRefresh),
      ErrorState<T>() => errorState?.call(
        state.errorInfo,
        state.error,
        state.stackTrace,
        state.onRetry,
      ),
    };
  }

  /// Maps the current state to a corresponding callback.
  ///
  /// All state callbacks are required, so every possible state must be handled.
  ///
  /// The callbacks receive the complete state object rather than individual
  /// state values.
  ///
  /// Use [map] when you prefer to work with the complete state object.
  ///
  /// ### Example
  ///
  /// ```dart
  /// final text = state.map(
  ///   initialState: (_) => 'Initial',
  ///   loadingState: (state) => 'Loading: ${state.message}',
  ///   dataState: (state) => 'Data: ${state.data}',
  ///   emptyState: (state) => 'No data',
  ///   errorState: (state) => 'Error: ${state.errorInfo.message}',
  /// );
  /// ```
  R map<R extends Object?>({
    required InitialStateMapper<R, T> initialState,
    required LoadingStateMapper<R, T> loadingState,
    required DataStateMapper<R, T> dataState,
    required EmptyStateMapper<R, T> emptyState,
    required ErrorStateMapper<R, T> errorState,
  }) {
    final ViewState<T> state = this;
    return switch (state) {
      InitialState<T>() => initialState(state),
      LoadingState<T>() => loadingState(state),
      DataState<T>() => dataState(state),
      EmptyState<T>() => emptyState(state),
      ErrorState<T>() => errorState(state),
    };
  }

  /// Maps the current state to a corresponding callback.
  ///
  /// Only the callbacks you provide are invoked. If the current state does
  /// not have a matching callback, [orElse] is invoked instead.
  ///
  /// The callbacks receive the complete state object rather than individual
  /// state values.
  ///
  /// Use [maybeMap] to handle only specific states while providing a fallback
  /// through [orElse].
  ///
  /// ### Example
  ///
  /// ```dart
  /// final widget = state.maybeMap(
  ///   dataState: (state) => Text('Data: ${state.data}'),
  ///   errorState: (state) => Text(state.errorInfo.message),
  ///   orElse: () => const CircularProgressIndicator(),
  /// );
  /// ```
  R maybeMap<R extends Object?>({
    required R Function() orElse,
    InitialStateMapper<R, T>? initialState,
    LoadingStateMapper<R, T>? loadingState,
    DataStateMapper<R, T>? dataState,
    EmptyStateMapper<R, T>? emptyState,
    ErrorStateMapper<R, T>? errorState,
  }) {
    final ViewState<T> state = this;
    return switch (state) {
      InitialState<T>() =>
        initialState == null ? orElse() : initialState(state),
      LoadingState<T>() =>
        loadingState == null ? orElse() : loadingState(state),
      DataState<T>() => dataState == null ? orElse() : dataState(state),
      EmptyState<T>() => emptyState == null ? orElse() : emptyState(state),
      ErrorState<T>() => errorState == null ? orElse() : errorState(state),
    };
  }

  /// Maps the current state to a corresponding callback.
  ///
  /// Only the callbacks you provide are invoked. If the current state does
  /// not have a matching callback, this method returns `null`.
  ///
  /// The callbacks receive the complete state object rather than individual
  /// state values.
  ///
  /// Use [mapOrNull] to handle only specific states without providing a
  /// fallback.
  ///
  /// ### Example
  ///
  /// ```dart
  /// state.mapOrNull(
  ///   errorState: (state) => state.errorInfo.message,
  /// );
  /// ```
  ///
  /// In this example, the callback is invoked only for [ErrorState].
  /// For all other states, `mapOrNull` returns `null`.
  R? mapOrNull<R extends Object?>({
    InitialStateMapper<R, T>? initialState,
    LoadingStateMapper<R, T>? loadingState,
    DataStateMapper<R, T>? dataState,
    EmptyStateMapper<R, T>? emptyState,
    ErrorStateMapper<R, T>? errorState,
  }) {
    final ViewState<T> state = this;
    return switch (state) {
      InitialState<T>() => initialState?.call(state),
      LoadingState<T>() => loadingState?.call(state),
      DataState<T>() => dataState?.call(state),
      EmptyState<T>() => emptyState?.call(state),
      ErrorState<T>() => errorState?.call(state),
    };
  }

  /// Whether this view is in the initial state.
  bool get isInitial => this is InitialState<T>;

  /// Whether this view is currently loading.
  bool get isLoading => this is LoadingState<T>;

  /// Whether this view contains data.
  bool get isData => this is DataState<T>;

  /// Whether this view is empty.
  bool get isEmpty => this is EmptyState<T>;

  /// Whether this view represents an error.
  bool get isError => this is ErrorState<T>;

  /// Returns the data when the current state is a [DataState], otherwise `null`.
  ///
  /// This is useful when the current state may not contain data.
  ///
  /// ```dart
  /// final value = state.dataOrNull;
  /// if (value != null) {
  ///   // Use value.
  /// }
  /// ```
  T? get dataOrNull {
    final state = this;
    if (state is DataState<T>) {
      return state.data;
    }
    return null;
  }

  /// Returns the data when the current state is a [DataState].
  ///
  /// Throws a [StateError] when the current state does not contain data.
  ///
  /// Use [dataOrNull] when the state may be [InitialState], [LoadingState],
  /// [EmptyState], or [ErrorState].
  ///
  /// ```dart
  /// final value = state.data;
  /// ```
  T get data {
    throw StateError(
      'Data is only available when the current state is a DataState. '
      'Current state: $runtimeType.',
    );
  }
}

/// {@template change_notifier_kit.view_state.initial_state}
/// Represents the initial state of a view.
/// {@endtemplate}
class InitialState<T> extends ViewState<T> {
  /// {@macro change_notifier_kit.view_state.initial_state}
  const InitialState();

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is InitialState<T> && runtimeType == other.runtimeType;

  @override
  int get hashCode => runtimeType.hashCode;
}

/// {@template change_notifier_kit.view_state.loading_state}
/// Represents the loading state of a view.
///
/// [message] optionally describes the current loading operation. It may be
/// literal text or a localization key. ChangeNotifierKit's view-state widgets
/// resolve the message for display using the configured
/// `ViewStateWidgetsProvider.messageResolver`.
///
/// [progress] optionally indicates the loading progress.
/// {@endtemplate}
class LoadingState<T> extends ViewState<T> {
  final String? message;
  final double? progress;

  /// {@macro change_notifier_kit.view_state.loading_state}
  const LoadingState([this.message, this.progress]);

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is LoadingState<T> &&
        runtimeType == other.runtimeType &&
        other.message == message &&
        other.progress == progress;
  }

  @override
  int get hashCode => Object.hash(runtimeType, message, progress);

  @override
  String toString() =>
      'LoadingState { message: $message, progress: $progress }';
}

/// {@template change_notifier_kit.view_state.empty_state}
/// Represents the empty state of a view.
///
/// [EmptyState.message] optionally describes why no data is available. It may be
/// literal text or a localization key. ChangeNotifierKit's view-state widgets
/// resolve the message for display using the configured
/// `ViewStateWidgetsProvider.messageResolver`.
///
/// [EmptyState.onRefresh] optionally provides a callback to refresh the operation
/// that produced this empty state. When omitted, view-state widgets can
/// fall back to the associated asynchronous notifier's `refresh` method
/// when available.
/// {@endtemplate}

class EmptyState<T> extends ViewState<T> {
  /// An optional message describing why no data is available.
  final String? message;

  /// Called to refresh the operation that produced this empty state.
  ///
  /// When `null`, view-state widgets can fall back to the associated
  /// asynchronous notifier's `refresh` method when available.
  final VoidCallback? onRefresh;

  /// {@macro change_notifier_kit.view_state.empty_state}
  const EmptyState([this.message, this.onRefresh]);

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is EmptyState<T> &&
        runtimeType == other.runtimeType &&
        other.message == message &&
        other.onRefresh == onRefresh;
  }

  @override
  int get hashCode => Object.hash(runtimeType, message, onRefresh);

  @override
  String toString() =>
      'EmptyState { message: $message, '
      'onRefresh: ${onRefresh != null} }';
}

/// {@template change_notifier_kit.view_state.data_state}
/// Represents the data state of a view.
///
/// [data] contains the data produced by the operation.
/// {@endtemplate}
class DataState<T> extends ViewState<T> {
  /// {@macro change_notifier_kit.view_state.data_state}
  const DataState(this.data);

  @override
  final T data;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is DataState<T> &&
          runtimeType == other.runtimeType &&
          data == other.data;

  @override
  int get hashCode => Object.hash(runtimeType, data);

  @override
  String toString() => 'DataState { data: $data }';
}

/// {@template change_notifier_kit.view_state.error_state}
/// Represents a failed state of a view.
///
/// [ErrorState.error] contains the original error, [ErrorState.stackTrace] contains its associated
/// stack trace, and [ErrorState.errorInfo] contains the information used to describe
/// the error.
///
/// If [ErrorState.errorInfo] is not provided, it is generated using the configured
/// `ErrorInfoMapper`. If no custom mapper is configured, the error's string
/// representation is used as the default message.
///
/// [ErrorInfo.message] may contain literal text or a localization key.
/// ChangeNotifierKit's view-state widgets resolve it for display using the
/// configured `ViewStateWidgetsProvider.messageResolver`.
///
/// [ErrorState.onRetry] optionally provides a callback to retry the failed operation.
/// When omitted, supported view-state widgets fall back to the associated
/// asynchronous notifier's `refresh` method when available.
/// {@endtemplate}
class ErrorState<T> extends ViewState<T> {
  /// {@template change_notifier_kit.error_info_field}
  /// The information describing this error.
  ///
  /// If not provided to the constructor, this value is generated using the
  /// configured [ErrorInfoMapper] through [ChangeNotifierKit.resolveErrorInfo].
  /// Explicitly supplied [ErrorInfo] is used as provided.
  /// {@endtemplate}
  final ErrorInfo errorInfo;

  /// The original error that caused this state.
  final Object error;

  /// The stack trace associated with [error].
  final StackTrace stackTrace;

  /// Called when the operation should be retried.
  final VoidCallback? onRetry;

  /// The message provided by [errorInfo].
  ///
  /// The message may be literal text or a localization key. ChangeNotifierKit's
  /// view-state widgets resolve it for display using the configured
  /// `ViewStateWidgetsProvider.messageResolver`.
  String get message => errorInfo.message;

  /// {@macro change_notifier_kit.view_state.error_state}
  ErrorState(this.error, this.stackTrace, {ErrorInfo? errorInfo, this.onRetry})
    : errorInfo =
          errorInfo ?? ChangeNotifierKit.resolveErrorInfo(error, stackTrace);

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is ErrorState<T> &&
        runtimeType == other.runtimeType &&
        other.errorInfo == errorInfo &&
        other.error == error &&
        other.stackTrace == stackTrace &&
        other.onRetry == onRetry;
  }

  @override
  int get hashCode =>
      Object.hash(runtimeType, errorInfo, error, stackTrace, onRetry);

  @override
  String toString() =>
      'ErrorState { errorInfo: $errorInfo, error: $error, '
      'stackTrace: $stackTrace, onRetry: ${onRetry != null} }';
}
