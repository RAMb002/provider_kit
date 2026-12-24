import 'dart:async';
import 'dart:collection';

import 'package:meta/meta.dart';
import 'package:state_core/state_core.dart';

import 'package:mutations/src/internal/mutation_execution.dart';
import 'package:mutations/src/internal/mutation_scheduler.dart';
import 'package:mutations/src/internal/observer_reporter.dart';
import 'package:mutations/src/internal/outdated_signal.dart';
import 'package:mutations/src/internal/source_notifier.dart';
import 'package:mutations/src/mutation_callbacks.dart';
import 'package:mutations/src/mutations_configuration.dart';

part 'mutation_concurrency.dart';
part 'mutation_group.dart';
part 'mutation_result.dart';
part 'mutation_state.dart';

/// Manages the state of an asynchronous operation that changes data.
///
/// A [Mutation] is useful for operations such as:
///
/// - Creating, updating, or deleting data.
/// - Signing in or signing out.
/// - Submitting a form.
/// - Sending a message.
/// - Uploading a file.
/// - Performing an action in response to a user interaction.
///
/// A mutation moves through the following states:
///
/// ```text
///            ┌──→ Success
/// Idle → Loading
///            └──→ Error
/// ```
///
/// A [Mutation] is a [StateSource]: read its current [state], or [subscribe]
/// to react to each new [MutationState].
///
/// When an operation fails, the state becomes [MutationError], while the
/// result of that execution is [MutationErrored]. Both contain the original
/// error, its stack trace, and the mapped [ErrorInfo].
///
/// ### Basic usage
///
/// Create a mutation in the class that owns the operation, such as a
/// controller or a service, and reuse the same instance whenever the
/// operation is performed:
///
/// ```dart
/// final class AuthController {
///   final Mutation<User> signIn = Mutation<User>();
///
///   Future<MutationResult<User>> signInWith(String email) {
///     return signIn.run(() => api.signIn(email));
///   }
///
///   void dispose() => signIn.dispose();
/// }
/// ```
///
/// ### Listening to the state
///
/// [subscribe] calls a listener with each new state, until the returned
/// [StateSubscription] is cancelled:
///
/// ```dart
/// final StateSubscription subscription = auth.signIn.subscribe(
///   (MutationState<User> state) {
///     final String label = state.when(
///       idle: () => 'Sign in',
///       loading: () => 'Signing in...',
///       success: (User user) => 'Welcome, ${user.name}',
///       error: (ErrorInfo errorInfo, Object error, StackTrace stackTrace) =>
///           errorInfo.message,
///     );
///
///     print(label);
///   },
/// );
///
/// // Later, when the updates are no longer needed:
/// subscription.cancel();
/// ```
///
/// The current state isn't delivered on subscribe: read [state] for it.
///
/// ### Execution callbacks
///
/// [run] accepts optional `onSuccess` and `onError` callbacks for the outcome
/// of that execution:
///
/// ```dart
/// await auth.signIn.run(
///   () => api.signIn(email),
///   onSuccess: (User user) => session.save(user),
///   onError: (Object error, StackTrace stackTrace) => logger.error(error),
/// );
/// ```
///
/// Callbacks are called after the matching state is published, and are
/// awaited before [run] completes. They follow the mutation's concurrency
/// policy: they are called only when the execution commits its outcome.
/// Executions that are rejected, replaced, or invalidated by [reset] or
/// [dispose] don't call their callbacks. Queued executions call theirs when
/// they are processed.
///
/// ### Execution results
///
/// [run] returns a [MutationResult] describing the outcome of that specific
/// execution:
///
/// - [MutationSucceeded] contains the data returned by the operation.
/// - [MutationErrored] contains the original error, its stack trace, and the
///   mapped [ErrorInfo].
/// - [MutationIgnored] contains the [MutationIgnoreReason] the execution was
///   rejected or invalidated for.
///
/// Errors thrown by the operation are returned as [MutationErrored] rather
/// than rethrown. Errors thrown by `onSuccess` or `onError` complete the
/// returned future with that error instead, and don't change the published
/// state.
///
/// An execution is ignored when it's rejected by
/// [MutationConcurrency.ignoreIfBusy], replaced under
/// [MutationConcurrency.latestOnly], or invalidated by [reset] or [dispose].
///
/// Use the result when the caller handles the outcome of one execution, such
/// as showing a message, navigating, or deciding whether to perform another
/// operation:
///
/// ```dart
/// final MutationResult<User> result = await auth.signInWith(email);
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
/// Use [MutationState] to show the current state of the mutation. Use
/// [MutationResult] to handle the outcome of a specific execution.
///
/// ### Reusing a mutation
///
/// A [Mutation] is stateful, and is meant to be created once and reused.
/// Calling [run] doesn't create a new mutation: it updates the state of the
/// same instance, so its loading, success, and error states are seen by
/// every subscriber.
///
/// Don't create a mutation each time the operation is performed:
///
/// ```dart
/// Future<void> signInWith(String email) async {
///   final Mutation<User> signIn = Mutation<User>(); // ❌
///   await signIn.run(() => api.signIn(email));
/// }
/// ```
///
/// Each call would create a new instance with no subscribers, and nothing
/// would see its state. It would also never be disposed. Keep the mutation in
/// the object that owns the operation instead.
///
/// ### Concurrent executions
///
/// The concurrency policy decides how overlapping calls to [run] are
/// handled. The available policies are provided by [MutationConcurrency]:
///
/// - [MutationConcurrency.parallel] runs every execution concurrently.
/// - [MutationConcurrency.latestOnly] commits only the latest execution.
///   The outcomes of earlier executions are ignored.
/// - [MutationConcurrency.ignoreIfBusy] ignores new executions while another
///   one is active.
/// - [MutationConcurrency.queue] runs executions one at a time, in order.
///
/// Mutations use [MutationConcurrency.parallel] by default. Change the
/// default for every mutation through [configureMutations], or choose a
/// policy for one mutation through its constructor:
///
/// ```dart
/// final Mutation<void> submitOrder = Mutation<void>(
///   concurrency: MutationConcurrency.ignoreIfBusy,
/// );
/// ```
///
/// ### Cancelling outdated work
///
/// An execution becomes outdated when a newer one replaces it, or when
/// [reset] or [dispose] invalidates it. Its outcome is ignored, but its
/// operation runs to the end unless it's cancelled. To cancel it, pass
/// [whenOutdated] to work that can be cancelled, such as a network request:
///
/// ```dart
/// final Mutation<List<Product>> search = Mutation<List<Product>>(
///   concurrency: MutationConcurrency.latestOnly,
/// );
///
/// Future<void> onQueryChanged(String query) async {
///   await search.run(
///     () => repository.search(query, cancelled: search.whenOutdated),
///   );
/// }
/// ```
///
/// Each new query now cancels the previous request.
///
/// ### Mutations for multiple items
///
/// When the same operation needs independent state for several items, use
/// [MutationGroup]:
///
/// ```dart
/// final MutationGroup<void> deleteTodo = MutationGroup<void>();
///
/// final Mutation<void> mutation = deleteTodo(todo.id);
///
/// await mutation.run(() => api.deleteTodo(todo.id));
/// ```
///
/// Each key has its own mutation, with independent state and executions. The
/// group disposes unused mutations automatically.
///
/// ### Resetting
///
/// Call [reset] to clear the current success or error state and return the
/// mutation to [MutationIdle].
///
/// Resetting also invalidates active executions whose outcomes haven't been
/// committed, and ignores queued executions. Their outcomes are ignored, and
/// their operations can stop through [whenOutdated].
///
/// The next [run] starts right away, with every concurrency policy. A request
/// that was already sent isn't undone, so don't reset a mutation while it runs
/// an operation that must not happen twice, such as a payment.
///
/// ### Disposing
///
/// Dispose a mutation when the object that owns it is disposed:
///
/// ```dart
/// void dispose() {
///   signIn.dispose();
/// }
/// ```
///
/// Disposing stops further state updates, invalidates active executions whose
/// outcomes haven't been committed, and ignores queued executions. A
/// subscriber can dispose the mutation while it's notified: the remaining
/// subscribers are skipped.
///
/// ### Observing
///
/// Every mutation reports its creation, state changes, failed executions, and
/// disposal to the observer set through [configureMutations].
///
/// See also:
///
/// - [MutationState], the current state of a mutation.
/// - [MutationResult], the outcome of one execution.
/// - [MutationConcurrency], the available concurrency policies.
/// - [MutationGroup], for independent mutations by key.
final class Mutation<T> implements StateSource<MutationState<T>>, Disposable {
  /// Creates an idle mutation.
  ///
  /// [concurrency] decides how a [run] call is handled while another
  /// execution is active. It defaults to the policy set through
  /// [configureMutations], or [MutationConcurrency.parallel] when not
  /// configured.
  Mutation({MutationConcurrency? concurrency})
    : _scheduler = MutationScheduler<T>(
        concurrency ?? defaultMutationConcurrency,
      ) {
    _observer.reportCreate();
  }

