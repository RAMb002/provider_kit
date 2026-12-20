part of 'mutation.dart';

/// The current state of a [Mutation].
///
/// A mutation is in one of four states:
///
/// - [MutationIdle] when no operation has been executed, or after a reset.
/// - [MutationLoading] while an operation is executing.
/// - [MutationSuccess] when the latest operation succeeded, with its data.
/// - [MutationError] when the latest operation failed, with the error, its
///   stack trace, and the mapped [ErrorInfo].
///
/// The state is shared by everything that listens to the mutation. To handle
/// the outcome of one execution instead, use the [MutationResult] returned by
/// [Mutation.run].
///
/// ### Handling the state
///
/// Use [when] to handle every state:
///
/// ```dart
/// final String label = signIn.state.when(
///   idle: () => 'Sign in',
///   loading: () => 'Signing in...',
///   success: (User user) => 'Welcome, ${user.name}',
///   error: (ErrorInfo errorInfo, Object error, StackTrace stackTrace) =>
///       errorInfo.message,
/// );
/// ```
///
/// Use [maybeWhen] or [whenOrNull] to handle only some states. [maybeWhen]
/// calls `orElse` for the others, while [whenOrNull] returns `null` for them.
/// Use [map], [maybeMap], and [mapOrNull] to receive the complete state
/// object instead of its values.
///
/// [MutationState] is sealed, so a `switch` over it is exhaustive too:
///
/// ```dart
/// final String label = switch (signIn.state) {
///   MutationIdle<User>() => 'Sign in',
///   MutationLoading<User>() => 'Signing in...',
///   MutationSuccess<User>(:final User data) => 'Welcome, ${data.name}',
///   MutationError<User>(:final String message) => message,
/// };
/// ```
///
/// States are immutable and compare by value. They are created by [Mutation]
/// only.
///
/// See also:
///
/// - [Mutation], which publishes the state.
/// - [MutationResult], the outcome of one execution.
@immutable
sealed class MutationState<T> {
  const MutationState._();

  /// Calls the callback that matches this state.
  ///
  /// Every state must be handled. Use [when] to provide a behavior for each
  /// state.
  ///
  /// ```dart
  /// final String text = state.when(
  ///   idle: () => 'Save',
  ///   loading: () => 'Saving...',
  ///   success: (Todo todo) => 'Saved ${todo.title}',
  ///   error: (ErrorInfo errorInfo, Object error, StackTrace stackTrace) =>
  ///       errorInfo.message,
  /// );
  /// ```
  R when<R>({
    required R Function() idle,
    required R Function() loading,
    required R Function(T data) success,
    required R Function(
      ErrorInfo errorInfo,
      Object error,
      StackTrace stackTrace,
    )
    error,
  }) {
    final MutationState<T> state = this;

    return switch (state) {
      MutationIdle<T>() => idle(),
      MutationLoading<T>() => loading(),
      MutationSuccess<T>() => success(state.data),
      MutationError<T>() => error(
        state.errorInfo,
        state.error,
        state.stackTrace,
      ),
    };
  }

  /// Calls the callback that matches this state, or [orElse] when that
  /// callback isn't provided.
  ///
  /// Use [maybeWhen] to handle only some states, with a fallback for the
  /// others.
  ///
  /// ```dart
  /// final String text = state.maybeWhen(
  ///   loading: () => 'Saving...',
  ///   orElse: () => 'Save',
  /// );
  /// ```
  R maybeWhen<R>({
    required R Function() orElse,
    R Function()? idle,
    R Function()? loading,
    R Function(T data)? success,
    R Function(ErrorInfo errorInfo, Object error, StackTrace stackTrace)? error,
  }) {
    final MutationState<T> state = this;

    return switch (state) {
      MutationIdle<T>() => idle != null ? idle() : orElse(),
      MutationLoading<T>() => loading != null ? loading() : orElse(),
      MutationSuccess<T>() => success != null ? success(state.data) : orElse(),
      MutationError<T>() =>
        error != null
            ? error(state.errorInfo, state.error, state.stackTrace)
            : orElse(),
    };
  }

  /// Calls the callback that matches this state, or returns `null` when that
  /// callback isn't provided.
  ///
  /// Use [whenOrNull] to handle only some states, without a fallback for the
  /// others.
  ///
  /// ```dart
  /// final String? message = state.whenOrNull(
  ///   error: (ErrorInfo errorInfo, Object error, StackTrace stackTrace) =>
  ///       errorInfo.message,
  /// );
  /// ```
  R? whenOrNull<R extends Object?>({
    R Function()? idle,
    R Function()? loading,
    R Function(T data)? success,
    R Function(ErrorInfo errorInfo, Object error, StackTrace stackTrace)? error,
  }) {
    final MutationState<T> state = this;

    return switch (state) {
      MutationIdle<T>() => idle?.call(),
      MutationLoading<T>() => loading?.call(),
      MutationSuccess<T>() => success?.call(state.data),
      MutationError<T>() => error?.call(
        state.errorInfo,
        state.error,
        state.stackTrace,
      ),
    };
  }

