import 'dart:async';

import 'package:async_state/src/state/async_state.dart';
import 'package:async_state/src/task/internal/async_build_manager.dart';
import 'package:state_core/state_core.dart' show GenerationGuard;
import 'package:meta/meta.dart';

part 'future_task.dart';
part 'stream_task.dart';

/// {@template async_state.async_task.intro}
/// The common interface of tasks that execute asynchronous work for an
/// [AsyncState] owned by someone else.
///
/// Use [FutureTask] for asynchronous operations that produce a single
/// result, or [StreamTask] for continuous asynchronous updates.
///
/// [AsyncTask] can also be used as a type for code that works with any task,
/// such as refreshing or disposing several tasks together.
/// {@endtemplate}
///
/// ### Implementing AsyncTask
///
/// [FutureTask] and [StreamTask] provide the complete build behavior and
/// cover most needs; extend them to create reusable tasks.
///
/// Implement [AsyncTask] directly only when a type must be usable wherever
/// a task is accepted without being a [FutureTask] or [StreamTask], such as
/// a test double or an object that coordinates several tasks:
///
/// ```dart
/// final class FakeTask<T> implements AsyncTask<T> {
///   int refreshCount = 0;
///
///   @override
///   Future<void> refresh() async => refreshCount++;
///
///   // Implement the remaining members.
/// }
/// ```
///
/// Implementations are expected to follow the contract documented on each
/// member.
///
/// {@template async_state.async_task.ownership}
/// ### Ownership
///
/// A task is an executor. It never stores the state.
///
/// The owner, any object that holds the state, keeps the authoritative
/// [AsyncState] and remains its single source of truth. The task
/// reads and writes it only through the callbacks it receives:
///
/// - `getState` reads the owner's current state whenever the task needs it.
/// - `setState` publishes a new state through the owner's own publication
///   mechanism.
///
/// The task only keeps execution bookkeeping, such as build generations,
/// waiting callers and, for [StreamTask], the active subscription. Tasks are
/// not observable; listeners subscribe to the owner.
///
/// The owner is responsible for its initial state. When the task starts its
/// first build automatically, start the owner at [AsyncLoading]; otherwise
/// start it at [AsyncInitial].
///
/// The owner can also publish states itself. The next task operation reads
/// the latest state through `getState`. Within `build`, publish through
/// [publish] so that states from outdated builds are ignored.
/// {@endtemplate}
///
/// {@template async_state.async_task.constructor_options}
/// ### Constructor options
///
/// - `build`: Creates the asynchronous work for the current inputs. Required
///   unless a subclass overrides the task's `build` method instead.
/// - `getState`: Reads the owner's current state.
/// - `setState`: Publishes a new state through the owner.
/// - `onError`: Optional callback invoked with every failure of the current
///   build, including failures that preserve existing data. See
///   "Reporting errors" below.
/// - `loadingMessage`: Optional message for loading states published by this
///   task.
/// - `startInitialBuild`: Whether to start the initial build automatically.
///   Defaults to `true`. Set to `false` to control when the first build
///   starts manually.
///
/// When `startInitialBuild` is `false`, call [refresh] or [rebuild] to start
/// the initial build manually.
/// {@endtemplate}
///
/// {@template async_state.async_task.lifecycle}
/// ### Lifecycle
///
/// The initial build is scheduled in a microtask when the task is
/// constructed. This ensures that subclass construction, and the owner's own
/// construction, have completed before `build` runs.
///
/// Create the task where the state lives, for example in a constructor or in
/// a widget's `initState`, so it starts reliably:
///
/// ```dart
/// final productsTask = FutureTask<List<Product>>(
///   build: repository.fetchProducts,
///   getState: () => state,
///   setState: (next) => state = next,
/// );
///
/// await productsTask.refresh();
///
/// productsTask.dispose();
/// ```
///
/// A task assigned to a `late final` field with an initializer is created
/// only when the field is first read.
///
/// Call [dispose] when the owner is disposed.
/// {@endtemplate}
///
/// {@template async_state.async_task.state_handling}
/// ### State handling
///
/// Tasks publish loading, data, and error states according to their build
/// results and lifecycle:
///
/// - Before a build, the task publishes [AsyncLoading] unless existing data
///   can be preserved. The initial build and [refresh] preserve existing
///   [AsyncData]; the initial build also preserves an [AsyncLoading] that the
///   owner already set. A [rebuild] always publishes [AsyncLoading], because
///   existing data may no longer match the updated inputs.
/// - Successful results are represented as [AsyncData]. Empty collections are
///   successful results too, for example `AsyncData<List<Product>>([])`.
/// - When usable data is unavailable, a build failure transitions the state
///   to [AsyncError].
/// - When existing data or an existing error can be preserved, a failure is
///   reported without replacing the current state.
/// {@endtemplate}
///
/// {@template async_state.async_task.error_handling}
/// ### Error handling
///
/// Errors are handled according to the concrete task's lifecycle and whether
/// existing data can be preserved. Errors that replace the current state are
/// represented by [AsyncError], whose error information is resolved using the
/// mapper configured through [configureAsyncState]. Every failure of the
/// current build is also passed to `onError`, including failures that keep
/// the current state.
///
/// The behavior of the returned [Future] depends on the operation and the
/// concrete task. A future-based build failure can be propagated to the
/// caller, while errors emitted later by a stream cannot be propagated
/// through the [StreamTask.refresh] future.
///
/// ### Reporting errors
///
/// `onError` is for side effects only, such as logging, crash reporting, or
/// showing a message when a refresh fails while existing data stays visible.
/// It is called after the task has applied its error policy, so the owner's
/// state already reflects the failure.
///
/// - Don't change the state in `onError`; it would overwrite the policy's
///   result. To control the state a failure produces, catch the error inside
///   `build` and [publish] an [AsyncError] before rethrowing.
/// - States published through [publish] in `onError` are ignored once the
///   failing build is outdated. Publishing directly through the owner is not
///   protected.
/// - Don't call [rebuild] from `onError`; if the source keeps failing, every
///   failure starts another build.
/// - Errors thrown by `onError` are reported to the current [Zone] and don't
///   interrupt the task.
/// {@endtemplate}
///
/// {@template async_state.async_task.retry_and_refresh}
/// ### Retry and refresh behavior
///
/// Error states published by a task provide an [AsyncError.onRetry] callback.
/// It invokes [refresh] without awaiting its returned future and ignores its
/// errors. This makes it suitable for event handlers, such as retry
/// actions.
///
/// [refresh] refreshes data according to the concrete task's implementation:
///
/// - [FutureTask] reruns its build. Existing data is preserved while
///   refreshing when available. Otherwise, the task can transition to
///   [AsyncLoading] while loading.
/// - [StreamTask] restarts its stream subscription while preserving existing
///   data when available.
///
/// The returned future follows the relevant asynchronous operation. When an
/// operation is superseded, callers waiting for it follow its replacement.
/// Errors from outdated operations are ignored, while errors from the latest
/// relevant operation can be propagated to the caller.
///
/// Refreshing or rebuilding invalidates previously captured staleness checks.
/// These checks prevent outdated asynchronous work from continuing to act on
/// the current state, but do not cancel the underlying work automatically.
/// {@endtemplate}
///
/// {@template async_state.async_task.check_staleness}
/// ### Protect other asynchronous operations
///
/// States published by the task itself, and through [publish] from within
/// `build`, are already protected against outdated builds. For other
/// asynchronous work that updates the same state,
/// use [checkStaleness] to detect when a refresh, rebuild, explicit build
/// invalidation, or disposal has made the operation outdated:
///
/// ```dart
/// Future<void> loadNextPage() async {
///   final isStale = productsTask.checkStaleness();
///
///   final products = await repository.fetchNextPage();
///
///   if (isStale()) return;
///
///   state = AsyncData([...state.data, ...products]);
/// }
/// ```
///
/// Check the staleness callback after asynchronous gaps before continuing work
/// or updating state. This doesn't cancel an in-flight request; it lets you
/// stop subsequent work when the operation becomes outdated.
///
/// The staleness check becomes invalid when the task is refreshed, rebuilt,
/// explicitly invalidated, or disposed.
/// {@endtemplate}
abstract interface class AsyncTask<T> {
  /// Whether [dispose] has been called.
  bool get isDisposed;

