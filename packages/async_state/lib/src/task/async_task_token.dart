import 'package:async_state/src/task/async_task.dart';

/// The work of an [AsyncTask] at the moment the token was captured.
///
/// Capture a token with [AsyncTask.token] before asynchronous work outside
/// `build` that updates the same state, such as loading the next page. The
/// token becomes outdated when the task moves on: after the next refresh,
/// invalidation, rebuild, stop, or disposal.
///
/// Check [isOutdated] after each `await`, before using a result:
///
/// ```dart
/// Future<void> loadNextPage() async {
///   final AsyncTaskToken token = productsTask.token();
///
///   final List<Product> products = await repository.fetchNextPage();
///
///   if (token.isOutdated) return;
///
///   state = AsyncData<List<Product>>(<Product>[...state.data, ...products]);
/// }
/// ```
///
/// The work itself isn't cancelled: it runs to the end, and the check keeps
/// its result from being applied.
///
/// Outdated tokens never become current again.
abstract interface class AsyncTaskToken {
  /// Whether the task has moved on since this token was captured.
  bool get isOutdated;
}
