part of '../async_task.dart';

/// Attaches [host] to [task], a [FutureTask] or a [StreamTask].
///
/// Attach it right after creating the task.
@internal
void attachAsyncTaskHost(AsyncTask<Object?> task, AsyncTaskHost host) {
  (task as _AsyncTaskEngine<Object?>)._host = host;
}

/// Stops the current build of [task] like [AsyncTask.stopBuild], but the task
/// still counts as started.
///
/// Call it in an [AsyncTaskHost] that starts the work again itself.
@internal
void abandonAsyncTaskBuild(AsyncTask<Object?> task) {
  (task as _AsyncTaskEngine<Object?>)
    .._buildManager.abandon()
    .._releaseBuildResources();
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
  }) {
    _buildManager.bindOperationInvalidator(_tokenGuard.invalidate);

    scheduleMicrotask(_initialize);
  }

  final AsyncState<T> Function() _getState;
  final void Function(AsyncState<T> next) _setState;
  final void Function(Object error, StackTrace stackTrace)? _onError;
  final String? _loadingMessage;

  final AsyncBuildManager _buildManager = AsyncBuildManager();

  /// Tracks the validity of tokens captured through [token].
  final GenerationGuard _tokenGuard = GenerationGuard();

  /// The Zone key carrying the [_ZoneBuild] that the current code belongs to.
  ///
  /// Every task shares it, so a build started inside another task's build
  /// belongs only to its own task.
  static final Object _buildZoneKey = Object();

  /// Whether [onInitialize] has been called.
  bool _isInitialized = false;

  /// Whether [startBuild] was called and hasn't started the build yet.
  bool _isStartPending = false;

  /// How often [stopBuild] was called, so that a waiting [ensureLoaded]
  /// notices it.
  int _stopCount = 0;

  bool _isDisposed = false;

  /// Decides when requested work may start, if attached.
  AsyncTaskHost? _host;

  @override
  bool get isDisposed => _isDisposed;

  @override
  AsyncState<T> get state => _getState();

  @override
  @protected
  @mustCallSuper
  void onInitialize() {}

  @override
  @nonVirtual
  void startBuild() {
    if (_isDisposed) return;

    _host?.onStartBuild();
    if (_isStartPending) return;

    _isStartPending = true;
    scheduleMicrotask(_startPendingBuild);
  }

  @override
  @mustCallSuper
  Future<void> refresh() {
    if (_isDisposed) return Future<void>.value();

    final Future<void> operation = _runOperation(
      () => _buildManager.refresh(_initializeAndExecute),
      isRebuild: false,
    );

    // Also support callers that intentionally do not await refresh.
    operation.ignore();

    return operation;
  }

  @override
  @nonVirtual
  Future<void> rebuild() {
    final Future<void> operation = _runOperation(
      () => _buildManager.rebuild(_initializeAndExecute),
      isRebuild: true,
    );

    // Callers may await the original future to observe its error.
    operation.ignore();

    return operation;
  }

  @override
  @nonVirtual
  Future<T> ensureLoaded() {
    final Future<T> data = _waitForData();

    // Callers may await the original future to observe its error.
    data.ignore();

    return data;
  }

  @override
  @nonVirtual
  Future<void> invalidate() {
    if (_isDisposed) return Future<void>.value();

    if (!_isStarted) {
      // There is no data of this task that could be out of date.
      _tokenGuard.invalidate();
      return Future<void>.value();
    }

    _buildManager.invalidate();

    // Goes through an overridden refresh.
    final Future<void> operation = refresh();

    // An override can return a future of its own.
    operation.ignore();

    return operation;
  }

  @override
  @nonVirtual
  void stopBuild() {
    if (_isDisposed) return;

    _stopCount++;
    _isStartPending = false;
    _buildManager.stop();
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
  Future<void> get whenOutdated {
    final int? generation = _zoneGeneration;

    if (generation == null) {
      throw StateError(
        'whenOutdated is only available inside build. '
        'Use token() for work outside build.',
      );
    }

    return _buildManager.whenOutdated(generation);
  }

  @override
  @nonVirtual
  @useResult
  AsyncTaskToken token() {
    return _AsyncTaskToken(this, _tokenGuard.currentGenerationToken);
  }

  @override
  @mustCallSuper
  void dispose() {
    if (_isDisposed) return;

    _isDisposed = true;
    _buildManager.dispose();

    // Outdate every token captured before disposal.
    _tokenGuard.invalidate();

    _releaseBuildResources();
  }

  /// Calls [onInitialize] once, unless the task was disposed first.
  ///
  /// An error it throws is reported as uncaught, so it never stops a build.
  void _initialize() {
    if (_isInitialized || _isDisposed) return;

    _isInitialized = true;
    try {
      onInitialize();
    } catch (error, stackTrace) {
      Zone.current.handleUncaughtError(error, stackTrace);
    }
  }

  /// Runs a build, after [onInitialize] when it's the first one.
  Future<void> _initializeAndExecute(int token, AsyncBuildReason reason) {
    _initialize();

    return _execute(token, reason);
  }

  /// Whether a build has started or is about to, since the last [stopBuild].
  bool get _isStarted =>
      _isStartPending ||
      _buildManager.hasStarted ||
      _buildManager.hasPendingOperation ||
      (_host?.hasPendingLoad ?? false);

  /// Implements [startBuild], once the code that called it has finished.
  void _startPendingBuild() {
    if (!_isStartPending) return;
    _isStartPending = false;

    if (_isStarted) return;

    _runOperation(
      () => _buildManager.startInitial(_initializeAndExecute),
      isRebuild: false,
    ).ignore();
  }

  /// Starts [operation], unless a host decides when it may start.
  Future<void> _runOperation(
    Future<void> Function() operation, {
    required bool isRebuild,
  }) {
    final AsyncTaskHost? host = _isDisposed ? null : _host;
    if (host == null) return operation();

    return host.runOperation(operation, isRebuild: isRebuild);
  }

  /// Implements [ensureLoaded].
  Future<T> _waitForData() async {
    final int stopCount = _stopCount;
    bool hasWaited = false;

    while (!_isDisposed) {
      // First run what is already scheduled in a microtask: onInitialize,
      // which can restore data, and startBuild, whose build this then joins.
      if (!_isInitialized || _isStartPending) {
        await null;
        continue;
      }

      final AsyncData<T>? loaded = _loadedData;
      if (loaded != null) return loaded.data;

      final Future<void>? current = _currentLoad();
      if (current != null) _host?.onLoadJoined();

      // Start at most one load, so a failing source is never reloaded in a
      // loop, and none after stopBuild. A load that the host still has to
      // start isn't another one.
      final bool mayRequest =
          (!hasWaited && stopCount == _stopCount) ||
          (_host?.hasPendingLoad ?? false);
      final Future<void>? load = current ?? (mayRequest ? refresh() : null);
      if (load == null) break;

      hasWaited = true;

      try {
        await load;
      } catch (_) {
        // The build can publish data, such as a cached value, before failing.
        final AsyncData<T>? published = _loadedData;
        if (published != null) return published.data;

        // A rebuild that the host still has to start replaces this build.
        if (!(_host?.hasPendingRebuild ?? false)) rethrow;
      }
    }

    if (!_isDisposed) {
      if (_getState() case AsyncError<T>(
        :final Object error,
        :final StackTrace stackTrace,
      )) {
        Error.throwWithStackTrace(error, stackTrace);
      }
    }

    final StateError error = StateError(
      '$runtimeType has no data: it was stopped or disposed, or its stream '
      'ended, before the data was loaded.',
    );
    _host?.onDataMissing(error);

    throw error;
  }

  /// The owner's current data, unless a requested rebuild is about to
  /// replace it.
  AsyncData<T>? get _loadedData {
    if (_buildManager.hasPendingRebuild) return null;
    if (_host?.hasPendingRebuild ?? false) return null;

    final AsyncState<T> state = _getState();
    return state is AsyncData<T> ? state : null;
  }

  /// Waits for the load in progress, or returns `null` when there is none.
  Future<void>? _currentLoad() => _buildManager.waitForCurrent();

  /// Implements the lifecycle specific to a Future- or Stream-based task.
  Future<void> _execute(int token, AsyncBuildReason reason);

  /// Releases resources owned by the current build when it is stopped or the
  /// task is disposed.
  void _releaseBuildResources() {}

  /// Whether [token] still belongs to the active build generation.
  bool _isCurrent(int token) => !_isDisposed && _buildManager.isCurrent(token);

  /// Runs [body] as part of the build for [token].
  ///
  /// The token follows the body's asynchronous execution, so [publish]
  /// calls made inside it, including after `await`, are checked against
  /// this build.
  R _runInBuild<R>(int token, R Function() body) {
    final _ZoneBuild build = (task: this, generation: token);
    return runZoned(body, zoneValues: <Object?, Object?>{_buildZoneKey: build});
  }

  /// The generation of this task's build that the current code belongs to,
  /// or `null` when it doesn't belong to one.
  int? get _zoneGeneration {
    final Object? build = Zone.current[_buildZoneKey];
    return build is _ZoneBuild && identical(build.task, this)
        ? build.generation
        : null;
  }

  /// Whether the current code runs inside a build that is no longer current.
  bool _isInOutdatedBuild() {
    final int? generation = _zoneGeneration;
    return generation != null && !_isCurrent(generation);
  }

  /// Calls owner code outside any build, so owner callbacks never inherit
  /// the generation of the originating build.
  void _callOwner(void Function() body) {
    runZoned(body, zoneValues: <Object?, Object?>{_buildZoneKey: null});
  }

  /// Publishes [next] through the owner while [token] is current.
  void _publish(int token, AsyncState<T> next) {
    if (_isCurrent(token)) _callOwner(() => _setState(next));
  }

  /// Applies the default loading-state policy before executing a build.
  void _prepareBuild(int token, AsyncBuildReason reason) {
    final AsyncState<T> currentState = _getState();

    // Initial builds and refreshes preserve existing data.
    final bool preserveData =
        reason != AsyncBuildReason.rebuild && currentState.isData;

    // Preserve a custom loading state supplied by the owner.
    final bool preserveInitialLoading =
        reason == AsyncBuildReason.initial && currentState.isLoading;

    if (preserveData || preserveInitialLoading) return;

    final AsyncLoading<T> loadingState = AsyncLoading<T>(_loadingMessage);

    if (currentState != loadingState) _publish(token, loadingState);
  }

  /// Applies the default error policy to a failure of the build for [token].
  ///
  /// Existing data or an existing error is preserved. Without either, the
  /// failure is published as [AsyncError]. The failure is always passed to
  /// `onError`, even when the owner throws while the state is published.
  void _handleFailure(int token, Object error, StackTrace stackTrace) {
    if (!_isCurrent(token)) return;

    final AsyncState<T> currentState = _getState();

    if (!currentState.isData && !currentState.isError) {
      try {
        _publish(token, AsyncError<T>(error, stackTrace, onRetry: _retry));
      } catch (ownerError, ownerStackTrace) {
        // The owner replaced or disposed the failing build.
        if (!_isCurrent(token)) rethrow;

        Zone.current.handleUncaughtError(ownerError, ownerStackTrace);
      }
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
    final void Function(Object error, StackTrace stackTrace)? onError =
        _onError;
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

/// A build and the task it belongs to, carried by the build's Zone.
typedef _ZoneBuild = ({_AsyncTaskEngine<Object?> task, int generation});

/// The error thrown when a task has neither a `build` callback nor an
/// overridden `build` method.
UnimplementedError _missingBuild(Type taskType) {
  return UnimplementedError(
    '$taskType has no build: pass `build` to the constructor or override '
    'the build method.',
  );
}
