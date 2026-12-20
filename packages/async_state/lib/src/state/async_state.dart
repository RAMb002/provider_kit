import 'package:async_state/src/state/async_state_callbacks.dart';
import 'package:async_state/src/state/async_state_configuration.dart';
import 'package:async_state/src/state/internal/combine_async_states.dart';
import 'package:state_core/state_core.dart';

/// {@template async_state.async_state}
/// The state of an asynchronous resource.
///
/// An [AsyncState] is always exactly one of:
///
/// - [AsyncInitial]: no work has been requested yet.
/// - [AsyncLoading]: work is in progress and no usable data is shown.
/// - [AsyncData]: the latest successful value.
/// - [AsyncError]: the latest failure, when no usable data is shown.
///
/// An empty collection is a successful result and is represented as
/// [AsyncData], for example `AsyncData<List<Item>>([])`.
///
/// States are immutable and compare by value.
///
/// Messages carried by [AsyncLoading], along with [ErrorInfo.message] in
/// [AsyncError], are stored as provided. They may be literal text or
/// application-defined localization keys; this package does not interpret,
/// localize or resolve them.
///
/// Handle a state with an exhaustive `switch`, or with [when], [map] and
/// their partial variants:
///
/// ```dart
/// final String text = switch (state) {
///   AsyncInitial() => 'Initial',
///   AsyncLoading() => 'Loading',
///   AsyncData(:final List<Product> data) => '${data.length} products',
///   AsyncError(:final ErrorInfo errorInfo) => errorInfo.message,
/// };
/// ```
/// {@endtemplate}
sealed class AsyncState<T> {
  /// {@macro async_state.async_state}
  const AsyncState();