  /// Decides when executions start.
  final MutationScheduler<T> _scheduler;

  /// Holds the state and notifies the subscriptions.
  late final SourceNotifier<MutationState<T>> _notifier =
      SourceNotifier<MutationState<T>>(
        MutationIdle<T>._(),
        onUnsubscribe: _onUsageChanged,
      );

  /// Reports the events of this mutation to the configured observer.
  late final ObserverReporter<MutationState<T>> _observer =
      ObserverReporter<MutationState<T>>(this);

  /// Detects a state change started while another one is being reported.
  final GenerationGuard _stateChanges = GenerationGuard();

  /// Identifies the [OutdatedSignal] of the execution whose action runs in
  /// the current zone, for [whenOutdated]. Only the signal is stored, so
  /// callbacks that outlive the action don't keep the execution.
  final Object _executionZoneKey = Object();

  /// The entry of the [MutationGroup] that created this mutation, if any.
  _MutationGroupEntry<T>? _groupEntry;

  @override
  MutationState<T> get state => _notifier.value;

  /// Whether the current state is [MutationIdle].
  bool get isIdle => state.isIdle;

  /// Whether the current state is [MutationLoading].
  bool get isLoading => state.isLoading;

  /// Whether the current state is [MutationSuccess].
  bool get isSuccess => state.isSuccess;

