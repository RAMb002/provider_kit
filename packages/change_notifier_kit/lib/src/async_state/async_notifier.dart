import 'dart:async';

import 'package:async_state/async_state.dart';
import 'package:change_notifier_kit/src/async_state/async_state_notifier.dart';
import 'package:change_notifier_kit/src/base/notifier_base.dart';
import 'package:flutter/foundation.dart';
import 'package:meta/meta.dart' show useResult;

part 'future_notifier.dart';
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
/// ```
///
/// ### Builds
///
/// - The initial build starts in a microtask, right after [onInitialize],
///   unless `startInitialBuild` is `false`.
/// - [refresh] runs the build again and keeps the current data while it
///   loads. It joins a build that is already running.
/// - [rebuild] replaces the current build and shows loading. Call it when an
///   input of the build changes.
/// - [invalidate] stops the current build without starting another.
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
    // Scheduled before the task schedules its initial build, so that
    // onInitialize runs first.
    scheduleMicrotask(_initialize);
    _task = _createTask(startInitialBuild);
  }

  /// The message of the loading state that builds show.
  @protected
  final String? loadingMessage;

  late final AsyncTask<T> _task;

  // The state write currently passing through the task, if any.
  _StateWrite? _write;

  // The error of the last error state that the task published itself.
  Object? _taskError;

  AsyncTask<T> _createTask(bool startInitialBuild);

  /// Called once in a microtask after construction, before the initial
  /// build starts.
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

  /// Runs the build again, keeping the current data while it loads.
  ///
  /// The returned future completes with the result of the latest build, and
  /// fails with its error.
  @override
  @mustCallSuper
  Future<void> refresh() => _task.refresh();

  /// Replaces the current build with a new one and shows loading.
  @override
  @nonVirtual
  Future<void> rebuild() => _task.rebuild();

  /// Stops the current build without starting another.
  @override
  @nonVirtual
  void invalidate() => _task.invalidate();

  /// Captures the current build generation.
  ///
  /// The token becomes outdated on the next refresh, rebuild, invalidation,
  /// or disposal. Check it after an await, before setting the state:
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

  void _initialize() {
    if (mounted) onInitialize();
  }

  void _retry() => refresh().ignore();

  AsyncState<T> _readState() => state;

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