  /// Executes the callback corresponding to the current state.
  ///
  /// All state callbacks are required, so every possible state must be
  /// handled.
  ///
  /// Use [when] when you want to provide behavior for every state.
  ///
  /// ### Example
  ///
  /// ```dart
  /// final String text = state.when(
  ///   initialState: () => 'Initial',
  ///   loadingState: (message, progress) => 'Loading',
  ///   dataState: (data) => 'Data: $data',
  ///   errorState: (errorInfo, error, stackTrace, onRetry) =>
  ///       errorInfo.message,
  /// );
  /// ```
  R when<R extends Object?>({
    required InitialStateCallback<R> initialState,
    required LoadingStateCallback<R> loadingState,
    required DataStateCallback<T, R> dataState,
    required ErrorStateCallback<R> errorState,
  }) {
    final AsyncState<T> state = this;
    return switch (state) {
      AsyncInitial<T>() => initialState(),
      AsyncLoading<T>() => loadingState(state.message, state.progress),
      AsyncData<T>() => dataState(state.data),
      AsyncError<T>() => errorState(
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
    ErrorStateCallback<R>? errorState,
  }) {
    final AsyncState<T> state = this;
    return switch (state) {
      AsyncInitial<T>() => initialState == null ? orElse() : initialState(),
      AsyncLoading<T>() =>
        loadingState == null
            ? orElse()
            : loadingState(state.message, state.progress),
      AsyncData<T>() => dataState == null ? orElse() : dataState(state.data),
      AsyncError<T>() =>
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
  /// In this example, `errorState` is invoked only for [AsyncError].
  /// For all other states, `whenOrNull` returns `null`.
  R? whenOrNull<R extends Object?>({
    InitialStateCallback<R>? initialState,
    LoadingStateCallback<R>? loadingState,
    DataStateCallback<T, R>? dataState,
    ErrorStateCallback<R>? errorState,
  }) {
    final AsyncState<T> state = this;
    return switch (state) {
      AsyncInitial<T>() => initialState?.call(),
      AsyncLoading<T>() => loadingState?.call(state.message, state.progress),
      AsyncData<T>() => dataState?.call(state.data),
      AsyncError<T>() => errorState?.call(
        state.errorInfo,
        state.error,
        state.stackTrace,
        state.onRetry,
      ),
    };
  }

  /// Maps the current state to a corresponding callback.
  ///
  /// All state callbacks are required, so every possible state must be
  /// handled.
  ///
  /// The callbacks receive the complete state object rather than individual
  /// state values.
  ///
  /// Use [map] when you prefer to work with the complete state object.
  ///
  /// ### Example
  ///
  /// ```dart
  /// final String text = state.map(
  ///   initialState: (_) => 'Initial',
  ///   loadingState: (state) => 'Loading: ${state.message}',
  ///   dataState: (state) => 'Data: ${state.data}',
  ///   errorState: (state) => 'Error: ${state.errorInfo.message}',
  /// );
  /// ```
  R map<R extends Object?>({
    required InitialStateMapper<R, T> initialState,
    required LoadingStateMapper<R, T> loadingState,
    required DataStateMapper<R, T> dataState,
    required ErrorStateMapper<R, T> errorState,
  }) {
    final AsyncState<T> state = this;
    return switch (state) {
      AsyncInitial<T>() => initialState(state),
      AsyncLoading<T>() => loadingState(state),
      AsyncData<T>() => dataState(state),
      AsyncError<T>() => errorState(state),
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
  /// final String text = state.maybeMap(
  ///   dataState: (state) => 'Data: ${state.data}',
  ///   errorState: (state) => state.errorInfo.message,
  ///   orElse: () => 'Please wait',
  /// );
  /// ```
  R maybeMap<R extends Object?>({
    required R Function() orElse,
    InitialStateMapper<R, T>? initialState,
    LoadingStateMapper<R, T>? loadingState,
    DataStateMapper<R, T>? dataState,
    ErrorStateMapper<R, T>? errorState,
  }) {
    final AsyncState<T> state = this;
    return switch (state) {
      AsyncInitial<T>() =>
        initialState == null ? orElse() : initialState(state),
      AsyncLoading<T>() =>
        loadingState == null ? orElse() : loadingState(state),
      AsyncData<T>() => dataState == null ? orElse() : dataState(state),
      AsyncError<T>() => errorState == null ? orElse() : errorState(state),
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
  /// In this example, the callback is invoked only for [AsyncError].
  /// For all other states, `mapOrNull` returns `null`.
  R? mapOrNull<R extends Object?>({
    InitialStateMapper<R, T>? initialState,
    LoadingStateMapper<R, T>? loadingState,
    DataStateMapper<R, T>? dataState,
    ErrorStateMapper<R, T>? errorState,
  }) {
    final AsyncState<T> state = this;
    return switch (state) {
      AsyncInitial<T>() => initialState?.call(state),
      AsyncLoading<T>() => loadingState?.call(state),
      AsyncData<T>() => dataState?.call(state),
      AsyncError<T>() => errorState?.call(state),
    };
  }

  /// Whether this is the initial state, [AsyncInitial].
  bool get isInitial => this is AsyncInitial<T>;

  /// Whether work is in progress, [AsyncLoading].
  bool get isLoading => this is AsyncLoading<T>;

  /// Whether this state contains data, [AsyncData].
  bool get isData => this is AsyncData<T>;

  /// Whether this state represents an error, [AsyncError].
  bool get isError => this is AsyncError<T>;

  /// Returns the data when the current state is an [AsyncData], otherwise
  /// `null`.
  ///
  /// This is useful when the current state may not contain data.
  ///
  /// ```dart
  /// final List<Product>? products = state.dataOrNull;
  /// if (products != null) {
  ///   // Use products.
  /// }
  /// ```
  ///
  /// When [T] is nullable, `null` is also returned for an [AsyncData] holding
  /// `null`. Use [isData] to tell the two apart.
  T? get dataOrNull => switch (this) {
    AsyncData<T>(:final T data) => data,
    _ => null,
  };

  /// Returns the data when the current state is an [AsyncData].
  ///
  /// Throws a [StateError] when the current state does not contain data.
  ///
  /// Use [dataOrNull] when the state may be [AsyncInitial], [AsyncLoading] or
  /// [AsyncError].
  ///
  /// ```dart
  /// final List<Product> products = state.data;
  /// ```
  T get data {
    throw StateError(
      'Data is only available when the current state is an AsyncData. '
      'Current state: $runtimeType.',
    );
  }

  /// Transforms the data of this state with [transform], and keeps every other
  /// state as it is.
  ///
  /// Use it to derive a state from another one, such as a filtered or sorted
  /// list, without storing a second copy:
  ///
  /// ```dart
  /// final AsyncState<List<Product>> inStock = productsState.mapData(
  ///   (List<Product> products) =>
  ///       products.where((Product product) => product.inStock).toList(),
  /// );
  /// ```
  ///
  /// The derived state is:
  ///
  /// - [AsyncInitial] when this state is initial.
  /// - [AsyncLoading] with the same message and progress when this state is
  ///   loading.
  /// - [AsyncError] with the same error, error information, and
  ///   [AsyncError.onRetry] when this state is an error.
  /// - [AsyncData] with the value returned by [transform] when this state has
  ///   data.
  ///
  /// [transform] is called only when this state has data. If it throws, the
  /// derived state is an [AsyncError] with that error and no
  /// [AsyncError.onRetry]. Its error information comes from the mapper
  /// configured through [configureAsyncState].
  ///
  /// This state is not changed, and nothing is stored. Map again whenever
  /// this state changes, for example in a getter.
  ///
  /// Mapping equal states gives equal results, provided [transform] returns
  /// equal values. A transform that builds a new list each time gives results
  /// that never compare equal, because lists compare by identity.
  ///
  /// Unlike [map], which turns the state into any value, [mapData] transforms
  /// only the data and returns another [AsyncState].
  AsyncState<R> mapData<R>(R Function(T data) transform) {
    // A single state follows the same rules as combining states.
    final List<AsyncState<T>> states = <AsyncState<T>>[this];

    return combineAsyncStates<R>(states, () => transform(data));
  }
}

/// {@template async_state.async_initial}
/// Represents the initial state, before any work has been requested.
///
/// Owners that start their task later, with `startInitialBuild: false`,
/// typically begin in this state.
/// {@endtemplate}
final class AsyncInitial<T> extends AsyncState<T> {
  /// {@macro async_state.async_initial}
  const AsyncInitial();

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is AsyncInitial<T> && runtimeType == other.runtimeType;

  @override
  int get hashCode => runtimeType.hashCode;

  @override
  String toString() => 'AsyncInitial';
}

/// {@template async_state.async_loading}
/// Represents work in progress while no usable data is shown.
///
/// [message] optionally describes the operation. It may be literal text or an
/// application-defined localization key; this package does not interpret it.
///
/// [progress] optionally indicates the progress of the operation.
/// {@endtemplate}
final class AsyncLoading<T> extends AsyncState<T> {
  /// {@macro async_state.async_loading}
  const AsyncLoading([this.message, this.progress]);

  /// An optional description of the operation in progress.
  ///
  /// It may be literal text or an application-defined localization key.
  final String? message;

  /// An optional progress value of the operation in progress.
  ///
  /// This package does not restrict its range; a fraction between `0.0` and
  /// `1.0` is the common convention.
  final double? progress;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is AsyncLoading<T> &&
          runtimeType == other.runtimeType &&
          other.message == message &&
          other.progress == progress;

  @override
  int get hashCode => Object.hash(runtimeType, message, progress);

  @override
  String toString() =>
      'AsyncLoading { message: $message, progress: $progress }';
}

/// {@template async_state.async_data}
/// Represents the latest successful value.
///
/// [data] contains the data produced by the operation. Empty collections are
/// valid data: `AsyncData<List<Item>>([])`.
/// {@endtemplate}
final class AsyncData<T> extends AsyncState<T> {
  /// {@macro async_state.async_data}
  const AsyncData(this.data);

  /// The data produced by the operation.
  @override
  final T data;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is AsyncData<T> &&
          runtimeType == other.runtimeType &&
          other.data == data;

  @override
  int get hashCode => Object.hash(runtimeType, data);

  @override
  String toString() => 'AsyncData { data: $data }';
}

/// {@template async_state.async_error}
/// Represents the latest failure, when no usable data is shown.
///
/// [AsyncError.error] contains the original error, [AsyncError.stackTrace]
/// contains its associated stack trace, and [AsyncError.errorInfo] contains
/// the information used to describe the error.
///
/// If [AsyncError.errorInfo] is not provided, it is generated using the
/// [ErrorInfoMapper] configured through [configureAsyncState]. If no custom
/// mapper is configured, the error's string representation is used as the
/// default message.
///
/// [ErrorInfo.message] may contain literal text or an application-defined
/// localization key. This package does not interpret or resolve it.
///
/// [AsyncError.onRetry] optionally provides a callback to retry the failed
/// operation. Error states published by tasks retry through the task's
/// `refresh`.
/// {@endtemplate}
final class AsyncError<T> extends AsyncState<T> {
  /// {@macro async_state.async_error}
  AsyncError(this.error, this.stackTrace, {ErrorInfo? errorInfo, this.onRetry})
    : errorInfo = errorInfo ?? resolveAsyncErrorInfo(error, stackTrace);

  /// The original error that caused this state.
  final Object error;

  /// The stack trace associated with [error].
  final StackTrace stackTrace;

  /// The information describing this error.
  ///
  /// If not provided to the constructor, this value is generated using the
  /// [ErrorInfoMapper] configured through [configureAsyncState]. Explicitly
  /// supplied [ErrorInfo] is used as provided.
  final ErrorInfo errorInfo;

  /// Called when the failed operation should be retried, when available.
  ///
  /// Error states published by tasks retry through the task's `refresh`.
  final RetryCallback? onRetry;

  /// The message provided by [errorInfo].
  ///
  /// The message may be literal text or an application-defined localization
  /// key. This package does not interpret or resolve it.
  String get message => errorInfo.message;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is AsyncError<T> &&
          runtimeType == other.runtimeType &&
          other.errorInfo == errorInfo &&
          other.error == error &&
          other.stackTrace == stackTrace &&
          other.onRetry == onRetry;

  @override
  int get hashCode =>
      Object.hash(runtimeType, errorInfo, error, stackTrace, onRetry);

  @override
  String toString() =>
      'AsyncError { errorInfo: $errorInfo, error: $error, '
      'stackTrace: $stackTrace, onRetry: ${onRetry != null} }';
}
