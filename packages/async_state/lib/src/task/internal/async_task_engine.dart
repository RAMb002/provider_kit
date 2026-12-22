part of '../async_task.dart';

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
    _buildManager.bindOperationInvalidator(_tokenGuard.invalidate);

    scheduleMicrotask(() => _initialize(startInitialBuild));
  }

  final AsyncState<T> Function() _getState;
  final void Function(AsyncState<T> next) _setState;
  final void Function(Object error, StackTrace stackTrace)? _onError;
  final String? _loadingMessage;

  final AsyncBuildManager _buildManager = AsyncBuildManager();

  /// Tracks the validity of tokens captured through [token].
  final GenerationGuard _tokenGuard = GenerationGuard();

  /// A unique Zone key carrying the generation token of a running build.
  final Object _buildZoneKey = Object();

  bool _isDisposed = false;

  @override
  bool get isDisposed => _isDisposed;

  @override
  AsyncState<T> get state => _getState();

  @override
  @protected
  @mustCallSuper
  void onInitialize() {}

  @override
  @mustCallSuper
  Future<void> refresh() {
    if (_isDisposed) return Future<void>.value();

    final Future<void> operation = _buildManager.refresh(_execute);

    // Also support callers that intentionally do not await refresh.
    operation.ignore();

    return operation;
  }

  @override
  @nonVirtual
  Future<void> rebuild() {
    final Future<void> operation = _buildManager.rebuild(_execute);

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
  Future<void> get whenOutdated {
    final Object? generation = Zone.current[_buildZoneKey];

    if (generation is! int) {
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

  /// Calls [onInitialize], then starts the initial build when
  /// [startInitialBuild] is `true`, unless the task was disposed first.
  ///
  /// The initial build starts even when [onInitialize] throws, and the error
  /// is left uncaught.
  void _initialize(bool startInitialBuild) {
    if (_isDisposed) return;

    try {
      onInitialize();
    } finally {
      if (startInitialBuild && !_isDisposed) {
        _buildManager.startInitial(_execute).ignore();
      }
    }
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
    return runZoned(body, zoneValues: <Object?, Object?>{_buildZoneKey: token});
  }

  /// Whether the current code runs inside a build that is no longer current.
  bool _isInOutdatedBuild() {
    final Object? generation = Zone.current[_buildZoneKey];
    return generation is int && !_isCurrent(generation);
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
  /// `onError`.
  void _handleFailure(int token, Object error, StackTrace stackTrace) {
    if (!_isCurrent(token)) return;

    final AsyncState<T> currentState = _getState();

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

/// The error thrown when a task has neither a `build` callback nor an
/// overridden `build` method.
UnimplementedError _missingBuild(Type taskType) {
  return UnimplementedError(
    '$taskType has no build: pass `build` to the constructor or override '
    'the build method.',
  );
}
