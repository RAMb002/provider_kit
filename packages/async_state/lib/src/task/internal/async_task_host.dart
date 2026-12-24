import 'package:async_state/src/task/async_task.dart';
import 'package:meta/meta.dart';

/// Lets the owner of a task decide when the task may work.
///
/// Some owners can't accept a state at any time. A Bloc, for example, emits
/// only while an event handler runs, so it first adds an event when a retry
/// button calls [AsyncTask.refresh], and lets that event's handler load.
///
/// It isn't part of the public API: packages of this project import it from
/// `src` and attach it with `attachAsyncTaskHost`.
///
@internal
abstract interface class AsyncTaskHost {
  /// Called for every [AsyncTask.startBuild], until the task is disposed.
  ///
  /// Throw an error to reject the call. Otherwise, the task asks for the
  /// first build through [runOperation], in a microtask.
  void onStartBuild();

  /// Called for every [AsyncTask.refresh] and [AsyncTask.rebuild], and for a
  /// first build that [AsyncTask.startBuild] starts, until the task is
  /// disposed.
  ///
  /// The caller receives the returned future. Call [operation] to start the
  /// work, or answer the caller in another way and let the work start later
  /// through a new call to [AsyncTask.refresh] or [AsyncTask.rebuild].
  Future<void> runOperation(
    Future<void> Function() operation, {
    required bool isRebuild,
  });

  /// Whether a load was requested whose work hasn't started yet.
  ///
  /// While it is `true`, no future that [runOperation] returned for work that
  /// didn't start may complete.
  bool get hasPendingLoad;

  /// Whether that load is a rebuild, so the current data is about to be
  /// replaced.
  bool get hasPendingRebuild;

  /// Called when [AsyncTask.ensureLoaded] waits for a load that is already
  /// running.
  void onLoadJoined();

  /// Called when [AsyncTask.ensureLoaded] is about to fail with [error],
  /// because there is no data and nothing is loading it.
  void onDataMissing(StateError error);

  /// Called when a stream was opened and is still active.
  ///
  /// [ended] completes when the stream is done or its build is outdated,
  /// after which it publishes nothing.
  void onStreamStarted(Future<void> ended);
}
