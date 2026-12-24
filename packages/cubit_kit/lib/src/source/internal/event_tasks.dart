import 'dart:async';

import 'package:cubit_kit/src/source/internal/event_task_link.dart';
import 'package:cubit_kit/src/source/internal/handler_run.dart';
import 'package:cubit_kit/src/source/internal/task_error_callback.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:meta/meta.dart';

/// Connects the tasks of one Bloc to its event handlers.
@internal
final class EventTasks<State> {
  /// Creates the tasks of a Bloc with this [_addError].
  EventTasks(this._addError);

  final TaskErrorCallback _addError;

  /// Carries the handler run of the running code.
  final RunZone<State> zone = RunZone();

  final List<EventTaskLink<State>> _links = [];

  bool _isDisposed = false;

  /// Adds the link of a task, which [dispose] disposes.
  void add(EventTaskLink<State> link) {
    _links.add(link);

    // The events that a closing Bloc still handles may create a task.
    if (_isDisposed) link.dispose();
  }

  /// Passes [event] on to the transformer of its handler.
  E deliver<E>(E event) {
    for (final EventTaskLink<State> link in _linksOf(event)) {
      link.onEventDelivered();
    }

    return event;
  }

  /// Runs [handler], which emits through [emit], for [event].
  ///
  /// Without loads, it is done or fails exactly when [handler] does, even at
  /// once. Transformers such as `droppable` depend on that moment.
  FutureOr<void> handle(
    Object? event,
    Emitter<State> emit,
    FutureOr<void> Function() handler,
  ) {
    final HandlerRun<State> run = HandlerRun(emit, reportError: _reportError);
    for (final EventTaskLink<State> link in _linksOf(event)) {
      link.onHandlerStarted(run);
    }

    final FutureOr<void> result;
    try {
      result = zone.run(run, handler);
    } catch (error, stackTrace) {
      return run.fail(error, stackTrace);
    }

    return result is Future<void>
        ? result.then((_) => run.finish(), onError: run.fail)
        : run.finish();
  }

  /// Disposes every task.
  void dispose() {
    _isDisposed = true;
    for (final EventTaskLink<State> link in _links.toList()) {
      link.dispose();
    }
  }

  Iterable<EventTaskLink<State>> _linksOf(Object? event) {
    return _links.where((link) => link.loadEvent == event);
  }

  /// Reports [error] like a Bloc reports the failure of a handler.
  void _reportError(Object error, StackTrace stackTrace) {
    _addError(error, stackTrace);
    Zone.current.handleUncaughtError(error, stackTrace);
  }
}
