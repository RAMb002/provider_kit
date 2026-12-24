import 'package:async_state/async_state.dart';
import 'package:cubit_kit/src/source/bloc_source_mixin.dart';
import 'package:cubit_kit/src/source/internal/bloc_resources_mixin.dart';
import 'package:cubit_kit/src/source/internal/task_error_callback.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:meta/meta.dart';
import 'package:mutations/mutations.dart';
import 'package:rate_kit/rate_kit.dart';
import 'package:state_core/state_core.dart' show DisposableDisposeWith;

/// A [Cubit] that the state widgets can listen to, and that creates and
/// disposes its own resources.
///
/// It works like any [Cubit], and adds [mutation], [mutationGroup],
/// [futureTask], [streamTask], [debounce], and [throttle]. Everything they
/// create is disposed when the Cubit closes:
///
/// ```dart
/// class CartCubit extends SourceCubit<List<Product>> {
///   CartCubit(this.repository) : super(const []);
///
///   final CartRepository repository;
///
///   late final Mutation<void> checkoutMutation = mutation();
///
///   void add(Product product) => emit([...state, product]);
///
///   Future<void> checkout() async {
///     await checkoutMutation.run(() => repository.checkout(state));
///   }
/// }
/// ```
///
/// To dispose something you create yourself, such as a subscription, call
/// `disposeWith(this)` on it.
///
/// Extend `FutureCubit` or `StreamCubit` instead when the whole state is
/// loaded.
abstract class SourceCubit<State> extends Cubit<State>
    with BlocSourceMixin<State>, BlocResourcesMixin<State> {
  /// Creates a Cubit that starts with the given state.
  SourceCubit(super.initialState);

  late final Debounce _sharedDebounce = debounce();
  late final Throttle _sharedThrottle = throttle();

  /// Creates a [Mutation] that is disposed when this closes.
  ///
  /// ```dart
  /// late final Mutation<void> saveMutation = mutation();
  ///
  /// Future<void> save(Product product) {
  ///   return saveMutation.run(() => repository.save(product));
  /// }
  /// ```
  ///
  /// {@template cubit_kit.source_cubit.mutation}
  /// Uses the [MutationConcurrency] set with `CubitKit.configure` by default.
  /// Set [concurrency] to override it for this mutation.
  /// {@endtemplate}
  @protected
  Mutation<T> mutation<T>({MutationConcurrency? concurrency}) {
    return Mutation<T>(concurrency: concurrency).disposeWith(this);
  }

  /// Creates a [MutationGroup] that is disposed when this closes.
  ///
  /// Use it when the same operation runs for several items, and each needs a
  /// state of its own:
  ///
  /// ```dart
  /// late final MutationGroup<void> deleteMutations = mutationGroup();
  ///
  /// Future<void> delete(Product product) {
  ///   return deleteMutations(product.id).run(
  ///     () => repository.delete(product),
  ///   );
  /// }
  /// ```
  ///
  /// {@template cubit_kit.source_cubit.mutation_group}
  /// Uses the [MutationConcurrency] set with `CubitKit.configure` by default.
  /// Set [concurrency] to override it for this group. It applies to each key
  /// separately.
  /// {@endtemplate}
  @protected
  MutationGroup<T> mutationGroup<T>({
    Set<KeepAliveState> keepAliveStates = const {},
    MutationConcurrency? concurrency,
  }) {
    return MutationGroup<T>(
      keepAliveStates: keepAliveStates,
      concurrency: concurrency,
    ).disposeWith(this);
  }

  /// Creates a [FutureTask] that loads one part of the state, and is disposed
  /// when this closes.
  ///
  /// [getState] and [setState] read and write that part:
  ///
  /// ```dart
  /// class ShopCubit extends SourceCubit<ShopState> {
  ///   ShopCubit(this.repository) : super(const ShopState()) {
  ///     productsTask.refresh();
  ///   }
  ///
  ///   final ProductRepository repository;
  ///
  ///   late final FutureTask<List<Product>> productsTask = futureTask(
  ///     build: () => repository.fetchProducts(state.category),
  ///     getState: () => state.products,
  ///     setState: (products) => emit(state.copyWith(products: products)),
  ///   );
  ///
  ///   void selectCategory(Category category) {
  ///     emit(state.copyWith(category: category));
  ///     productsTask.rebuild();
  ///   }
  /// }
  /// ```
  ///
  /// {@template cubit_kit.source_cubit.task}
  /// - [loadingMessage] is the message of the loading states it sets.
  /// - [startInitialBuild] loads right after the task is created. A
  ///   `late final` field creates its task on first use, so call `refresh()`
  ///   in the constructor, as above, to load with the Cubit.
  /// - Every failed load is passed to [addError], and then to [onError].
  /// {@endtemplate}
  @protected
  FutureTask<T> futureTask<T>({
    required Future<T> Function() build,
    required AsyncState<T> Function() getState,
    required void Function(AsyncState<T> next) setState,
    void Function(Object error, StackTrace stackTrace)? onError,
    String? loadingMessage,
    bool startInitialBuild = true,
  }) {
    return FutureTask<T>(
      build: build,
      getState: getState,
      setState: setState,
      onError: reportTaskErrors(addError, onError),
      loadingMessage: loadingMessage,
      startInitialBuild: startInitialBuild,
    ).disposeWith(this);
  }

  /// Creates a [StreamTask] that loads one part of the state, and is disposed
  /// when this closes.
  ///
  /// It works like [futureTask], with a [build] that returns a [Stream].
  ///
  /// {@macro cubit_kit.source_cubit.task}
  @protected
  StreamTask<T> streamTask<T>({
    required Stream<T> Function() build,
    required AsyncState<T> Function() getState,
    required void Function(AsyncState<T> next) setState,
    void Function(Object error, StackTrace stackTrace)? onError,
    String? loadingMessage,
    bool startInitialBuild = true,
  }) {
    return StreamTask<T>(
      build: build,
      getState: getState,
      setState: setState,
      onError: reportTaskErrors(addError, onError),
      loadingMessage: loadingMessage,
      startInitialBuild: startInitialBuild,
    ).disposeWith(this);
  }

  /// Creates a [Debounce] that is disposed when this closes.
  ///
  /// ```dart
  /// late final Debounce saveDebounce = debounce(
  ///   duration: const Duration(seconds: 1),
  /// );
  ///
  /// void editNote(String text) {
  ///   emit(text);
  ///   saveDebounce.run(() => repository.save(text));
  /// }
  /// ```
  ///
  /// Use [debounceRun] when you don't need the [Debounce] itself.
  @protected
  Debounce debounce({
    Duration duration = const Duration(milliseconds: 300),
    bool leading = false,
    bool? trailing,
    Duration? maxWait,
  }) {
    final Debounce debounce = Debounce(
      duration: duration,
      leading: leading,
      trailing: trailing,
      maxWait: maxWait,
    );
    ownResource(debounce.dispose);

    return debounce;
  }

  /// Runs [operation] once the calls have stopped for [duration], 300
  /// milliseconds by default.
  ///
  /// ```dart
  /// void search(String query) => debounceRun(() => _search(query));
  /// ```
  ///
  /// Calls with the same [key], or without one, replace each other. Different
  /// keys are independent. A waiting operation is dropped when this closes.
  @protected
  void debounceRun(
    void Function() operation, {
    Object? key,
    Duration? duration,
  }) {
    _sharedDebounce.run(operation, key: key, duration: duration);
  }

  /// Creates a [Throttle] that is disposed when this closes.
  ///
  /// ```dart
  /// late final Throttle likeThrottle = throttle(
  ///   duration: const Duration(seconds: 1),
  /// );
  /// ```
  ///
  /// Use [throttleRun] when you don't need the [Throttle] itself.
  @protected
  Throttle throttle({
    Duration duration = const Duration(milliseconds: 300),
    bool? leading,
    bool trailing = false,
  }) {
    final Throttle throttle = Throttle(
      duration: duration,
      leading: leading,
      trailing: trailing,
    );
    ownResource(throttle.dispose);

    return throttle;
  }

  /// Runs [operation] at most once every 300 milliseconds, and drops the
  /// calls in between.
  ///
  /// ```dart
  /// void like() => throttleRun(repository.like);
  /// ```
  ///
  /// Calls with the same [key], or without one, share the limit. Different
  /// keys are independent.
  @protected
  void throttleRun(void Function() operation, {Object? key}) {
    _sharedThrottle.run(operation, key: key);
  }
}
