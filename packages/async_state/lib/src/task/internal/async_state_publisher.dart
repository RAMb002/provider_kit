import 'dart:async';

import 'package:async_state/src/state/async_state.dart';
import 'package:async_state/src/task/internal/async_build_manager.dart';
import 'package:async_state/src/task/internal/async_build_zone.dart';
import 'package:meta/meta.dart';

/// Publishes the states of a task to the owner of the [AsyncState].
///
/// It decides when a build shows loading and what happens with its errors.
/// States of outdated builds are ignored.
///
/// The owner's callbacks run outside any build, except `onError`, which
/// belongs to the build that failed.
@internal
final class AsyncStatePublisher<T> {
  AsyncStatePublisher({
    required this._builds,
    required this._zone,
    required this._getState,
    required this._setState,
    required this._onError,
    required this._onRetry,
    required this._loadingMessage,
  });

  final AsyncBuildManager _builds;
  final AsyncBuildZone _zone;
  final AsyncState<T> Function() _getState;
  final void Function(AsyncState<T> next) _setState;
  final void Function(Object error, StackTrace stackTrace)? _onError;

  /// The retry callback of every published error, always the same one so that
  /// equal errors compare equal.
  final void Function() _onRetry;

  final String? _loadingMessage;

  AsyncState<T> get state => _getState();

  /// Publishes [next], unless the running code belongs to an outdated build.
  void publish(AsyncState<T> next) {
    if (_builds.isDisposed) return;

    final int? token = _zone.currentToken;
    if (token != null && !_builds.isCurrent(token)) return;

    _zone.runOutside(() => _setState(next));
  }

  /// Publishes [next] while the build for [token] is current.
  void publishFor(int token, AsyncState<T> next) {
    if (_builds.isCurrent(token)) _zone.runOutside(() => _setState(next));
  }

  /// Shows loading before a build, unless there is something to keep.
  void showLoading(int token, AsyncBuildReason reason) {
    final AsyncState<T> current = state;

    // Only a rebuild replaces existing data.
    if (current.isData && reason != AsyncBuildReason.rebuild) return;

    // Keep a custom loading state that the owner started with.
    if (current.isLoading && reason == AsyncBuildReason.initial) return;

    final AsyncLoading<T> loading = AsyncLoading<T>(_loadingMessage);
    if (current != loading) publishFor(token, loading);
  }

  /// Publishes the [data] of a stream event.
  ///
  /// If the owner throws, the error is handled like a failure of the stream,
  /// or reported as uncaught when neither the owner nor `onError` would
  /// receive that failure.
  void publishEvent(int token, T data) {
    try {
      publishFor(token, AsyncData<T>(data));
    } catch (error, stackTrace) {
      if (_builds.isCurrent(token) && (_onError != null || !_keepsState)) {
        handleFailure(token, error, stackTrace);
      } else {
        Zone.current.handleUncaughtError(error, stackTrace);
      }
    }
  }

  /// Handles a failure of the build for [token].
  ///
  /// Existing data or an existing error is kept. Without either, the failure
  /// is published as [AsyncError]. It is always passed to `onError`, even
  /// when the owner throws while the state is published.
  void handleFailure(int token, Object error, StackTrace stackTrace) {
    if (!_builds.isCurrent(token)) return;

    if (!_keepsState) {
      try {
        publishFor(token, AsyncError<T>(error, stackTrace, onRetry: _onRetry));
      } catch (ownerError, ownerStackTrace) {
        // The owner replaced or disposed the failing build.
        if (!_builds.isCurrent(token)) rethrow;

        Zone.current.handleUncaughtError(ownerError, ownerStackTrace);
      }
    }

    if (!_builds.isDisposed) _callOnError(token, error, stackTrace);
  }

  /// Handles a failure like [handleFailure], then rethrows it so that callers
  /// that await the build receive it.
  void handleAndRethrow(int token, Object error, StackTrace stackTrace) {
    handleFailure(token, error, stackTrace);

    // The owner and onError can replace or dispose the failing build.
    if (!_builds.isCurrent(token)) return;

    Error.throwWithStackTrace(error, stackTrace);
  }

  /// Whether a failure keeps the current state instead of replacing it.
  bool get _keepsState {
    final AsyncState<T> current = state;
    return current.isData || current.isError;
  }

  /// Calls `onError` as part of the failing build, so that states it publishes
  /// are ignored once that build is outdated.
  void _callOnError(int token, Object error, StackTrace stackTrace) {
    final void Function(Object error, StackTrace stackTrace)? onError =
        _onError;
    if (onError == null) return;

    _zone.runInBuild(token, () {
      try {
        onError(error, stackTrace);
      } catch (callbackError, callbackStackTrace) {
        Zone.current.handleUncaughtError(callbackError, callbackStackTrace);
      }
    });
  }
}
