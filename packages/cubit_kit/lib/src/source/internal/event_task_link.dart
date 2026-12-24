// The hook of async_state that lets packages of this project control a task.
// ignore_for_file: implementation_imports, invalid_use_of_internal_member

import 'dart:async';

import 'package:async_state/async_state.dart';
import 'package:async_state/src/task/async_task.dart'
    show abandonAsyncTaskBuild, attachAsyncTaskHost;
import 'package:async_state/src/task/internal/async_task_host.dart';
import 'package:cubit_kit/src/source/internal/handler_run.dart';
import 'package:meta/meta.dart';

/// Lets a task of a Bloc load, and emit its states, only in event handlers.
///
/// - A load requested in a handler starts at once, and keeps the handler open
///   until it is done.
/// - A load requested in a handler that a transformer cancelled is ignored,
///   like the states that such a handler emits.
/// - A load requested anywhere else, such as by a retry button, adds
///   [loadEvent]. The next handler that uses the task starts it.
@internal
final class EventTaskLink<State> implements AsyncTaskHost {
  /// Creates the link of a task. Pass the task to [connect].
  EventTaskLink(
    this._zone, {
    required this.loadEvent,
    required this.addLoadEvent,
  });

  final RunZone<State> _zone;

  /// The event whose handler loads the task.
  final Object? loadEvent;

  /// Adds [loadEvent] to the Bloc.
  final void Function() addLoadEvent;

  late final AsyncTask<Object?> _task;

  /// The handler runs that use the task, the newest last.
  final Set<HandlerRun<State>> _runs = {};

  /// The loads requested outside a handler that haven't started yet.
  final List<_LoadRequest> _requests = [];

  /// Whether a requested rebuild hasn't started yet.
  bool _needsRebuild = false;

  /// Completes when the latest load is done, even when it fails.
  Future<void>? _latestLoad;

  /// The newest run that can still emit.
  HandlerRun<State>? get _openRun {
    return _runs.where((run) => run.isOpen).lastOrNull;
  }

  /// The request whose [loadEvent] is still on its way to a handler.
  _LoadRequest? get _queuedRequest {
    final _LoadRequest? latest = _requests.lastOrNull;
    return latest == null || latest.isHandled ? null : latest;
  }

  bool get _isInCancelledHandler {
    final RunScope<State>? scope = _zone.current;
    return scope is HandlerRun<State> && scope.isCancelled;
  }

  /// Takes control of [task], which must not have started a load.
  void connect(AsyncTask<Object?> task) {
    _task = task;
    attachAsyncTaskHost(task, this);
  }

  /// Emits the state that [next] returns, in the handler that the running code
  /// belongs to.
  void emit(State Function() next) {
    final RunScope<State>? scope = _zone.current;
    if (scope == null) {
      throw StateError(
        'publish() was called outside an event handler. A Bloc emits only '
        'while a handler runs: add an event, and publish in its handler.',
      );
    }

    if (scope.run.isCancelled &&
        scope is _LoadScope<State> &&
        identical(scope.link, this)) {
      // No handler is left to emit the state of this load, so load again.
      abandonAsyncTaskBuild(_task);
      _requestLoad(isRebuild: scope.isRebuild);
      return;
    }

    scope.run.emit(next());
  }

  /// Called when a load failed with [error], which the task reports.
  void onLoadFailed(Object error) {
    for (final HandlerRun<State> run in _runs) {
      run.ignoreFailure(error);
    }
  }

  @override
  void onStartBuild() {
    if (!(_zone.current?.run.isOpen ?? false)) return;

    throw StateError(
      'startBuild() was called in an event handler. It loads only once, so the '
      'handler would do nothing for a retry. Call refresh() instead.',
    );
  }

