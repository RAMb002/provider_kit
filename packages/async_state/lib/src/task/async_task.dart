import 'dart:async';

import 'package:async_state/src/state/async_state.dart';
import 'package:async_state/src/task/async_operations.dart';
import 'package:async_state/src/task/async_task_token.dart';
import 'package:async_state/src/task/internal/async_build_manager.dart';
import 'package:async_state/src/task/internal/async_build_zone.dart';
import 'package:async_state/src/task/internal/async_state_publisher.dart';
import 'package:async_state/src/task/internal/async_task_host.dart';
import 'package:state_core/state_core.dart' show Disposable, GenerationGuard;
import 'package:meta/meta.dart';

part 'future_task.dart';
part 'internal/async_task_engine.dart';
part 'internal/async_task_engine_token.dart';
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
/// To let other code reload a task without being able to publish states or
/// dispose it, expose the task as [AsyncOperations].
///
/// ### Implementing AsyncTask
///
/// [FutureTask] and [StreamTask] provide the complete build behavior and
/// cover most needs; extend them to create reusable tasks.
///
/// Implement [AsyncTask] directly only when a type must be usable wherever
/// a task is accepted without being a [FutureTask] or [StreamTask], such as
/// a test double:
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
/// member. To reload several tasks together, implement [AsyncOperations]
/// instead.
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
/// The owner is responsible for its initial state. When the owner calls
/// [startBuild] right away, start it at [AsyncLoading]; otherwise start it at
/// [AsyncInitial].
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
///
/// Creating a task loads nothing. Call [startBuild] to start its first build.
/// {@endtemplate}
///
/// {@template async_state.async_task.lifecycle}
/// ### Lifecycle
///
/// Create the task where the state lives, and call [startBuild] in the
/// constructor, or in a widget's `initState`, to load the data right away:
///
/// ```dart
/// class ProductsController {
///   ProductsController(this.repository) {
///     productsTask.startBuild();
///   }
///
///   final ProductRepository repository;
///
///   AsyncState<List<Product>> state = const AsyncLoading<List<Product>>();
///
///   late final FutureTask<List<Product>> productsTask =
///       FutureTask<List<Product>>(
///         build: repository.fetchProducts,
///         getState: () => state,
///         setState: (AsyncState<List<Product>> next) => state = next,
///       );
///
///   void dispose() => productsTask.dispose();
/// }
/// ```
///
/// Without [startBuild], the task loads nothing until the first call to
/// [refresh], [rebuild], or [ensureLoaded].
///
/// Call [dispose] when the owner is disposed.
///
/// To attach behavior to a task, such as refreshing it when the device is
/// back online, write a mixin on [AsyncTask] that sets it up in
/// [onInitialize] and undoes it in [dispose]:
///
/// ```dart
/// mixin RefreshWhenOnline<T> on AsyncTask<T> {
///   StreamSubscription<bool>? _subscription;
///
///   @override
///   void onInitialize() {
///     super.onInitialize();
///     _subscription = connectivity.onlineChanges.listen((isOnline) {
///       if (isOnline && state.isError) refresh();
///     });
///   }
///
///   @override
///   void dispose() {
///     _subscription?.cancel();
///     super.dispose();
///   }
/// }
///
/// class OnlineFutureTask<T> = FutureTask<T> with RefreshWhenOnline<T>;
/// ```
/// {@endtemplate}
///
/// {@template async_state.async_task.state_handling}
/// ### State handling
///
/// Tasks publish loading, data, and error states according to their build
/// results and lifecycle:
///
/// - Before a build, the task publishes [AsyncLoading] unless existing data
///   can be preserved. [startBuild] and [refresh] preserve existing
///   [AsyncData]; [startBuild] also preserves an [AsyncLoading] that the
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
/// - An error thrown by `setState` while data is published is handled like a
///   failure of the build.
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
/// A [refresh] joins a build that is already running. After a change, such as
/// saving an item, that build may have read the data before the change. Call
/// [invalidate] instead, which replaces it.
///
/// Every reload makes previously captured tokens outdated. See [token].
/// {@endtemplate}
///
/// {@template async_state.async_task.outdated_work}
/// ### Outdated work
///
/// Results, events, and states published through [publish] from an outdated
/// build are already ignored. Outdated work still runs to the end, though.
///
/// Inside `build`, pass [whenOutdated] to work that can be cancelled, such as
/// a network request, so it stops as soon as the build is outdated:
///
/// ```dart
/// build: () => repository.fetchProducts(cancelled: productsTask.whenOutdated),
/// ```
///
/// For asynchronous work outside `build` that updates the same state, such as
/// loading the next page, capture a [token] first and check it after each
/// `await`, so an outdated result is never applied:
///
/// ```dart
/// Future<void> loadNextPage() async {
///   final AsyncTaskToken token = productsTask.token();
///
///   final List<Product> products = await repository.fetchNextPage();
///
///   if (token.isOutdated) return;
///
///   state = AsyncData<List<Product>>(<Product>[...state.data, ...products]);
/// }
/// ```
/// {@endtemplate}
abstract interface class AsyncTask<T> implements AsyncOperations, Disposable {
  /// Whether [dispose] has been called.
  bool get isDisposed;