  /// Whether the current state is [MutationError].
  bool get isError => state.isError;

  /// The data of the current [MutationSuccess] state.
  ///
  /// Throws a [StateError] in any other state. Use [dataOrNull] when the
  /// state may not be a success.
  T get data {
    final MutationState<T> state = this.state;

    if (state is MutationSuccess<T>) return state.data;

    throw StateError(
      'Data is only available when the current state is a MutationSuccess. '
      'Current state: ${state.runtimeType}.',
    );
  }

  /// The data of the current [MutationSuccess] state, or `null` in any other
  /// state.
  T? get dataOrNull {
    final MutationState<T> state = this.state;

    return state is MutationSuccess<T> ? state.data : null;
  }

  /// Whether [dispose] has been called.
  bool get isDisposed => _notifier.isDisposed;

  /// Completes when the running execution becomes outdated: replaced under
  /// [MutationConcurrency.latestOnly], or invalidated by [reset] or
  /// [dispose].
  ///
  /// Pass it to work that can be cancelled, such as a network request, so
  /// that an outdated request stops instead of running to the end:
  ///
  /// ```dart
  /// await search.run(
  ///   () => repository.search(query, cancelled: search.whenOutdated),
  /// );
  /// ```
  ///
  /// An outdated execution completes with [MutationIgnored], even when the
  /// cancelled work throws, so cancelling never publishes an error.
  ///
  /// The future belongs to the execution that reads it. It never completes
  /// once that execution's outcome is committed, and it's released when the
  /// execution ends, so whatever is attached to it isn't kept afterwards,
  /// even when work started by the action outlives the execution.
  ///
  /// Only available inside the action passed to [run], including after its
  /// `await`s and in the functions it calls. Throws a [StateError] anywhere
  /// else.
  Future<void> get whenOutdated {
    final Object? outdated = Zone.current[_executionZoneKey];

    if (outdated is! OutdatedSignal) {
      throw StateError(
        '$runtimeType.whenOutdated is only available inside the action '
        'passed to run().',
      );
    }

    return outdated.future;
  }

  /// Whether this mutation has subscriptions or pending executions.
  bool get _isInUse =>
      _notifier.hasSubscribers || _scheduler.hasPendingExecutions;

  /// Calls [listener] with each new state, until the returned
  /// [StateSubscription] is cancelled or this mutation is disposed.
  ///
  /// The current state isn't delivered on subscribe; read [state] for it.
  /// Errors thrown by [listener] are reported to the current zone and don't
  /// stop the other listeners.
  ///
  /// Must not be called after [dispose].
  @override
  StateSubscription subscribe(StateSourceListener<MutationState<T>> listener) {
    assert(!isDisposed, '$runtimeType.subscribe() was called after dispose().');

    return _notifier.subscribe(listener);
  }