  @override
  Future<void> runOperation(
    Future<void> Function() operation, {
    required bool isRebuild,
  }) {
    if (_isInCancelledHandler) return _latestLoad ?? Future.value();

    final RunScope<State>? scope = _zone.current;
    if (scope == null || !scope.run.isOpen) {
      return _requestLoad(isRebuild: isRebuild);
    }

    final bool isReplaced = _needsRebuild && !isRebuild;
    _needsRebuild = false;
    if (isReplaced) return _task.rebuild();

    final HandlerRun<State> run = scope.run;
    _use(run);
    final Future<void> load = _zone.run(
      _LoadScope(this, isRebuild: isRebuild, outer: scope),
      operation,
    );
    final Future<void> settled = run.hold(load);
    _latestLoad = settled;

    for (final _LoadRequest request in _requests) {
      request.complete(settled);
    }
    _requests.clear();

    return load;
  }

  @override
  bool get hasPendingLoad => _requests.isNotEmpty && !_isInCancelledHandler;

  @override
  bool get hasPendingRebuild => _needsRebuild && hasPendingLoad;

  @override
  void onLoadJoined() {
    final HandlerRun<State>? run = _zone.current?.run;
    if (run != null) _use(run);
  }

  @override
  void onDataMissing(StateError error) {
    final HandlerRun<State>? run = _zone.current?.run;
    if (run == null) return;

    // A handler that was cancelled, also by closing the Bloc, stops here.
    if (run.isCancelled || _task.isDisposed) run.ignoreFailure(error);
  }

  @override
  void onStreamStarted(Future<void> ended) {
    // A build always belongs to the handler that started it.
    _zone.current!.run.hold(ended);
  }

  /// Called when [loadEvent] reaches the transformer of its handler.
  void onEventDelivered() {
    final _LoadRequest? request = _queuedRequest;
    if (request == null) return;

    // A transformer starts the handler at once, unless it drops the event.
    scheduleMicrotask(() {
      if (!request.isHandled) _giveUp(request);
    });
  }

  /// Called when [run], a handler of [loadEvent], starts.
  void onHandlerStarted(HandlerRun<State> run) {
    final _LoadRequest? request = _queuedRequest;
    if (request == null) return;

    request.isHandled = true;
    // The handler may decide not to load.
    run.onEnd(() => _giveUp(request));
  }

  /// Disposes the task, and releases every caller that waits for a load.
  void dispose() {
    _task.dispose();
    for (final _LoadRequest request in _requests) {
      request.complete();
    }
    _requests.clear();
  }

  void _use(HandlerRun<State> run) {
    _runs
      ..removeWhere((run) => run.hasEnded)
      ..add(run);
  }

  Future<void> _requestLoad({required bool isRebuild}) {
    _LoadRequest? request = _queuedRequest;
    if (request == null) {
      addLoadEvent();
      request = _LoadRequest();
      _requests.add(request);
    }
    if (isRebuild) _needsRebuild = true;

    return request.done;
  }

  /// Lets the callers of [request] wait for the load that comes closest.
  void _giveUp(_LoadRequest request) {
    if (!_requests.remove(request)) return;

    request.complete(_requests.lastOrNull?.done ?? _latestLoad);
  }
}

/// The code of one load of a task, such as its `build`.
final class _LoadScope<State> implements RunScope<State> {
  _LoadScope(this.link, {required this.isRebuild, required this._outer});

  /// The link of the task.
  final EventTaskLink<State> link;

  final bool isRebuild;

  /// What the code that started the load belongs to.
  final RunScope<State> _outer;

  /// The run that started the load. When a transformer has cancelled it,
  /// another open run that uses the task takes over.
  @override
  HandlerRun<State> get run {
    final HandlerRun<State> run = _outer.run;
    return run.isCancelled ? link._openRun ?? run : run;
  }
}

/// A load that was requested outside an event handler.
final class _LoadRequest {
  final Completer<void> _completer = Completer();

  /// Whether a handler has received its load event.
  bool isHandled = false;

  /// Completes when the load is done, even when it fails.
  Future<void> get done => _completer.future;

  void complete([Future<void>? load]) => _completer.complete(load);
}
