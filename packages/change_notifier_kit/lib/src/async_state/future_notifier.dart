part of 'async_notifier.dart';

/// A notifier that loads its [AsyncState] from a [Future].
///
/// Override [build] to return the data. Its result becomes [AsyncData], and
/// its failure an [AsyncError] when there is no data yet:
///
/// ```dart
/// class ProductsNotifier extends FutureNotifier<List<Product>> {
///   ProductsNotifier(this.repository);
///
///   final ProductRepository repository;
///   String _query = '';
///
///   @override
///   Future<List<Product>> build() => repository.search(_query);
///
///   void search(String query) {
///     _query = query;
///     rebuild();
///   }
/// }
/// ```
///
/// Show it with the async state widgets:
///
/// ```dart
/// AsyncStateBuilder(
///   source: products,
///   dataBuilder: (context, products, child) => ProductList(products),
/// );
/// ```
///
/// See [AsyncNotifier] for how builds, refreshes, and failures work.
abstract class FutureNotifier<T> extends AsyncNotifier<T> {
  /// Creates a notifier that starts its first build in a microtask.
  ///
  /// - [initialState] defaults to [AsyncLoading] with [loadingMessage], or
  ///   [AsyncInitial] when [startInitialBuild] is `false`.
  /// - [startInitialBuild] set to `false` waits for [refresh] or [rebuild].
  /// - [loadingMessage] is the message of the loading state builds show.
  FutureNotifier({
    super.initialState,
    super.startInitialBuild,
    super.loadingMessage,
  }) : super._();

  /// Loads the data.
  ///
  /// Use [whenOutdated] to cancel work once the build is outdated.
  @protected
  Future<T> build();

  @override
  AsyncTask<T> _createTask(bool startInitialBuild) {
    return FutureTask<T>(
      build: build,
      getState: _readState,
      setState: _applyTaskState,
      onError: _reportTaskError,
      loadingMessage: loadingMessage,
      startInitialBuild: startInitialBuild,
    );
  }
}