  /// Calls the callback that matches this state with the complete state
  /// object.
  ///
  /// Every state must be handled. Use [map] instead of [when] to work with
  /// the state object rather than its values.
  ///
  /// ```dart
  /// final String text = state.map(
  ///   idle: (MutationIdle<Todo> idle) => 'Save',
  ///   loading: (MutationLoading<Todo> loading) => 'Saving...',
  ///   success: (MutationSuccess<Todo> success) => success.data.title,
  ///   error: (MutationError<Todo> error) => error.message,
  /// );
  /// ```
  R map<R>({
    required R Function(MutationIdle<T> idle) idle,
    required R Function(MutationLoading<T> loading) loading,
    required R Function(MutationSuccess<T> success) success,
    required R Function(MutationError<T> error) error,
  }) {
    final MutationState<T> state = this;

    return switch (state) {
      MutationIdle<T>() => idle(state),
      MutationLoading<T>() => loading(state),
      MutationSuccess<T>() => success(state),
      MutationError<T>() => error(state),
    };
  }

  /// Calls the callback that matches this state with the complete state
  /// object, or [orElse] when that callback isn't provided.
  ///
  /// Use [maybeMap] to handle only some states, with a fallback for the
  /// others.
  ///
  /// ```dart
  /// final String text = state.maybeMap(
  ///   error: (MutationError<Todo> error) => error.message,
  ///   orElse: () => 'Save',
  /// );
  /// ```
  R maybeMap<R>({
    required R Function() orElse,
    R Function(MutationIdle<T> idle)? idle,
    R Function(MutationLoading<T> loading)? loading,
    R Function(MutationSuccess<T> success)? success,
    R Function(MutationError<T> error)? error,
  }) {
    final MutationState<T> state = this;

    return switch (state) {
      MutationIdle<T>() => idle != null ? idle(state) : orElse(),
      MutationLoading<T>() => loading != null ? loading(state) : orElse(),
      MutationSuccess<T>() => success != null ? success(state) : orElse(),
      MutationError<T>() => error != null ? error(state) : orElse(),
    };
  }

  /// Calls the callback that matches this state with the complete state
  /// object, or returns `null` when that callback isn't provided.
  ///
  /// Use [mapOrNull] to handle only some states, without a fallback for the
  /// others.
  ///
  /// ```dart
  /// final String? message = state.mapOrNull(
  ///   error: (MutationError<Todo> error) => error.message,
  /// );
  /// ```
  R? mapOrNull<R extends Object?>({
    R Function(MutationIdle<T> idle)? idle,
    R Function(MutationLoading<T> loading)? loading,
    R Function(MutationSuccess<T> success)? success,
    R Function(MutationError<T> error)? error,
  }) {
    final MutationState<T> state = this;

    return switch (state) {
      MutationIdle<T>() => idle?.call(state),
      MutationLoading<T>() => loading?.call(state),
      MutationSuccess<T>() => success?.call(state),
      MutationError<T>() => error?.call(state),
    };
  }

  /// Whether this is a [MutationIdle].
  bool get isIdle => this is MutationIdle<T>;

  /// Whether this is a [MutationLoading].
  bool get isLoading => this is MutationLoading<T>;

  /// Whether this is a [MutationSuccess].
  bool get isSuccess => this is MutationSuccess<T>;

  /// Whether this is a [MutationError].
  bool get isError => this is MutationError<T>;
}

/// No operation has been executed, or the mutation was reset.
///
/// This is the initial state of every mutation.
final class MutationIdle<T> extends MutationState<T> {
  const MutationIdle._() : super._();

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is MutationIdle<T> && runtimeType == other.runtimeType;

  @override
  int get hashCode => runtimeType.hashCode;

  @override
  String toString() => 'MutationIdle';
}

/// An operation is executing.
///
/// Published each time an execution starts, including each queued execution
/// under [MutationConcurrency.queue].
final class MutationLoading<T> extends MutationState<T> {
  const MutationLoading._() : super._();

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is MutationLoading<T> && runtimeType == other.runtimeType;

  @override
  int get hashCode => runtimeType.hashCode;

  @override
  String toString() => 'MutationLoading';
}

/// The latest operation succeeded.
///
/// The value returned by the operation is available through [data]. The
/// [MutationSucceeded] result of the same execution contains the same data.
final class MutationSuccess<T> extends MutationState<T> {
  const MutationSuccess._(this.data) : super._();

  /// The result of the operation.
  final T data;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is MutationSuccess<T> &&
          runtimeType == other.runtimeType &&
          data == other.data;

  @override
  int get hashCode => Object.hash(runtimeType, data);

  @override
  String toString() => 'MutationSuccess { data: $data }';
}

/// The latest operation failed.
///
/// The thrown [error] and its [stackTrace] are available, along with the
/// [errorInfo] mapped from them. Show [message] to the user, and use [error]
/// for logging or for handling specific errors.
///
/// The [MutationErrored] result of the same execution contains the same
/// [errorInfo].
final class MutationError<T> extends MutationState<T> {
  const MutationError._(this.error, this.stackTrace, this.errorInfo)
    : super._();

  /// The information describing [error].
  ///
  /// Created by the [ErrorInfoMapper] configured through
  /// [configureMutations], or from the error's string representation by
  /// default.
  final ErrorInfo errorInfo;

  /// The error thrown by the operation.
  final Object error;

  /// The stack trace associated with [error].
  final StackTrace stackTrace;

  /// The message of [errorInfo].
  String get message => errorInfo.message;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is MutationError<T> &&
          runtimeType == other.runtimeType &&
          other.errorInfo == errorInfo &&
          other.error == error &&
          other.stackTrace == stackTrace;

  @override
  int get hashCode => Object.hash(runtimeType, errorInfo, error, stackTrace);

  @override
  String toString() =>
      'MutationError { errorInfo: $errorInfo, error: $error, '
      'stackTrace: $stackTrace }';
}
