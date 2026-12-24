part of '../async_notifier.dart';

/// The task of an [AsyncNotifier], which shares its lifecycle.
mixin _NotifierTask<T> on AsyncTask<T> {
  AsyncNotifier<T> get _notifier;

  @override
  void onInitialize() {
    super.onInitialize();
    _notifier.onInitialize();
  }

  /// Goes through the notifier, so that Retry, [invalidate], and [ensureLoaded]
  /// use its override.
  @override
  Future<void> refresh() => _notifier.refresh();

  /// Refreshes this task itself.
  Future<void> startRefresh() => super.refresh();
}

final class _FutureNotifierTask<T> extends FutureTask<T> with _NotifierTask<T> {
  _FutureNotifierTask(this._notifier)
    : super(
        getState: () => _notifier.state,
        setState: _notifier._applyTaskState,
        onError: _notifier._reportTaskError,
        loadingMessage: _notifier.loadingMessage,
      );

  @override
  final FutureNotifier<T> _notifier;

  @override
  Future<T> build() => _notifier.build();
}

final class _StreamNotifierTask<T> extends StreamTask<T> with _NotifierTask<T> {
  _StreamNotifierTask(this._notifier)
    : super(
        getState: () => _notifier.state,
        setState: _notifier._applyTaskState,
        onError: _notifier._reportTaskError,
        loadingMessage: _notifier.loadingMessage,
      );

  @override
  final StreamNotifier<T> _notifier;

  @override
  Stream<T> build() => _notifier.build();
}