  /// Executes [action] and returns the [MutationResult] of this execution.
  ///
  /// ### States
  ///
  /// The mutation enters [MutationLoading] before [action] is called. When
  /// [action] succeeds, it publishes [MutationSuccess]. When [action] fails,
  /// it publishes [MutationError] and reports the error to the observer set
  /// through [configureMutations].
  ///
  /// ### Result
  ///
  /// - [MutationSucceeded] contains the data returned by [action].
  /// - [MutationErrored] contains the error, its stack trace, and the mapped
  ///   [ErrorInfo]. Errors thrown by [action] are returned, not rethrown.
  /// - [MutationIgnored] contains the reason the execution was ignored: it
  ///   was rejected by [MutationConcurrency.ignoreIfBusy], replaced under
  ///   [MutationConcurrency.latestOnly], or invalidated by [reset] or
  ///   [dispose] before its outcome was committed. An ignored execution
  ///   doesn't change the state or call its callbacks.
  ///
  /// An outcome is committed once [action] completes and the execution isn't
  /// ignored. From then on, [reset], [dispose], and newer executions no
  /// longer affect it.
  ///
  /// ### Callbacks
  ///
  /// [onSuccess] and [onError] are called after the matching state is
  /// published, and are awaited before the returned future completes. If one
  /// of them throws, the returned future completes with that error, and the
  /// published state is kept.
  ///
  /// An ignored operation runs to the end, and its side effects still happen,
  /// unless it's cancelled through [whenOutdated].
  ///
  /// ```dart
  /// final MutationResult<Todo> result = await createTodo.run(
  ///   () => api.createTodo(title),
  ///   onSuccess: (Todo todo) => todos.add(todo),
  /// );
  /// ```
  ///
  /// Must not be called after [dispose].
  Future<MutationResult<T>> run(
    MutationActionCallback<T> action, {
    MutationSuccessCallback<T>? onSuccess,
    MutationErrorCallback? onError,
  }) async {
    assert(!isDisposed, '$runtimeType.run() was called after dispose().');
    if (isDisposed) {
      // coverage:ignore-start
      return MutationIgnored<T>._(MutationIgnoreReason.disposed);
      // coverage:ignore-end
    }

    final MutationExecution<T> execution = MutationExecution<T>(
      action: action,
      onSuccess: onSuccess,
      onError: onError,
    );

    switch (_scheduler.schedule(execution)) {
      case ScheduleDecision.start:
        _startExecution(execution);
      case ScheduleDecision.wait:
        break;
      case ScheduleDecision.ignore:
        _completeIgnored(execution, MutationIgnoreReason.busy);
    }

    return execution.completer.future;
  }

  /// Returns the mutation to [MutationIdle].
  ///
  /// Active executions whose outcomes haven't been committed, and queued
  /// executions, complete with [MutationIgnored] and
  /// [MutationIgnoreReason.reset], and their [whenOutdated] completes.
  ///
  /// The next [run] starts right away, even while an operation from before the
  /// reset is still running.
  ///
  /// Must not be called after [dispose].
  void reset() {
    assert(!isDisposed, '$runtimeType.reset() was called after dispose().');

    _ignoreExecutions(MutationIgnoreReason.reset);
    _setState(MutationIdle<T>._());
  }

  /// Releases this mutation. Call it when the owner of the mutation is
  /// disposed.
  ///
  /// Active executions whose outcomes haven't been committed, and queued
  /// executions, complete with [MutationIgnored] and
  /// [MutationIgnoreReason.disposed], and their [whenOutdated] completes.
  /// Committed outcomes still complete, and their callbacks still finish.
  ///
  /// A disposed mutation doesn't publish states or call listeners anymore,
  /// and can't be used again. Calling [dispose] more than once has no effect.
  @override
  void dispose() {
    if (isDisposed) return;
    _notifier.dispose();

    final _MutationGroupEntry<T>? groupEntry = _groupEntry;
    _groupEntry = null;
    groupEntry?.onDisposed();

    _ignoreExecutions(MutationIgnoreReason.disposed);
    _observer.reportDispose();
  }

  /// Starts an execution that [_scheduler] has made active.
  void _startExecution(MutationExecution<T> execution) {
    _setState(MutationLoading<T>._());

    // Publishing the loading state can reset or dispose this mutation.
    final MutationIgnoreReason? ignoreReason = execution.ignoreReason;
    if (ignoreReason != null) {
      _completeIgnored(execution, ignoreReason);
      return;
    }

    unawaited(_execute(execution));
  }

