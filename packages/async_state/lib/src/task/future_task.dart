part of 'async_task.dart';

/// {@template async_state.future_task.basic_usage}
/// A task that loads data through a [Future].
///
/// `build` loads data for the current inputs. The task manages loading,
/// data, and error states, along with refreshes and rebuilds, and publishes
/// them through `setState`.
///
/// ### Basic Usage
///
/// ```dart
/// AsyncState<List<Product>> state = const AsyncLoading<List<Product>>();
///
/// late final FutureTask<List<Product>> productsTask =
///     FutureTask<List<Product>>(
///       build: () => repository.fetchProducts(),
///       getState: () => state,
///       setState: (AsyncState<List<Product>> next) => state = next,
///     );
///
/// productsTask.startBuild();
///
/// // When the task is no longer needed:
/// productsTask.dispose();
/// ```
/// {@endtemplate}
///
/// {@template async_state.future_task.default_behaviour}
/// ### Default behavior
///
/// The task publishes the value returned by `build` automatically:
///
/// - A successful result becomes [AsyncData], including an empty collection.
/// - A failure transitions to [AsyncError] when no usable data is available.
///
/// The first state can be [AsyncData] when data is already available.
/// {@endtemplate}
///
/// {@template async_state.future_task.state_messages}
/// ### State messages
///
/// You can provide an optional `loadingMessage` through the constructor to
/// configure the message of loading states published by this task.
///
/// The message is state metadata. It may contain literal text or an
/// application-defined localization key; this package does not interpret it.
/// {@endtemplate}
///
/// {@template async_state.future_task.about}
/// ### Load cached data on startup
///
/// You can publish cached data while waiting for a fresh result. Publish the
/// cached value through [publish], then return the remote result:
///
/// ```dart
/// late final FutureTask<List<Product>> productsTask =
///     FutureTask<List<Product>>(
///       build: () async {
///         try {
///           final List<Product>? cached = await cache.readProducts();
///
///           if (cached != null) {
///             productsTask.publish(AsyncData<List<Product>>(cached));
///           }
///         } catch (_) {
///           // Cache is optional. Continue to the remote request.
///         }
///
///         return repository.fetchProducts();
///       },
///       getState: () => state,
///       setState: (AsyncState<List<Product>> next) => state = next,
///     );
/// ```
///
/// When the remote request succeeds, the task publishes its returned result
/// as the final state. You don't need to publish it yourself.
///
/// If the remote request fails after cached data has been published, the
/// existing [AsyncData] is preserved by default. If no usable data is
/// available, the task publishes [AsyncError].
///
/// If you want a remote failure to replace cached data with an error state,
/// publish an [AsyncError] explicitly before rethrowing the error:
///
/// ```dart
/// try {
///   return await repository.fetchProducts();
/// } catch (error, stackTrace) {
///   productsTask.publish(AsyncError<List<Product>>(error, stackTrace));
///   Error.throwWithStackTrace(error, stackTrace);
/// }
/// ```
///
/// States published through [publish] inside `build` take effect immediately
/// and can override the default state policy. They are protected against
/// outdated builds: if the build is replaced, stopped, or disposed, they
/// are ignored. When the build succeeds, its returned value becomes the final
/// state.
///
/// Setting the state directly is not protected against outdated builds. Use
/// [publish] inside `build`.
///
/// Handle cache errors inside `build` when the cache is optional and a cache
/// failure shouldn't prevent the remote request from running.
///
/// ### Refresh data
///
/// Call [refresh] to run `build` again using the current inputs:
///
/// ```dart
/// try {
///   await productsTask.refresh();
/// } catch (error, stackTrace) {
///   // The refresh failed, but existing usable data may remain available.
/// }
/// ```
///
/// When [AsyncData] is available, it remains visible while refreshing. If the
/// refresh fails, existing data is preserved by default, but an explicitly
/// awaited [refresh] still throws the original failure with its stack trace.
///
/// Without usable data, the task publishes [AsyncLoading] while loading and
/// transitions to [AsyncError] if the operation fails.
///
/// If valid build work is already running, [refresh] joins that operation.
/// If the operation becomes outdated while [refresh] is waiting, it follows
/// the replacement operation.
///
/// Since `build` can publish intermediate states through [publish], [refresh]
/// follows the state transitions defined by your `build`. Published states
/// can override the default refresh behavior, including preserving existing
/// data while refreshing.
///
/// ### Rebuild when inputs change
///
/// Call [rebuild] when an input used by `build` changes, such as a query or
/// filter:
///
/// ```dart
/// String query = '';
///
/// late final FutureTask<List<Product>> productsTask =
///     FutureTask<List<Product>>(
///       build: () => repository.fetchProducts(query: query),
///       getState: () => state,
///       setState: (AsyncState<List<Product>> next) => state = next,
///     );
///
/// void search(String value) {
///   query = value;
///   productsTask.rebuild();
/// }
/// ```
///
/// Calling [rebuild] reruns `build` with the latest inputs. The previous build
/// becomes outdated, and its stale published states and results are ignored.
/// The underlying asynchronous work isn't necessarily cancelled.
///
/// A rebuild clears the previous data when it starts because the data may no
/// longer match the updated inputs.
///
/// Multiple rebuild requests made before a scheduled rebuild starts are
/// coalesced into a single operation using the latest inputs.
///
/// If a build is superseded while a caller is awaiting [rebuild], the returned
/// future follows the replacement operation rather than waiting for the
/// outdated operation to finish. Errors from outdated operations are ignored;
/// an error from the current relevant operation is propagated with its
/// original stack trace.
///
/// ### Reload after a change
///
/// Call [invalidate] after a change, such as saving an item. It replaces a
/// build that is already running, which may have read the data before the
/// change, and keeps existing data until the new data arrives:
///
/// ```dart
/// Future<void> addProduct(Product product) async {
///   await repository.addProduct(product);
///   await productsTask.invalidate();
/// }
/// ```
///
/// ### Stop the current build
///
/// Call [stopBuild] to stop the current build without starting a replacement:
///
/// ```dart
/// void cancelSearch() {
///   productsTask.stopBuild();
/// }
/// ```
///
/// Any pending or running build becomes outdated, and its returned result and
/// published states are ignored. The underlying Future isn't cancelled by the
/// task: it may continue executing.
///
/// If an operation is awaiting [refresh] or [rebuild] when the build is
/// stopped, its waiting future completes normally. This does not guarantee
/// that new data was loaded.
///
/// [stopBuild] doesn't change the state. To reset it, set it to
/// [AsyncInitial] yourself.
///
/// Call [startBuild] or [refresh] to load again with the current inputs, or
/// [rebuild] when the inputs changed.
/// {@endtemplate}
///
/// {@template async_state.future_task.reusable_tasks}
/// ### Reusable tasks
///
/// Extend [FutureTask] to reuse the same task in several features. Pass the
/// task's inputs as constructor parameters and override [build]:
///
/// ```dart
/// class ProductsTask extends FutureTask<List<Product>> {
///   ProductsTask({
///     required this.repository,
///     required this.cache,
///     required this.categoryId,
///     required super.getState,
///     required super.setState,
///   });
///
///   final ProductRepository repository;
///   final ProductCache cache;
///   final String categoryId;
///
///   @override
///   Future<List<Product>> build() async {
///     final List<Product>? cached = await cache.readProducts(categoryId);
///
///     if (cached != null) publish(AsyncData<List<Product>>(cached));
///
///     return repository.fetchProducts(categoryId: categoryId);
///   }
/// }
/// ```
///
/// [startBuild] starts the first build in a microtask, so [build] can safely
/// use the values that the subclass constructor sets.
/// {@endtemplate}
///
/// {@macro async_state.async_task.ownership}
///
/// {@macro async_state.async_task.constructor_options}
///
/// {@macro async_state.async_task.error_handling}
///
/// {@macro async_state.async_task.outdated_work}
class FutureTask<T> extends _AsyncTaskEngine<T> {
  /// {@macro async_state.future_task.basic_usage}
  /// {@macro async_state.async_task.constructor_options}
  /// {@macro async_state.future_task.default_behaviour}
  /// {@macro async_state.future_task.state_messages}
  FutureTask({
    this._build,
    required super.getState,
    required super.setState,
    super.onError,
    super.loadingMessage,
  });