  /// The owner's current state, read through `getState`.
  ///
  /// The task isn't observable: to follow the state, listen to the owner.
  AsyncState<T> get state;

  /// Called once, right before the first build starts, or in a microtask
  /// after construction when no build has started by then.
  ///
  /// Override it in a subclass or a mixin for setup that needs the finished
  /// task, such as registering it with a service, and undo that setup in
  /// [dispose]. Always call `super.onInitialize()`.
  ///
  /// It runs even when nothing starts a build. It doesn't run when the task
  /// is disposed first, so [dispose] must also work when it never ran.
  ///
  /// An error it throws is reported as an uncaught error, and the build still
  /// starts.
  @protected
  @mustCallSuper
  void onInitialize();

  /// Starts loading, unless a build has already started.
  ///
  /// Call it where the state is created, to load the data right away:
  ///
  /// ```dart
  /// ProductsController(this.repository) {
  ///   productsTask.startBuild();
  /// }
  /// ```
  ///
  /// - The build starts in a microtask, once the constructor that calls this
  ///   has completed.
  /// - It keeps the current [AsyncData] or [AsyncLoading].
  /// - Once a build has started, this does nothing, even when that build failed
  ///   or something else started it. Use [refresh] to load again.
  /// - After [stopBuild], it starts loading again, such as to resume a stream.
  ///
  /// A failure becomes a state and is passed to `onError`. To wait for the
  /// data, use [ensureLoaded].
  ///
  /// Calling this method after [dispose] has no effect.
  @override
  void startBuild();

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
  /// preserving existing data. Overrides must call `super.refresh()`.
  /// [AsyncError.onRetry], [invalidate], and [ensureLoaded] also go through the
  /// override.
  ///
  /// ```dart
  /// @override
  /// Future<void> refresh() {
  ///   publish(const AsyncLoading());
  ///   return super.refresh();
  /// }
  /// ```
  @override
  Future<void> refresh();

  /// Marks the data as out of date and loads it again.
  ///
  /// Call it after a change, such as saving an item:
  ///
  /// ```dart
  /// Future<void> addProduct(Product product) async {
  ///   await repository.addProduct(product);
  ///   await productsTask.invalidate();
  /// }
  /// ```
  ///
  /// Unlike [refresh], it doesn't join a build that is already running: that
  /// build may have read the data before the change, so it becomes outdated
  /// and is replaced. Unlike [rebuild], it keeps existing data on screen until
  /// the new data arrives.
  ///
  /// - The new build starts in a microtask. Multiple requests made before it
  ///   starts share it.
  /// - It goes through [refresh], so an override of that method applies.
  /// - Before the first build, and after [stopBuild], this loads nothing: the
  ///   next build reads the changed data anyway.
  ///
  /// The returned future behaves like the one of [refresh]. Callers that
  /// already wait for a replaced build follow the new one.
  ///
  /// Calling this method after [dispose] has no effect.
  @override
  Future<void> invalidate();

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
  @override
  Future<void> rebuild();

