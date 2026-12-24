import 'dart:async';

import 'package:async_state/async_state.dart';
import 'package:change_notifier_kit/src/async_state/async_state_notifier.dart';
import 'package:change_notifier_kit/src/base/notifier_base.dart';
import 'package:flutter/foundation.dart';
import 'package:meta/meta.dart' show useResult;

part 'future_notifier.dart';
part 'internal/notifier_task.dart';
part 'stream_notifier.dart';

/// The shared base of [FutureNotifier] and [StreamNotifier]: a notifier that
/// loads its own [AsyncState] by running a `build`.
///
/// Extend [FutureNotifier] or [StreamNotifier]. Use this type for mixins and
/// code that work with both, such as refreshing every failed notifier when
/// the device is back online:
///
/// ```dart
/// mixin RefreshWhenOnline<T> on AsyncNotifier<T> {
///   @override
///   void onInitialize() {
///     super.onInitialize();
///     connectivity.onlineChanges.listen(_onOnlineChanged).disposeWith(this);
///   }
///
///   void _onOnlineChanged(bool isOnline) {
///     if (isOnline && state.isError) refresh();
///   }
/// }
/// ```
///
/// ### Builds
///
/// - The initial build starts in a microtask, right after [onInitialize],
///   unless `startInitialBuild` is `false`.
/// - [refresh] runs the build again and keeps the current data while it
///   loads. It joins a build that is already running.
/// - [invalidate] also keeps the current data, but replaces a build that is
///   already running. Call it after a change, such as saving an item.
/// - [rebuild] replaces the current build and shows loading. Call it when an
///   input of the build changes.
/// - [stopBuild] stops the current build, and [startBuild] starts loading
///   again.
///
/// A failure becomes an [AsyncError] with a retry only when there is no data
/// and no error yet. Otherwise the state stays as it is. [onError] runs only
/// for a failure that became the error state; the observer gets every
/// failure.
///
/// States set by an outdated build are ignored.
abstract class AsyncNotifier<T> extends AsyncStateNotifier<T>
    implements AsyncOperations {
  AsyncNotifier._({
    AsyncState<T>? initialState,
    bool startInitialBuild = true,
    this.loadingMessage,
  }) : super(
         initialState ??
             (startInitialBuild
                 ? AsyncLoading<T>(loadingMessage)
                 : AsyncInitial<T>()),
       ) {
    // The task calls onInitialize right before its first build.
    _task = _createTask();
    if (startInitialBuild) _task.startBuild();
  }

  /// The message of the loading state that builds show.
  @protected
  final String? loadingMessage;

  late final _NotifierTask<T> _task;

  // The state write currently passing through the task, if any.
  _StateWrite? _write;

  // The error of the last error state that the task published itself.
  Object? _taskError;

  _NotifierTask<T> _createTask();

  /// Called once, right before the first build starts, or in a microtask
  /// after construction when no build has started by then.
  ///
  /// Use it for setup that needs the fully constructed notifier, such as
  /// starting subscriptions. Always call `super.onInitialize()`.
  @protected
  @mustCallSuper
  void onInitialize() {}

  /// Replaces the state.
  ///
  /// Inside an outdated build, this does nothing.
  @override
  @protected
  set state(AsyncState<T> newState) => _publish(newState);

  /// Completes when the running build becomes outdated, so that it can
  /// cancel its work.
  ///
  /// Only available inside the build; throws a [StateError] elsewhere. Use
  /// [token] outside the build.
  @protected
  @nonVirtual
  Future<void> get whenOutdated => _task.whenOutdated;

  /// Starts loading, unless a build has already started.
  ///
  /// The notifier calls it when it is created, unless `startInitialBuild` is
  /// `false`. After [stopBuild], it starts loading again and keeps the current
  /// data while it loads.
  @override
  @nonVirtual
  void startBuild() => _task.startBuild();

  /// Runs the build again, keeping the current data while it loads.
  ///
  /// The returned future completes with the result of the latest build, and
  /// fails with its error.
  ///
  /// Override it to do something on every refresh. Retry, [invalidate], and
  /// [ensureLoaded] use the override too.
  @override
  @mustCallSuper
  Future<void> refresh() => _task.startRefresh();

  /// Marks the data as out of date and loads it again, keeping the current
  /// data while it loads.
  ///
  /// Call it after a change, such as saving an item:
  ///
  /// ```dart
  /// Future<void> add(Product product) async {
  ///   await repository.add(product);
  ///   await invalidate();
  /// }
  /// ```
  ///
  /// A build that is already running may have read the data before the change,
  /// so it is replaced. [refresh] would join it instead.
  ///
  /// It loads nothing before the first build, or after [stopBuild]: the next
  /// build reads the changed data anyway.
  @override
  @nonVirtual
  Future<void> invalidate() => _task.invalidate();

  /// Replaces the current build with a new one and shows loading.
  @override
  @nonVirtual
  Future<void> rebuild() => _task.rebuild();

  /// Stops the current build, until [startBuild] or a reload starts another.
  ///
  /// The state stays as it is. A [StreamNotifier] also stops listening to its
  /// stream, and [startBuild] listens to a new one, such as when the app is
  /// back in the foreground:
  ///
  /// ```dart
  /// void onAppHidden() => stopBuild();
  /// void onAppVisible() => startBuild();
  /// ```
  @override
  @nonVirtual
  void stopBuild() => _task.stopBuild();

  /// Returns the loaded data, loading it first when needed.
  ///
  /// Use it in a method that needs the data:
  ///
  /// ```dart
  /// Future<void> checkout() async {
  ///   final Cart cart = await ensureLoaded();
  ///
  ///   await repository.placeOrder(cart);
  /// }
  /// ```
  ///
  /// It returns the current data without loading again, waits for a running
  /// build, and otherwise calls [refresh] once. The future fails with the
  /// error of a failed load, and with a [StateError] when the notifier is
  /// disposed before there is any data.
  ///
  /// Never call it inside this notifier's own build, which would wait for
  /// itself.
  @nonVirtual
  Future<T> ensureLoaded() => _task.ensureLoaded();

  /// Captures the current build generation.
  ///
  /// The token becomes outdated after the next [refresh], [invalidate],
  /// [rebuild], or [stopBuild], and on disposal. Check it after an await,
  /// before setting the state:
  ///
  /// ```dart
  /// Future<void> loadMore() async {
  ///   final AsyncTaskToken token = this.token();
  ///   final List<Product> next = await repository.fetchNextPage();
  ///   if (token.isOutdated) return;
  ///   setData([...data, ...next]);
  /// }
  /// ```
  @protected
  @nonVirtual
  @useResult
  AsyncTaskToken token() => _task.token();

  /// Sets [AsyncInitial].
  @protected
  @nonVirtual
  void setInitial() {
    if (mounted) _publish(AsyncInitial<T>());
  }

  /// Sets [AsyncLoading] with [message], or [loadingMessage] by default.
  @protected
  @nonVirtual
  void setLoading({String? message, double? progress}) {
    if (mounted) _publish(AsyncLoading<T>(message ?? loadingMessage, progress));
  }

  /// Sets [AsyncData] with [data].
  @protected
  @nonVirtual
  void setData(T data) {
    if (mounted) _publish(AsyncData<T>(data));
  }

  /// Sets an [AsyncError] that retries with [refresh], then runs [onError]
  /// and reports the error to the observer.
  @protected
  @nonVirtual
  void setError(Object error, StackTrace stackTrace) {
    if (!mounted) return;

    final bool isApplied = _publish(
      AsyncError<T>(error, stackTrace, onRetry: _retry),
    );

    if (isApplied && mounted) dispatchError(error, stackTrace);
  }

  @override
  @mustCallSuper
  void dispose() {
    _task.dispose();
    _taskError = null;
    super.dispose();
  }

  void _retry() => refresh().ignore();

  /// Sends [next] through the task, which drops it inside an outdated build.
  ///
  /// Returns whether the task applied it.
  bool _publish(AsyncState<T> next) {
    assert(NotifierBase.debugAssertNotDisposed(this, 'set state'));

    final _StateWrite? outer = _write;
    final _StateWrite write = _StateWrite();
    _write = write;

    try {
      _task.publish(next);
    } finally {
      _write = outer;
    }

    return write.isApplied;
  }

  /// Applies a state published by the task: a state write, or a state of the
  /// task's own, such as a build result.
  void _applyTaskState(AsyncState<T> next) {
    final _StateWrite? write = _write;
    // States set while the listeners run are separate writes.
    _write = null;

    try {
      if (write != null) {
        write.isApplied = true;
      } else if (next is AsyncError<T>) {
        _taskError = next.error;
      }

      super.state = next;
    } finally {
      _write = write;
    }
  }

  /// Reports a build failure.
  ///
  /// The task publishes the error state of a failure right before reporting
  /// it, so a failure whose error is that state's error became the state.
  void _reportTaskError(Object error, StackTrace stackTrace) {
    final bool becameState = identical(_taskError, error);
    _taskError = null;

    if (becameState) {
      dispatchError(error, stackTrace);
    } else {
      dispatchErrorToObserver(error, stackTrace);
    }
  }
}

final class _StateWrite {
  bool isApplied = false;
}
