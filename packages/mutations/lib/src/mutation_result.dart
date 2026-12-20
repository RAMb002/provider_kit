part of 'mutation.dart';

/// The outcome of a single [Mutation.run] call.
///
/// Unlike [MutationState], the current state of a mutation, a
/// [MutationResult] describes what happened to one execution. Each call to
/// [Mutation.run] produces one of these outcomes:
///
/// - [MutationSucceeded] when the operation succeeded. It contains the value
///   returned by the operation.
/// - [MutationErrored] when the operation failed. It contains the original
///   error, its stack trace, and the mapped [ErrorInfo]. Operation errors are
///   returned rather than rethrown.
/// - [MutationIgnored] when the execution was rejected or invalidated before
///   its outcome was committed. It contains the [MutationIgnoreReason].
///
/// An execution is ignored when it's rejected by
/// [MutationConcurrency.ignoreIfBusy], replaced under
/// [MutationConcurrency.latestOnly], or invalidated by [Mutation.reset] or
/// [Mutation.dispose].
///
/// ### Basic usage
///
/// Use [when] to handle every outcome, for example to navigate after a
/// successful sign-in:
///
/// ```dart
/// final MutationResult<User> result = await signIn.run(
///   () => api.signIn(email),
/// );
///
/// result.when(
///   succeeded: (User user) => openHome(user),
///   errored: (ErrorInfo errorInfo, Object error, StackTrace stackTrace) =>
///       showMessage(errorInfo.message),
///   ignored: (MutationIgnoreReason reason) {
///     // No action is usually needed for an ignored execution.
///   },
/// );
/// ```
///
/// ### Handling specific outcomes
///
/// Use [maybeWhen] or [whenOrNull] to handle only some outcomes. [maybeWhen]
/// calls `orElse` for the others, while [whenOrNull] returns `null` for them.
/// Use [map], [maybeMap], and [mapOrNull] to receive the complete result
/// object instead of its values.
///
/// [MutationResult] is sealed, so a `switch` over it is exhaustive too:
///
/// ```dart
/// switch (result) {
///   case MutationSucceeded<User>(:final User data):
///     openHome(data);
///   case MutationErrored<User>(:final String message):
///     showMessage(message);
///   case MutationIgnored<User>():
///     break;
/// }
/// ```
///
/// ### Results and the mutation state
///
/// A result belongs to the execution that produced it, and doesn't follow
/// the mutation's state afterwards. This matters when executions overlap:
/// each call receives its own result, while the mutation has a single
/// current [MutationState].
///
/// Use [MutationState] to show the current state of the mutation. Use
/// [MutationResult] to handle the outcome of a specific execution, such as
/// showing a message, navigating, or deciding whether to perform another
/// operation.
///
/// Results are immutable and compare by value. They are created by [Mutation]
/// only.
///
/// See also:
///
/// - [Mutation.run], which executes an operation and returns its result.
/// - [MutationState], the current state of a mutation.
/// - [MutationIgnoreReason], why an execution was ignored.
@immutable
sealed class MutationResult<T> {
  const MutationResult._();

  /// Calls the callback that matches this result.
  ///
  /// Every outcome must be handled. Use [when] to provide a behavior for each
  /// outcome.
  ///
  /// ```dart
  /// final String text = result.when(
  ///   succeeded: (Todo todo) => 'Created ${todo.title}',
  ///   errored: (ErrorInfo errorInfo, Object error, StackTrace stackTrace) =>
  ///       errorInfo.message,
  ///   ignored: (MutationIgnoreReason reason) => 'Ignored: ${reason.name}',
  /// );
  /// ```
  R when<R>({
    required R Function(T data) succeeded,
    required R Function(
      ErrorInfo errorInfo,
      Object error,
      StackTrace stackTrace,
    )
    errored,
    required R Function(MutationIgnoreReason reason) ignored,
  }) {
    final MutationResult<T> result = this;

    return switch (result) {
      MutationSucceeded<T>() => succeeded(result.data),
      MutationErrored<T>() => errored(
        result.errorInfo,
        result.error,
        result.stackTrace,
      ),
      MutationIgnored<T>() => ignored(result.reason),
    };
  }

