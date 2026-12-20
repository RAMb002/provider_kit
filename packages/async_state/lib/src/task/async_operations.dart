import 'package:async_state/src/task/async_task.dart';
import 'package:async_state/src/task/internal/combined_async_operations.dart';

/// The operations that reload an asynchronous state: [refresh], [rebuild],
/// and [invalidate].
///
/// Every [AsyncTask] is an [AsyncOperations]. Expose a task through this
/// interface when other code should be able to reload its state, but not to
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
  /// - [refresh] and [rebuild] start every operation together, then wait for
  ///   all of them. If any fail, the returned future fails with the first
  ///   failure in list order, with its original stack trace. Every operation
  ///   still runs, even after an earlier one fails.
  /// - [invalidate] invalidates every operation, in order.
  ///
  /// [operations] is copied, so later changes to it don't affect the result.
  /// Combining an empty list gives operations that do nothing.
  ///
  /// The result is an [AsyncOperations] too, so it can be exposed or
  /// combined again like any task. It has no `dispose`: each owner still
  /// disposes its own tasks.
  factory AsyncOperations.combine(Iterable<AsyncOperations> operations) {
    return CombinedAsyncOperations(operations);
  }

  /// Reloads the state using the current inputs.
  ///
  /// Existing data stays available while reloading.
  Future<void> refresh();

  /// Reloads the state after its inputs changed.
  ///
  /// Existing data is replaced by a loading state, because it may no longer
  /// match the new inputs.
  Future<void> rebuild();

  /// Makes the work in progress outdated, without starting new work.
  ///
  /// Results of outdated work are ignored.
  void invalidate();
}
