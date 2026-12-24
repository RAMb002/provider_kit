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
/// It implements [AsyncTask] by connecting its parts:
///
/// - [AsyncBuildManager] decides which build runs.
/// - [AsyncStatePublisher] shows loading, data, and errors to the owner.
/// - [AsyncBuildZone] knows which build the running code belongs to.
/// - [AsyncTaskHost], if attached, decides when a build may start.
sealed class _AsyncTaskEngine<T> implements AsyncTask<T> {
  _AsyncTaskEngine({
    required AsyncState<T> Function() getState,
    required void Function(AsyncState<T> next) setState,
    void Function(Object error, StackTrace stackTrace)? onError,
    String? loadingMessage,
  }) {
    _publisher = AsyncStatePublisher<T>(
      builds: _buildManager,
      zone: _zone,
      getState: getState,
      setState: setState,
      onError: onError,
      onRetry: _retry,
      loadingMessage: loadingMessage,
    );
    _buildManager.bindOperationInvalidator(_tokenGuard.invalidate);

    scheduleMicrotask(_initialize);
  }

  final AsyncBuildManager _buildManager = AsyncBuildManager();

  final AsyncBuildZone _zone = AsyncBuildZone();

  late final AsyncStatePublisher<T> _publisher;

  /// Tracks the validity of tokens captured through [token].
  final GenerationGuard _tokenGuard = GenerationGuard();

  /// Whether [onInitialize] has been called.
  bool _isInitialized = false;

  /// Whether [startBuild] was called and hasn't started the build yet.
  bool _isStartPending = false;

  /// How often [stopBuild] was called, so that a waiting [ensureLoaded]
  /// notices it.
  int _stopCount = 0;

  /// Decides when requested work may start, if attached.
  AsyncTaskHost? _host;

  @override
  bool get isDisposed => _isDisposed;

  bool get _isDisposed => _buildManager.isDisposed;

  @override
  AsyncState<T> get state => _publisher.state;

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
    return _runOperation(_buildManager.refresh, isRebuild: false);
  }

  @override
  @nonVirtual
  Future<void> rebuild() {
    return _runOperation(_buildManager.rebuild, isRebuild: true);
  }

  @override
  @nonVirtual
  Future<T> ensureLoaded() {
    return _waitForData()..ignore();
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

    // Goes through an overridden refresh, which can return its own future.
    return refresh()..ignore();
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
  void publish(AsyncState<T> next) => _publisher.publish(next);

  @override
  @nonVirtual
  Future<void> get whenOutdated {
    final int? token = _zone.currentToken;

    if (token == null) {
      throw StateError(
        'whenOutdated is only available inside build. '
        'Use token() for work outside build.',
      );
    }

    return _buildManager.whenOutdated(token);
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

    _runOperation(_buildManager.startInitial, isRebuild: false);
  }

  /// Calls [start], a method of [_buildManager], unless a host decides when
  /// the work may start.
  ///
  /// Callers can ignore the returned future: its error is then not reported
  /// as uncaught.
  Future<void> _runOperation(
    Future<void> Function(AsyncBuildExecutor execute) start, {
    required bool isRebuild,
  }) {
    if (_isDisposed) return Future<void>.value();

    Future<void> operation() => start(_initializeAndExecute);

    final AsyncTaskHost? host = _host;
    final Future<void> result = host == null
        ? operation()
        : host.runOperation(operation, isRebuild: isRebuild);

    return result..ignore();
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
      if (_publisher.state case AsyncError<T>(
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

    final AsyncState<T> current = _publisher.state;
    return current is AsyncData<T> ? current : null;
  }

  /// Waits for the load in progress, or returns `null` when there is none.
  Future<void>? _currentLoad() => _buildManager.waitForCurrent();

  /// Implements the lifecycle specific to a Future- or Stream-based task.
  Future<void> _execute(int token, AsyncBuildReason reason);

  /// Releases resources owned by the current build when it is stopped or the
  /// task is disposed.
  void _releaseBuildResources() {}

  /// Whether [token] still belongs to the current build.
  bool _isCurrent(int token) => _buildManager.isCurrent(token);

  /// The default [AsyncError.onRetry] callback.
  void _retry() => refresh().ignore();
}

/// The error thrown when a task has neither a `build` callback nor an
/// overridden `build` method.
UnimplementedError _missingBuild(Type taskType) {
  return UnimplementedError(
    '$taskType has no build: pass `build` to the constructor or override '
    'the build method.',
  );
}
