import 'package:async_state/src/task/async_task.dart';

/// The work of an [AsyncTask] at the moment the token was captured.
///
/// Capture a token with [AsyncTask.token] before asynchronous work outside
/// `build` that updates the same state, such as loading the next page. The
/// token becomes outdated when the task moves on: after a refresh, rebuild,
/// invalidation, or disposal.
///
/// Check [isOutdated] after each `await`, before using a result:
///
/// ```dart
/// Future<void> loadNextPage() async {
///   final AsyncTaskToken token = productsTask.token();
///
///   final List<Product> products = await repository.fetchNextPage(
///     cancelled: token.whenOutdated,
///   );
///
///   if (token.isOutdated) return;
///
///   state = AsyncData<List<Product>>(<Product>[...state.data, ...products]);
/// }
/// ```
///
/// Pass [whenOutdated] to work that can be cancelled, such as a network
/// request, so it stops as soon as the token is outdated.
///
/// Outdated tokens never become current again.
abstract interface class AsyncTaskToken {
  /// Whether the task has moved on since this token was captured.
  bool get isOutdated;

  /// Completes when the task moves on.
  ///
  /// Completes right away when the token is already outdated, and never
  /// completes while it stays current. It never completes with an error.
  Future<void> get whenOutdated;
}