  /// Calls the callback that matches this result, or [orElse] when that
  /// callback isn't provided.
  ///
  /// Use [maybeWhen] to handle only some outcomes, with a fallback for the
  /// others.
  ///
  /// ```dart
  /// final String text = result.maybeWhen(
  ///   succeeded: (Todo todo) => 'Created ${todo.title}',
  ///   orElse: () => 'Not created',
  /// );
  /// ```
  R maybeWhen<R>({
    required R Function() orElse,
    R Function(T data)? succeeded,
    R Function(ErrorInfo errorInfo, Object error, StackTrace stackTrace)?
    errored,
    R Function(MutationIgnoreReason reason)? ignored,
  }) {
    final MutationResult<T> result = this;

    return switch (result) {
      MutationSucceeded<T>() =>
        succeeded != null ? succeeded(result.data) : orElse(),
      MutationErrored<T>() =>
        errored != null
            ? errored(result.errorInfo, result.error, result.stackTrace)
            : orElse(),
      MutationIgnored<T>() =>
        ignored != null ? ignored(result.reason) : orElse(),
    };
  }

  /// Calls the callback that matches this result, or returns `null` when that
  /// callback isn't provided.
  ///
  /// Use [whenOrNull] to handle only some outcomes, without a fallback for
  /// the others.
  ///
  /// ```dart
  /// final String? message = result.whenOrNull(
  ///   errored: (ErrorInfo errorInfo, Object error, StackTrace stackTrace) =>
  ///       errorInfo.message,
  /// );
  /// ```
  R? whenOrNull<R extends Object?>({
    R Function(T data)? succeeded,
    R Function(ErrorInfo errorInfo, Object error, StackTrace stackTrace)?
    errored,
    R Function(MutationIgnoreReason reason)? ignored,
  }) {
    final MutationResult<T> result = this;

    return switch (result) {
      MutationSucceeded<T>() => succeeded?.call(result.data),
      MutationErrored<T>() => errored?.call(
        result.errorInfo,
        result.error,
        result.stackTrace,
      ),
      MutationIgnored<T>() => ignored?.call(result.reason),
    };
  }

  /// Calls the callback that matches this result with the complete result
  /// object.
  ///
  /// Every outcome must be handled. Use [map] instead of [when] to work with
  /// the result object rather than its values.
  ///
  /// ```dart
  /// final String text = result.map(
  ///   succeeded: (MutationSucceeded<Todo> succeeded) => succeeded.data.title,
  ///   errored: (MutationErrored<Todo> errored) => errored.message,
  ///   ignored: (MutationIgnored<Todo> ignored) => ignored.reason.name,
  /// );
  /// ```
  R map<R>({
    required R Function(MutationSucceeded<T> succeeded) succeeded,
    required R Function(MutationErrored<T> errored) errored,
    required R Function(MutationIgnored<T> ignored) ignored,
  }) {
    final MutationResult<T> result = this;

    return switch (result) {
      MutationSucceeded<T>() => succeeded(result),
      MutationErrored<T>() => errored(result),
      MutationIgnored<T>() => ignored(result),
    };
  }

  /// Calls the callback that matches this result with the complete result
  /// object, or [orElse] when that callback isn't provided.
  ///
  /// Use [maybeMap] to handle only some outcomes, with a fallback for the
  /// others.
  ///
  /// ```dart
  /// final String text = result.maybeMap(
  ///   errored: (MutationErrored<Todo> errored) => errored.message,
  ///   orElse: () => 'No error',
  /// );
  /// ```
  R maybeMap<R>({
    required R Function() orElse,
    R Function(MutationSucceeded<T> succeeded)? succeeded,
    R Function(MutationErrored<T> errored)? errored,
    R Function(MutationIgnored<T> ignored)? ignored,
  }) {
    final MutationResult<T> result = this;

    return switch (result) {
      MutationSucceeded<T>() =>
        succeeded != null ? succeeded(result) : orElse(),
      MutationErrored<T>() => errored != null ? errored(result) : orElse(),
      MutationIgnored<T>() => ignored != null ? ignored(result) : orElse(),
    };
  }

