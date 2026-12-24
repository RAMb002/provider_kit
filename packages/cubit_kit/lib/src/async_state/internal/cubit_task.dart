part of '../async_cubit.dart';

/// The task of an [AsyncCubit], which shares its lifecycle.
mixin _CubitTask<T> on AsyncTask<T> {
  AsyncCubit<T> get _cubit;

  @override
  void onInitialize() {
    super.onInitialize();
    _cubit.onInitialize();
  }

  /// Goes through the Cubit, so Retry and [ensureLoaded] use its override.
  @override
  Future<void> refresh() => _cubit.refresh();

  /// Refreshes this task itself.
  Future<void> startRefresh() => super.refresh();
}

final class _FutureCubitTask<T> extends FutureTask<T> with _CubitTask<T> {
  _FutureCubitTask(this._cubit, {super.startInitialBuild})
    : super(
        getState: () => _cubit.state,
        setState: _cubit._applyTaskState,
        onError: _cubit._reportFailure,
        loadingMessage: _cubit.loadingMessage,
      );

  @override
  final FutureCubit<T> _cubit;

  @override
  Future<T> build() => _cubit.build();
}

final class _StreamCubitTask<T> extends StreamTask<T> with _CubitTask<T> {
  _StreamCubitTask(this._cubit, {super.startInitialBuild})
    : super(
        getState: () => _cubit.state,
        setState: _cubit._applyTaskState,
        onError: _cubit._reportFailure,
        loadingMessage: _cubit.loadingMessage,
      );

  @override
  final StreamCubit<T> _cubit;

  @override
  Stream<T> build() => _cubit.build();
}