  Future<void> _execute(MutationExecution<T> execution) async {
    final T data;

    try {
      data = await runZoned(
        execution.action,
        zoneValues: <Object?, Object?>{_executionZoneKey: execution.outdated},
      );
    } catch (error, stackTrace) {
      await _finishFailure(execution, error, stackTrace);
      return;
    }

    await _finishSuccess(execution, data);
  }

  Future<void> _finishSuccess(MutationExecution<T> execution, T data) async {
    if (!_tryCommit(execution)) return;

    try {
      _setState(MutationSuccess<T>._(data));

      if (!isDisposed) await execution.onSuccess?.call(data);
    } catch (callbackError, callbackStackTrace) {
      _completeWithError(execution, callbackError, callbackStackTrace);
      return;
    }

    _completeWithResult(execution, MutationSucceeded<T>._(data));
  }

  Future<void> _finishFailure(
    MutationExecution<T> execution,
    Object error,
    StackTrace stackTrace,
  ) async {
    if (!_tryCommit(execution)) return;

    // Resolved once, so that the state and the result share it.
    final ErrorInfo errorInfo = resolveMutationErrorInfo(error, stackTrace);

    try {
      _setState(MutationError<T>._(error, stackTrace, errorInfo));

      if (!isDisposed) {
        _observer.reportError(error, stackTrace);
        await execution.onError?.call(error, stackTrace);
      }
    } catch (callbackError, callbackStackTrace) {
      _completeWithError(execution, callbackError, callbackStackTrace);
      return;
    }

    _completeWithResult(
      execution,
      MutationErrored<T>._(error, stackTrace, errorInfo),
    );
  }

  /// Commits the outcome of [execution], or completes it as ignored when it
  /// was invalidated.
  ///
  /// Returns whether the outcome was committed.
  bool _tryCommit(MutationExecution<T> execution) {
    final MutationIgnoreReason? ignoreReason = execution.ignoreReason;
    if (ignoreReason != null) {
      _completeIgnored(execution, ignoreReason);
      return false;
    }

    execution.commit();
    return true;
  }

  /// Invalidates the active executions with [reason], and completes the
  /// queued ones as ignored.
  void _ignoreExecutions(MutationIgnoreReason reason) {
    final Queue<MutationExecution<T>> queued = _scheduler.invalidate(reason);

    for (final MutationExecution<T> execution in queued) {
      _completeIgnored(execution, reason);
    }
  }

  void _completeIgnored(
    MutationExecution<T> execution,
    MutationIgnoreReason reason,
  ) {
    execution.ignore(reason);
    _completeWithResult(execution, MutationIgnored<T>._(reason));
  }

  void _completeWithResult(
    MutationExecution<T> execution,
    MutationResult<T> result,
  ) {
    _completeExecution(execution, () => execution.completer.complete(result));
  }

  void _completeWithError(
    MutationExecution<T> execution,
    Object error,
    StackTrace stackTrace,
  ) {
    _completeExecution(
      execution,
      () => execution.completer.completeError(error, stackTrace),
    );
  }

  void _completeExecution(
    MutationExecution<T> execution,
    void Function() complete,
  ) {
    final MutationExecution<T>? next = _scheduler.complete(execution);

    // The execution can no longer become outdated. Releasing its signal
    // frees what was attached to whenOutdated, even when work started by the
    // action outlives the execution and keeps its zone.
    execution.outdated.release();

    complete();

    // Starting the next queued execution first keeps the mutation in use, so
    // that its group doesn't dispose it between two queued executions.
    if (next != null) _startExecution(next);

    _onUsageChanged();
  }

  /// Reports the change to [next] to the observer, then publishes it to the
  /// subscriptions.
  void _setState(MutationState<T> next) {
    if (isDisposed) return;

    // Started even when the state is equal, so that a pending change that
    // this one replaces is dropped.
    final int generation = _stateChanges.next();

    final MutationState<T> previous = state;
    if (previous == next) return;

    _observer.reportChange(
      StateChange<MutationState<T>>(previous: previous, next: next),
    );

    // The observer can reset or dispose this mutation, or change its state.
    if (isDisposed || !_stateChanges.isCurrent(generation)) return;

    _notifier.value = next;

    // A subscription can reset or dispose this mutation, or change its state.
    if (isDisposed || !_stateChanges.isCurrent(generation)) return;

    _onUsageChanged();
  }

  /// Lets the [MutationGroup] of this mutation check whether it's unused.
  void _onUsageChanged() => _groupEntry?.onUsageChanged();
}
