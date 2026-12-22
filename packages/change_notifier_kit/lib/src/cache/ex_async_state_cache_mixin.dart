import 'package:async_state/async_state.dart';
import 'package:change_notifier_kit/src/async_state/async_state_notifier.dart';
import 'package:state_core/state_core.dart';

/// Remembers the last state of each kind that an [AsyncStateNotifier] left.
///
/// Use it to keep showing the previous data while a new build loads:
///
/// ```dart
/// class ProductsNotifier extends FutureNotifier<List<Product>>
///     with ExAsyncStateCacheMixin<List<Product>> {
///   // ...
/// }
///
/// AsyncStateBuilder(
///   source: (context) => products,
///   loadingBuilder: (context, details) {
///     final List<Product>? previous = products.exDataStateObject;
///     return previous == null
///         ? const CircularProgressIndicator()
///         : ProductList(previous, isUpdating: true);
///   },
///   dataBuilder: (context, products, child) => ProductList(products),
/// );
/// ```
///
/// The cache is cleared on [clearCache] and on disposal.
mixin ExAsyncStateCacheMixin<T> on AsyncStateNotifier<T> {
  AsyncInitial<T>? _exInitialState;
  AsyncLoading<T>? _exLoadingState;
  AsyncData<T>? _exDataState;
  AsyncError<T>? _exErrorState;

  /// The last [AsyncInitial] state this notifier left.
  AsyncInitial<T>? get exInitialState => _exInitialState;

  /// The last [AsyncLoading] state this notifier left.
  AsyncLoading<T>? get exLoadingState => _exLoadingState;

  /// The last [AsyncData] state this notifier left.
  AsyncData<T>? get exDataState => _exDataState;

  /// The data of [exDataState].
  T? get exDataStateObject => _exDataState?.data;

  /// The last [AsyncError] state this notifier left.
  AsyncError<T>? get exErrorState => _exErrorState;

  @override
  void onChange(StateChange<AsyncState<T>> change) {
    super.onChange(change);

    switch (change.previous) {
      case final AsyncInitial<T> state:
        _exInitialState = state;
      case final AsyncLoading<T> state:
        _exLoadingState = state;
      case final AsyncData<T> state:
        _exDataState = state;
      case final AsyncError<T> state:
        _exErrorState = state;
    }
  }

  /// Forgets every remembered state.
  void clearCache() {
    _exInitialState = null;
    _exLoadingState = null;
    _exDataState = null;
    _exErrorState = null;
  }

  @override
  void dispose() {
    clearCache();
    super.dispose();
  }
}