  /// The `build` callback passed to the constructor, if any.
  final Future<T> Function()? _build;

  /// Loads data for the current inputs.
  ///
  /// By default, calls the `build` callback passed to the constructor.
  /// Subclasses can override this method instead of passing a callback. Inside
  /// it, [publish] intermediate states, such as cached data; the task
  /// publishes the returned result automatically.
  ///
  /// The task calls this method; don't call it directly.
  ///
  /// Throws an [UnimplementedError] when no callback was passed and the
  /// method is not overridden. The failure is handled like any other build
  /// failure.
  @visibleForOverriding
  Future<T> build() {
    final Future<T> Function()? build = _build;
    if (build == null) throw _missingBuild(runtimeType);

    return build();
  }

  @override
  Future<void> _execute(int token, AsyncBuildReason reason) async {
    if (!_isCurrent(token)) return;

    try {
      _publisher.showLoading(token, reason);

      // The owner can synchronously replace or dispose the build.
      if (!_isCurrent(token)) return;

      // The build's generation follows its asynchronous execution, including
      // states published after await.
      final T result = await _zone.runInBuild(token, build);

      _publisher.publishFor(token, AsyncData<T>(result));
    } catch (error, stackTrace) {
      _publisher.handleAndRethrow(token, error, stackTrace);
    }
  }
}
