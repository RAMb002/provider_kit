import 'package:async_state/src/state/async_state.dart';
import 'package:state_core/state_core.dart';

/// {@template async_state.initial_state_callback}
/// A callback invoked for the [AsyncInitial] state.
/// {@endtemplate}
typedef InitialStateCallback<R> = R Function();

/// {@template async_state.loading_state_callback}
/// A callback invoked for the [AsyncLoading] state.
///
/// [message] is the optional loading message.
/// [progress] is the optional loading progress value.
/// {@endtemplate}
typedef LoadingStateCallback<R> = R Function(String? message, double? progress);

/// {@template async_state.data_state_callback}
/// A callback invoked for the [AsyncData] state.
///
/// [data] is the data contained in the state.
/// {@endtemplate}
typedef DataStateCallback<T, R> = R Function(T data);

/// Retries the work that failed.
///
/// Used by [AsyncError.onRetry].
typedef RetryCallback = void Function();

/// {@template async_state.error_state_callback}
/// A callback invoked for the [AsyncError] state.
///
/// [errorInfo] contains mapped information about the error.
/// [error] is the original error.
/// [stackTrace] is the stack trace associated with the error.
/// [onRetry] is the optional retry callback.
/// {@endtemplate}
typedef ErrorStateCallback<R> = R Function(
  ErrorInfo errorInfo,
  Object error,
  StackTrace stackTrace,
  RetryCallback? onRetry,
);

/// {@template async_state.initial_state_mapper}
/// A callback that maps an [AsyncInitial] to a value of type [R].
///
/// The [initialState] parameter contains the complete [AsyncInitial] object.
/// {@endtemplate}
typedef InitialStateMapper<R, T> = R Function(AsyncInitial<T> initialState);

/// {@template async_state.loading_state_mapper}
/// A callback that maps an [AsyncLoading] to a value of type [R].
///
/// The [loadingState] parameter contains the complete [AsyncLoading] object.
/// {@endtemplate}
typedef LoadingStateMapper<R, T> = R Function(AsyncLoading<T> loadingState);

/// {@template async_state.data_state_mapper}
/// A callback that maps an [AsyncData] to a value of type [R].
///
/// The [dataState] parameter contains the complete [AsyncData] object.
/// {@endtemplate}
typedef DataStateMapper<R, T> = R Function(AsyncData<T> dataState);

/// {@template async_state.error_state_mapper}
/// A callback that maps an [AsyncError] to a value of type [R].
///
/// The [errorState] parameter contains the complete [AsyncError] object.
/// {@endtemplate}
typedef ErrorStateMapper<R, T> = R Function(AsyncError<T> errorState);