  /// Refreshes data using the current inputs.
  ///
  /// If a rebuild is pending or a valid build is running, waits for that
  /// operation. If it becomes outdated while waiting, follows its
  /// replacement. Otherwise, starts a new refresh operation.
  ///
  /// Existing data remains available while refreshing. If the latest
  /// relevant operation fails, the returned future propagates its original
  /// error and stack trace, even when existing data is preserved.
  ///
  /// Callers may also ignore the returned future; its errors are then not
  /// reported as unhandled.
  ///
  /// Calling this method after [dispose] has no effect.
  ///
  /// Subclasses of [FutureTask] and [StreamTask] can override this method to
  /// customize refreshing, for example to show [AsyncLoading] instead of
  /// preserving existing data. Overrides must call `super.refresh()`. [AsyncError.onRetry] also goes
  /// through the override.
  ///
  /// ```dart
  /// @override
  /// Future<void> refresh() {
  ///   publish(const AsyncLoading());
  ///   return super.refresh();
  /// }
  /// ```
  Future<void> refresh();

  /// Schedules a rebuild using the latest inputs.
  ///
  /// Use this when an input that determines the task's result changes, such
  /// as a query, filter, identifier, or configuration value. Unlike
  /// [refresh], rebuilding publishes [AsyncLoading] because the previous
  /// result may no longer correspond to the latest inputs.
  ///
  /// Multiple requests made before a pending rebuild starts are coalesced
  /// into a single operation using the latest inputs.
  ///
  /// If the operation being awaited becomes outdated, the returned future
  /// follows its replacement until the latest relevant operation completes.
  ///
  /// Errors from outdated operations are ignored. If the latest relevant
  /// operation fails, the returned future propagates its original error
  /// and stack trace.
  ///
  /// Calling this method after [dispose] has no effect.
  Future<void> rebuild();

