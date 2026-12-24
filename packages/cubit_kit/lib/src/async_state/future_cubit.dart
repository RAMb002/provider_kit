part of 'async_cubit.dart';

/// A Cubit that loads its [AsyncState] from a [Future].
///
/// Override [build] to return the data. Its result becomes [AsyncData], and
/// its failure an [AsyncError] when there is no data yet:
///
/// ```dart
/// class ProductsCubit extends FutureCubit<List<Product>> {
///   ProductsCubit(this.repository);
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
///   source: (context) => context.source<ProductsCubit>(),
///   dataBuilder: (context, products, child) => ProductList(products),
/// );
/// ```
///
/// See [AsyncCubit] for how builds, refreshes, and failures work.
abstract class FutureCubit<T> extends AsyncCubit<T> {
  /// Creates a Cubit that starts its first build in a microtask.
  ///
  /// - [initialState] defaults to [AsyncLoading] with [loadingMessage], or
  ///   [AsyncInitial] when [startInitialBuild] is `false`.
  /// - [startInitialBuild] set to `false` waits for [refresh] or [rebuild].
  /// - [loadingMessage] is the message of the loading state builds show.
  FutureCubit({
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
  _CubitTask<T> _createTask(bool startInitialBuild) {
    return _FutureCubitTask<T>(this, startInitialBuild: startInitialBuild);
  }
}