  /// Calls the callback that matches this result with the complete result
  /// object, or returns `null` when that callback isn't provided.
  ///
  /// Use [mapOrNull] to handle only some outcomes, without a fallback for the
  /// others.
  ///
  /// ```dart
  /// final String? message = result.mapOrNull(
  ///   errored: (MutationErrored<Todo> errored) => errored.message,
  /// );
  /// ```
  R? mapOrNull<R extends Object?>({
    R Function(MutationSucceeded<T> succeeded)? succeeded,
    R Function(MutationErrored<T> errored)? errored,
    R Function(MutationIgnored<T> ignored)? ignored,
  }) {
    final MutationResult<T> result = this;

    return switch (result) {
      MutationSucceeded<T>() => succeeded?.call(result),
      MutationErrored<T>() => errored?.call(result),
      MutationIgnored<T>() => ignored?.call(result),
    };
  }

  /// Whether this is a [MutationSucceeded].
  bool get isSucceeded => this is MutationSucceeded<T>;

  /// Whether this is a [MutationErrored].
  bool get isErrored => this is MutationErrored<T>;

  /// Whether this is a [MutationIgnored].
  bool get isIgnored => this is MutationIgnored<T>;
}

/// The execution succeeded.
///
/// The value returned by the operation is available through [data].
///
/// Produced when the operation succeeds and its outcome is accepted by the
/// mutation's concurrency policy. The [MutationSuccess] state published for
/// the same execution contains the same data.
final class MutationSucceeded<T> extends MutationResult<T> {
  const MutationSucceeded._(this.data) : super._();

  /// The value returned by the operation.
  final T data;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is MutationSucceeded<T> &&
          runtimeType == other.runtimeType &&
          data == other.data;

  @override
  int get hashCode => Object.hash(runtimeType, data);

  @override
  String toString() => 'MutationSucceeded { data: $data }';
}

/// The execution failed.
///
/// The thrown [error] and its [stackTrace] are available, along with the
/// [errorInfo] mapped from them.
///
/// Unlike [MutationError], the current error state of the mutation,
/// [MutationErrored] describes the failure of one execution. The
/// [MutationError] state published for the same failure shares the same
/// [errorInfo].
final class MutationErrored<T> extends MutationResult<T> {
  const MutationErrored._(this.error, this.stackTrace, this.errorInfo)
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
      other is MutationErrored<T> &&
          runtimeType == other.runtimeType &&
          other.errorInfo == errorInfo &&
          other.error == error &&
          other.stackTrace == stackTrace;

  @override
  int get hashCode => Object.hash(runtimeType, errorInfo, error, stackTrace);

  @override
  String toString() =>
      'MutationErrored { errorInfo: $errorInfo, error: $error, '
      'stackTrace: $stackTrace }';
}

/// The execution was ignored.
///
/// An execution is ignored when:
///
/// - another execution was active under [MutationConcurrency.ignoreIfBusy];
/// - a newer execution replaced it under [MutationConcurrency.latestOnly];
/// - [Mutation.reset] was called before its outcome was committed;
/// - its mutation was disposed before its outcome was committed.
///
/// An ignored execution doesn't change the state of its mutation or call its
/// callbacks. The reason is available through [reason]. No action is usually
/// needed for an ignored execution.
final class MutationIgnored<T> extends MutationResult<T> {
  const MutationIgnored._(this.reason) : super._();

  /// Why the execution was ignored.
  final MutationIgnoreReason reason;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is MutationIgnored<T> &&
          runtimeType == other.runtimeType &&
          reason == other.reason;

  @override
  int get hashCode => Object.hash(runtimeType, reason);

  @override
  String toString() => 'MutationIgnored { reason: $reason }';
}

/// Why a mutation execution was ignored.
enum MutationIgnoreReason {
  /// Another execution was active under [MutationConcurrency.ignoreIfBusy].
  ///
  /// The operation never started.
  busy,

  /// A newer execution replaced this one under
  /// [MutationConcurrency.latestOnly].
  ///
  /// The operation keeps running, but its outcome is ignored.
  replaced,

  /// [Mutation.reset] was called before the outcome was committed.
  ///
  /// A running operation keeps running, but its outcome is ignored. A queued
  /// operation never starts.
  reset,

  /// The mutation was disposed before the outcome was committed.
  ///
  /// A running operation keeps running, but its outcome is ignored. A queued
  /// operation never starts.
  disposed,
}