  /// Invalidates the current build without starting a replacement.
  ///
  /// Pending and running build operations become outdated. Their results,
  /// events, and state publications are ignored. Callers waiting for them
  /// complete normally.
  ///
  /// For [StreamTask], the active stream subscription is also cancelled.
  ///
  /// This method does not change the owner's state. Publish an
  /// [AsyncInitial] or another state through the owner when a state reset is
  /// required.
  ///
  /// Unlike [rebuild], this method does not schedule another build.
  void invalidate();

  /// Publishes [next] through the owner's `setState`, protected against
  /// outdated builds.
  ///
  /// Use this to publish intermediate states from within `build`, such as
  /// cached data while a fresh result loads. Inside `build`, including after
  /// `await`, the state is published only while that build is current;
  /// states from a replaced, invalidated, or disposed build are ignored.
  ///
  /// Outside `build`, the state is published directly.
  ///
  /// The task does not store [next]; it only forwards it to the owner.
  ///
  /// Calling this method after [dispose] has no effect.
  ///
  /// ```dart
  /// build: () async {
  ///   final cached = await cache.readProducts();
  ///
  ///   if (cached != null) {
  ///     productsTask.publish(AsyncData<List<Product>>(cached));
  ///   }
  ///
  ///   return repository.fetchProducts();
  /// },
  /// ```
  ///
  /// Publishing directly through the owner's own setter also works, but is
  /// not protected against outdated builds.
  void publish(AsyncState<T> next);