  /// Returns the loaded data, loading it first when needed.
  ///
  /// Use this in a method that needs this task's data:
  ///
  /// ```dart
  /// Future<void> checkout() async {
  ///   final Cart cart = await cartTask.ensureLoaded();
  ///
  ///   await repository.placeOrder(cart);
  /// }
  /// ```
  ///
  /// - When the current state is [AsyncData], returns its data without
  ///   loading again, even while a [refresh] or an [invalidate] is running.
  /// - While loading, waits for that load. If a [rebuild] replaces it, waits
  ///   for the replacement. For [StreamTask], waits for the first event.
  /// - Otherwise, such as after an error, calls [refresh] once and waits for
  ///   the result.
  ///
  /// If the load fails without leaving any data, the returned future fails
  /// with its error, and nothing is loaded again until the next call. It
  /// fails with a [StateError] when the task is stopped or disposed, or when
  /// its stream ends, before there is any data.
  ///
  /// Callers may also ignore the returned future; its errors are then not
  /// reported as unhandled.
  ///
  /// To reload data that is already there, such as for pull to refresh, use
  /// [refresh] instead.
  ///
  /// ### Loads that depend on each other
  ///
  /// When one load needs the result of another, prefer a single task that
  /// awaits both in its `build`. Call this in the `build` of a second task
  /// only when both results need their own state:
  ///
  /// - The returned data doesn't follow later changes. When this task is
  ///   rebuilt for new inputs, also rebuild the second task.
  /// - Never call it in this task's own `build`, or in two tasks that need
  ///   each other: they would wait forever.
  Future<T> ensureLoaded();

  /// Stops the current build, until [startBuild] or a reload starts another.
  ///
  /// Pending and running build operations become outdated. Their results,
  /// events, and state publications are ignored. Callers waiting for them
  /// complete normally.
  ///
  /// For [StreamTask], the active stream subscription is also cancelled, so
  /// this pauses a stream that [startBuild] resumes:
  ///
  /// ```dart
  /// void onPause() => messagesTask.stopBuild();
  /// void onResume() => messagesTask.startBuild();
  /// ```
  ///
  /// This method does not change the owner's state. Publish an
  /// [AsyncInitial] or another state through the owner when a state reset is
  /// required.
  ///
  /// Calling this method after [dispose] has no effect.
  @override
  void stopBuild();

  /// Publishes [next] through the owner's `setState`, protected against
  /// outdated builds.
  ///
  /// Use this to publish intermediate states from within `build`, such as
  /// cached data while a fresh result loads. Inside `build`, including after
  /// `await`, the state is published only while that build is current;
  /// states from a replaced, stopped, or disposed build are ignored.
  ///
  /// Outside `build`, the state is published directly.
  ///
  /// The task does not store [next]; it only forwards it to the owner.
  ///
  /// Calling this method after [dispose] has no effect.
  ///
  /// ```dart
  /// build: () async {
  ///   final List<Product>? cached = await cache.readProducts();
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

  /// Completes when the running build becomes outdated: when [rebuild] or
  /// [invalidate] replaces it, or [stopBuild] or [dispose] stops it.
  ///
  /// Pass it to work that can be cancelled, such as a network request, so the
  /// work stops as soon as its result would be ignored:
  ///
  /// ```dart
  /// build: () => repository.fetchProducts(cancelled: productsTask.whenOutdated),
  /// ```
  ///
  /// A [refresh] that joins the running build does not make it outdated,
  /// because its result is still the one that will be published.
  ///
  /// Completes right away when the build is already outdated, and never
  /// completes while it stays current. It never completes with an error.
  ///
  /// Only available inside `build`, including after `await`. Throws a
  /// [StateError] elsewhere; use [token] for work outside `build`.
  Future<void> get whenOutdated;

  /// Captures the task's current work, for asynchronous work outside `build`
  /// that updates the same state.
  ///
  /// The returned token becomes outdated after the next [refresh],
  /// [invalidate], [rebuild], [stopBuild], or [dispose]:
  ///
  /// ```dart
  /// Future<void> loadNextPage() async {
  ///   final AsyncTaskToken token = productsTask.token();
  ///
  ///   final List<Product> products = await repository.fetchNextPage();
  ///
  ///   if (token.isOutdated) return;
  ///
  ///   state = AsyncData<List<Product>>(<Product>[...state.data, ...products]);
  /// }
  /// ```
  ///
  /// Capture the token before the work starts, and check it after each
  /// `await`. States published from within `build` through [publish] are
  /// already protected and don't need a token.
  @useResult
  AsyncTaskToken token();

  /// Permanently stops this task.
  ///
  /// Pending and running operations become outdated, waiting callers are
  /// released, and later results, events, and failures are ignored, so the
  /// task never publishes to an owner that has been disposed. [StreamTask]
  /// also cancels its stream subscription.
  ///
  /// Later calls to [startBuild], [refresh], [invalidate], [rebuild], and
  /// [stopBuild] have no effect.
  ///
  /// Call this when the owner is disposed.
  ///
  /// Subclasses of [FutureTask] and [StreamTask] that override this method
  /// to release their own resources must call `super.dispose()`.
  @override
  void dispose();
}
