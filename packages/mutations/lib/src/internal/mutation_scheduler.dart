import 'dart:collection';

import 'package:meta/meta.dart';
import 'package:mutations/src/internal/mutation_execution.dart';
import 'package:mutations/src/mutation.dart';

/// Decides when the executions of a [Mutation] start, according to its
/// [MutationConcurrency].
///
/// It only tracks executions. Running them, publishing states, calling
/// callbacks, and completing results remain the responsibilities of
/// [Mutation].
@internal
final class MutationScheduler<T> {
  /// Creates a scheduler that applies [policy].
  MutationScheduler(MutationConcurrency policy) : _policy = policy;

  final MutationConcurrency _policy;

  /// The executions that started and haven't completed.
  final Set<MutationExecution<T>> _active = <MutationExecution<T>>{};

  /// The executions waiting to start under [MutationConcurrency.queue].
  Queue<MutationExecution<T>> _queue = Queue<MutationExecution<T>>();

  /// The newest execution under [MutationConcurrency.latestOnly], which
  /// replaces the previous one.
  MutationExecution<T>? _latest;

  /// Whether any execution is active or queued.
  bool get hasPendingExecutions => _active.isNotEmpty || _queue.isNotEmpty;

  /// Decides whether [execution] starts now, waits in the queue, or is
  /// ignored.
  ScheduleDecision schedule(MutationExecution<T> execution) {
    switch (_policy) {
      case MutationConcurrency.parallel:
        break;

      case MutationConcurrency.latestOnly:
        _latest?.ignore(MutationIgnoreReason.replaced);
        _latest = execution;

      case MutationConcurrency.ignoreIfBusy:
        if (_active.isNotEmpty) {
          execution.ignore(MutationIgnoreReason.busy);
          return ScheduleDecision.ignore;
        }

      case MutationConcurrency.queue:
        if (_active.isNotEmpty) {
          _queue.addLast(execution);
          return ScheduleDecision.wait;
        }
    }

    _active.add(execution);
    return ScheduleDecision.start;
  }

  /// Marks [execution] as completed, and returns the queued execution that
  /// starts next, if any.
  MutationExecution<T>? complete(MutationExecution<T> execution) {
    if (!_active.remove(execution)) return null;

    if (identical(_latest, execution)) _latest = null;

    if (_active.isNotEmpty || _queue.isEmpty) return null;

    final MutationExecution<T> next = _queue.removeFirst();
    _active.add(next);
    return next;
  }

  /// Ignores the active executions whose outcomes aren't committed for
  /// [reason], and removes the queued ones.
  ///
  /// Active executions keep a reason they already have. Returns the removed
  /// executions, so that [Mutation] can complete them.
  Queue<MutationExecution<T>> invalidate(MutationIgnoreReason reason) {
    for (final MutationExecution<T> execution in _active) {
      execution.ignore(reason);
    }
    _latest = null;

    final Queue<MutationExecution<T>> queued = _queue;
    _queue = Queue<MutationExecution<T>>();
    return queued;
  }
}

/// What [MutationScheduler.schedule] decided for an execution.
@internal
enum ScheduleDecision {
  /// The execution starts now.
  start,

  /// The execution waits in the queue.
  wait,

  /// The execution never starts.
  ignore,
}