  /// Returns a callback that checks whether an asynchronous operation
  /// has become outdated.
  ///
  /// Capture the callback before starting work and check it after each
  /// `await`, before continuing work or updating state.
  ///
  /// A refresh, rebuild, invalidation, or disposal can invalidate the
  /// captured operation. This does not cancel in-flight asynchronous work.
  ///
  /// States published from within `build` through [publish] are already
  /// protected and do not need this check.
  ///
  /// Example:
  ///
  /// ```dart
  /// Future<void> loadNextPage() async {
  ///   final isStale = productsTask.checkStaleness();
  ///
  ///   final products = await repository.fetchNextPage();
  ///
  ///   if (isStale()) return;
  ///
  ///   state = AsyncData([...state.data, ...products]);
  /// }
  /// ```
  @useResult
  bool Function() checkStaleness();

  /// Permanently stops this task.
  ///
  /// Pending and running operations become outdated, waiting callers are
  /// released, and later results, events, and failures are ignored, so the
  /// task never publishes to an owner that has been disposed. [StreamTask]
  /// also cancels its stream subscription.
  ///
  /// Later calls to [refresh], [rebuild], and [invalidate] have no effect.
  ///
  /// Call this when the owner is disposed.
  ///
  /// Subclasses of [FutureTask] and [StreamTask] that override this method
  /// to release their own resources must call `super.dispose()`.
  void dispose();
}

/// The engine shared by [FutureTask] and [StreamTask].
///
/// It coordinates builds through an [AsyncBuildManager], applies the state
/// rules and error policy, and protects publications against outdated builds.
sealed class _AsyncTaskEngine<T> implements AsyncTask<T> {
  _AsyncTaskEngine({
    required this._getState,
    required this._setState,
    this._onError,
    this._loadingMessage,
    bool startInitialBuild = true,
  }) {
    _buildManager.bindOperationInvalidator(_stalenessGuard.invalidate);

    if (startInitialBuild) scheduleMicrotask(_activate);
  }

  final AsyncState<T> Function() _getState;
  final void Function(AsyncState<T> next) _setState;
  final void Function(Object error, StackTrace stackTrace)? _onError;
  final String? _loadingMessage;

  final AsyncBuildManager _buildManager = AsyncBuildManager();

  /// Tracks the validity of staleness checks captured outside a build.
  final GenerationGuard _stalenessGuard = GenerationGuard();

  /// A unique Zone key carrying the generation token of a running build.
  final Object _buildZoneKey = Object();

  bool _isDisposed = false;

  @override
  bool get isDisposed => _isDisposed;

  @override
  @mustCallSuper
  Future<void> refresh() {
    if (_isDisposed) return Future<void>.value();

    final operation = _buildManager.refresh(_execute);

    // Also support callers that intentionally do not await refresh.
    operation.ignore();

    return operation;
  }

  @override
  @nonVirtual
  Future<void> rebuild() {
    final operation = _buildManager.rebuild(_execute);

    // Callers may await the original future to observe its error.
    operation.ignore();

    return operation;
  }

  @override
  @nonVirtual
  void invalidate() {
    if (_isDisposed) return;

    _buildManager.invalidate();
    _releaseBuildResources();
  }

  @override
  @nonVirtual
  void publish(AsyncState<T> next) {
    if (_isDisposed || _isInOutdatedBuild()) return;

    _callOwner(() => _setState(next));
  }

  @override
  @nonVirtual
  @useResult
  bool Function() checkStaleness() {
    final generation = _stalenessGuard.currentGenerationToken;
    return () => _isDisposed || !_stalenessGuard.isCurrent(generation);
  }

  @override
  @mustCallSuper
  void dispose() {
    if (_isDisposed) return;

    _isDisposed = true;
    _buildManager.dispose();

    // Keep the existing staleness guard and invalidate it during disposal.
    _stalenessGuard.invalidate();

    _releaseBuildResources();
  }

  /// Starts the initial build unless the task was disposed first.
  void _activate() {
    if (_isDisposed) return;

    _buildManager.startInitial(_execute).ignore();
  }

