import 'package:async_state/src/task/async_task.dart';
import 'package:async_state/src/task/internal/combined_async_operations.dart';

/// The operations that load an asynchronous state.
///
/// - [startBuild] starts loading, and [stopBuild] stops it.
/// - [refresh], [invalidate], and [rebuild] load again.
///
/// Every [AsyncTask] is an [AsyncOperations]. Expose a task through this
/// interface when other code should be able to load its state, but not to
/// publish states or dispose the task:
///
/// ```dart
/// AsyncOperations get products => productsTask;
/// ```
///
/// Use [AsyncOperations.combine] to reload several tasks together.
abstract interface class AsyncOperations {
  /// Combines [operations] into one, so they can be reloaded together:
  ///
  /// ```dart
  /// final AsyncOperations dashboard = AsyncOperations.combine(
  ///   <AsyncOperations>[moviesTask, profileTask, statsTask],
  /// );
  ///
  /// await dashboard.refresh();
  /// ```
  ///
  /// - [refresh], [invalidate], and [rebuild] start every operation together,
  ///   then wait for all of them. If any fail, the returned future fails with
  ///   the first failure in list order, with its original stack trace. Every
  ///   operation still runs, even after an earlier one fails.
  /// - [startBuild] and [stopBuild] start and stop every operation, in order.
  ///
  /// [operations] is copied, so later changes to it don't affect the result.
  /// Combining an empty list gives operations that do nothing.
  ///
  /// The result is an [AsyncOperations] too, so you can use it like a single
  /// task, or combine it again. It doesn't dispose the tasks, so dispose each
  /// of them yourself.
  factory AsyncOperations.combine(Iterable<AsyncOperations> operations) {
    return CombinedAsyncOperations(operations);
  }

  /// Starts loading, unless it has already started.
  void startBuild();

  /// Reloads the state using the current inputs.
  ///
  /// Joins a load that is already running. Existing data stays available while
  /// reloading.
  Future<void> refresh();

  /// Marks the data as out of date and loads it again.
  ///
  /// Call it after a change, such as saving an item. It replaces a load that
  /// is already running, which may have read the data before the change.
  /// Existing data stays available while reloading.
  Future<void> invalidate();

  /// Reloads the state after its inputs changed.
  ///
  /// Existing data is replaced by a loading state, because it may no longer
  /// match the new inputs.
  Future<void> rebuild();

  /// Stops loading, until it is started again.
  ///
  /// The results of the stopped work are ignored, and the state stays as it is.
  void stopBuild();
}
