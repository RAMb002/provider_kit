import 'dart:async';

import 'package:cubit_kit/src/source/internal/task_error_callback.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:meta/meta.dart';

/// What the running code belongs to: an event handler, or a load that a
/// handler started.
@internal
abstract interface class RunScope<State> {
  /// The run of the handler that emits the states of this code.
  HandlerRun<State> get run;
}

/// Carries the [RunScope] of the running code, also after an `await`.
///
/// Every Bloc has its own, so it never sees the handlers of another Bloc.
@internal
final class RunZone<State> {
  /// What the running code belongs to, or `null` outside event handlers.
  RunScope<State>? get current => Zone.current[this] as RunScope<State>?;

  /// Runs [body] as a part of [scope].
  T run<T>(RunScope<State> scope, T Function() body) {
    return runZoned(body, zoneValues: {this: scope});
  }
}

/// One run of an event handler.
///
/// A Bloc emits only while a handler runs, so a run lasts until the handler
/// and the loads that it started are done.
@internal
final class HandlerRun<State> implements RunScope<State> {
  /// Creates the run of a handler that received [_emitter].
  HandlerRun(this._emitter, {required this._reportError});

  final Emitter<State> _emitter;

  /// Reports a failure that can't end this run.
  final TaskErrorCallback _reportError;

  /// The unfinished loads that keep this run open.
  final Set<Future<void>> _loads = {};

  final Set<Object> _ignoredFailures = Set.identity();
  final List<void Function()> _endCallbacks = [];

  bool _hasEnded = false;

  @override
  HandlerRun<State> get run => this;

  /// Whether the handler and its loads are done.
  bool get hasEnded => _hasEnded;

  /// Whether a transformer cancelled the handler, and its code still runs.
  bool get isCancelled => !_hasEnded && _emitter.isDone;

  /// Whether this run can emit.
  bool get isOpen => !_hasEnded && !_emitter.isDone;

  /// Calls the `emit` of the handler.
  void emit(State state) => _emitter(state);

  /// Keeps this run open until [load] is done.
  ///
  /// The returned future completes then too, even when [load] fails.
  Future<void> hold(Future<void> load) {
    late final Future<void> settled;
    settled = load
        .then<void>((_) {}, onError: _reportUnknown)
        .whenComplete(() => _loads.remove(settled));
    _loads.add(settled);

    return settled;
  }

  /// Doesn't report [error] when the handler fails with it.
  void ignoreFailure(Object error) => _ignoredFailures.add(error);

  /// Calls [callback] when this run ends.
  void onEnd(void Function() callback) => _endCallbacks.add(callback);

  /// Ends this run once its loads are done.
  FutureOr<void> finish() {
    if (_loads.isNotEmpty) return Future.wait(_loads).then((_) => finish());

    _hasEnded = true;
    for (final void Function() callback in _endCallbacks) {
      callback();
    }
  }

  /// Ends this run after its handler failed with [error].
  FutureOr<void> fail(Object error, StackTrace stackTrace) {
    if (_ignoredFailures.contains(error)) return finish();

    // Its loads can keep this run open for long, as those of a stream do.
    // Don't hide the failure until then.
    if (_loads.isNotEmpty) {
      _reportError(error, stackTrace);
      return finish();
    }

    finish();
    Error.throwWithStackTrace(error, stackTrace);
  }

  /// Reports the failure of a load that its task didn't report, such as an
  /// error thrown by `update`.
  void _reportUnknown(Object error, StackTrace stackTrace) {
    if (_ignoredFailures.add(error)) _reportError(error, stackTrace);
  }
}