  /// Implements the lifecycle specific to a Future- or Stream-based task.
  Future<void> _execute(int token, AsyncBuildReason reason);

  /// Releases resources owned by the current build when it is invalidated
  /// or the task is disposed.
  void _releaseBuildResources() {}

  /// Whether [token] still belongs to the active build generation.
  bool _isCurrent(int token) => !_isDisposed && _buildManager.isCurrent(token);

  /// Runs [body] as part of the build for [token].
  ///
  /// The token follows the body's asynchronous execution, so [publish]
  /// calls made inside it, including after `await`, are checked against
  /// this build.
  R _runInBuild<R>(int token, R Function() body) {
    return runZoned(body, zoneValues: {_buildZoneKey: token});
  }

  /// Whether the current code runs inside a build that is no longer current.
  bool _isInOutdatedBuild() {
    final token = Zone.current[_buildZoneKey];
    return token is int && !_isCurrent(token);
  }

  /// Calls owner code outside any build, so owner callbacks never inherit
  /// the generation of the originating build.
  void _callOwner(void Function() body) {
    runZoned(body, zoneValues: {_buildZoneKey: null});
  }

  /// Publishes [next] through the owner while [token] is current.
  void _publish(int token, AsyncState<T> next) {
    if (_isCurrent(token)) _callOwner(() => _setState(next));
  }

  /// Applies the default loading-state policy before executing a build.
  void _prepareBuild(int token, AsyncBuildReason reason) {
    final currentState = _getState();

    // Initial builds and refreshes preserve existing data.
    final preserveData =
        reason != AsyncBuildReason.rebuild && currentState.isData;

    // Preserve a custom loading state supplied by the owner.
    final preserveInitialLoading =
        reason == AsyncBuildReason.initial && currentState.isLoading;

    if (preserveData || preserveInitialLoading) return;

    final loadingState = AsyncLoading<T>(_loadingMessage);

    if (currentState != loadingState) _publish(token, loadingState);
  }

  /// Applies the default error policy to a failure of the build for [token].
  ///
  /// Existing data or an existing error is preserved. Without either, the
  /// failure is published as [AsyncError]. The failure is always passed to
  /// `onError`.
  void _handleFailure(int token, Object error, StackTrace stackTrace) {
    if (!_isCurrent(token)) return;

    final currentState = _getState();

    if (!currentState.isData && !currentState.isError) {
      _publish(token, AsyncError<T>(error, stackTrace, onRetry: _retry));
    }

    if (_isDisposed) return;
    _notifyError(token, error, stackTrace);
  }

  /// Applies the default error policy, then rethrows the failure so an
  /// explicitly awaited refresh or rebuild can receive it.
  void _handleBuildFailure(int token, Object error, StackTrace stackTrace) {
    _handleFailure(token, error, stackTrace);

    // The owner and onError can synchronously trigger another operation.
    if (!_isCurrent(token)) return;

    Error.throwWithStackTrace(error, stackTrace);
  }

  /// The default [AsyncError.onRetry] callback.
  ///
  /// A method tear-off, so error states published by the same task compare
  /// equal.
  void _retry() => refresh().ignore();

  /// Calls `onError` in the context of the failing build, so states it
  /// publishes through [publish] are ignored once that build is outdated.
  void _notifyError(int token, Object error, StackTrace stackTrace) {
    final onError = _onError;
    if (onError == null) return;

    _runInBuild(token, () {
      try {
        onError(error, stackTrace);
      } catch (callbackError, callbackStackTrace) {
        Zone.current.handleUncaughtError(callbackError, callbackStackTrace);
      }
    });
  }
}

/// The error thrown when a task has neither a `build` callback nor an
/// overridden `build` method.
UnimplementedError _missingBuild(Type taskType) {
  return UnimplementedError(
    '$taskType has no build: pass `build` to the constructor or override '
    'the build method.',
  );
}
