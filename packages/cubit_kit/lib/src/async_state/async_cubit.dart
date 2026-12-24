import 'package:async_state/async_state.dart';
import 'package:cubit_kit/src/source/source_cubit.dart';
import 'package:meta/meta.dart';

part 'future_cubit.dart';
part 'internal/cubit_task.dart';
part 'stream_cubit.dart';

/// The shared base of [FutureCubit] and [StreamCubit]: a Cubit that loads its
/// own [AsyncState] by running a `build`.
///
/// Extend [FutureCubit] or [StreamCubit]. Use this type for mixins and code
/// that work with both, such as refreshing every failed Cubit when the device
/// is back online:
///
/// ```dart
/// mixin RefreshWhenOnline<T> on AsyncCubit<T> {
///   @override
///   void onInitialize() {
///     super.onInitialize();
///     connectivity.onlineChanges.listen(_onOnlineChanged).disposeWith(this);
///   }
///
///   void _onOnlineChanged(bool isOnline) {
///     if (isOnline && state.isError) refresh();
///   }
/// }
/// ```
///
/// ### Builds
///
/// - The initial build starts in a microtask, right after [onInitialize],
///   unless `startInitialBuild` is `false`.
/// - [refresh] runs the build again and keeps the current data while it
///   loads. It joins a build that is already running.
/// - [invalidate] also keeps the current data, but replaces a build that is
///   already running. Call it after a change, such as saving an item.
/// - [rebuild] replaces the current build and shows loading. Call it when an
///   input of the build changes.
/// - [stopBuild] stops the current build, and [startBuild] starts loading
///   again.
///
/// A failure becomes an [AsyncError] with a retry only when there is no data
/// and no error yet. Otherwise the state stays as it is. Either way, the
/// failure is passed to [addError], so [onError] and `Bloc.observer` receive
/// it.
///
/// States set by an outdated build are ignored.
abstract class AsyncCubit<T> extends SourceCubit<AsyncState<T>>
    implements AsyncOperations {
  AsyncCubit._({
    AsyncState<T>? initialState,
    bool startInitialBuild = true,
    this.loadingMessage,
  }) : super(
         initialState ??
             (startInitialBuild
                 ? AsyncLoading<T>(loadingMessage)
                 : AsyncInitial<T>()),
       ) {
    // The task calls onInitialize right before its first build.
    _task = _createTask();
    if (startInitialBuild) _task.startBuild();
  }

  /// The message of the loading state that builds show.
  @protected
  final String? loadingMessage;

  late final _CubitTask<T> _task;

  /// The state that went through one of [emit] and the task, and is on its
  /// way through the other.
  AsyncState<T>? _passing;

  _CubitTask<T> _createTask();

  /// Called once, right before the first build starts, or in a microtask
  /// after construction when no build has started by then.
  ///
  /// Use it for setup that needs the fully constructed Cubit, such as
  /// starting subscriptions. Always call `super.onInitialize()`.
  @protected
  @mustCallSuper
  void onInitialize() {}

  /// Replaces the state.
  ///
  /// Inside an outdated build, this does nothing.
  @override
  @protected
  @visibleForTesting
  void emit(AsyncState<T> state) {
    // Every state goes through this method, where mixins such as
    // HydratedMixin see it, and through the task, which drops the states of
    // outdated builds. A closed Cubit has no task left: bloc reports the
    // mistake, unless an outdated build made it.
    if (identical(state, _passing) || (isClosed && !_isInBuild)) {
      super.emit(state);
    } else {
      _pass(state, _task.publish);
    }
  }

  /// Applies a state published by the task.
  void _applyTaskState(AsyncState<T> next) {
    if (identical(next, _passing)) {
      super.emit(next);
    } else {
      _pass(next, emit);
    }
  }

  void _pass(AsyncState<T> next, void Function(AsyncState<T> next) send) {
    _passing = next;
    try {
      send(next);
    } finally {
      _passing = null;
    }
  }

  /// Whether the running code belongs to a build, outdated or not.
  bool get _isInBuild {
    try {
      _task.whenOutdated.ignore();
      return true;
    } on StateError {
      return false;
    }
  }

  /// Completes when the running build becomes outdated, so that it can
  /// cancel its work.
  ///
  /// Only available inside the build; throws a [StateError] elsewhere. Use
  /// [token] outside the build.
  @protected
  @nonVirtual
  Future<void> get whenOutdated => _task.whenOutdated;

  /// Starts loading, unless a build has already started.
  ///
  /// The Cubit calls it when it is created, unless `startInitialBuild` is
  /// `false`. After [stopBuild], it starts loading again and keeps the current
  /// data while it loads.
  @override
  @nonVirtual
  void startBuild() => _task.startBuild();

  /// Runs the build again, keeping the current data while it loads.
  ///
  /// The returned future completes with the result of the latest build, and
  /// fails with its error.
  ///
  /// Override it to do something on every refresh. Retry, [invalidate], and
  /// [ensureLoaded] use the override too.
  @override
  @mustCallSuper
  Future<void> refresh() => _task.startRefresh();

  /// Marks the data as out of date and loads it again, keeping the current
  /// data while it loads.
  ///
  /// Call it after a change, such as saving an item:
  ///
  /// ```dart
  /// Future<void> add(Product product) async {
  ///   await repository.add(product);
  ///   await invalidate();
  /// }
  /// ```
  ///
  /// A build that is already running may have read the data before the change,
  /// so it is replaced. [refresh] would join it instead.
  ///
  /// It loads nothing before the first build, or after [stopBuild]: the next
  /// build reads the changed data anyway.
  @override
  @nonVirtual
  Future<void> invalidate() => _task.invalidate();

  /// Replaces the current build with a new one and shows loading.
  @override
  @nonVirtual
  Future<void> rebuild() => _task.rebuild();

  /// Stops the current build, until [startBuild] or a reload starts another.
  ///
  /// The state stays as it is. A [StreamCubit] also stops listening to its
  /// stream, and [startBuild] listens to a new one, such as when the app is
  /// back in the foreground:
  ///
  /// ```dart
  /// void onAppHidden() => stopBuild();
  /// void onAppVisible() => startBuild();
  /// ```
  @override
  @nonVirtual
  void stopBuild() => _task.stopBuild();

  /// Returns the loaded data, loading it first when needed.
  ///
  /// Use it in a method that needs the data:
  ///
  /// ```dart
  /// Future<void> checkout() async {
  ///   final Cart cart = await ensureLoaded();
  ///
  ///   await repository.placeOrder(cart);
  /// }
  /// ```
  ///
  /// It returns the current data without loading again, waits for a running
  /// build, and otherwise calls [refresh] once. The future fails with the
  /// error of a failed load, and with a [StateError] when the Cubit closes
  /// before there is any data.
  ///
  /// Never call it inside this Cubit's own build, which would wait for
  /// itself.
  @nonVirtual
  Future<T> ensureLoaded() => _task.ensureLoaded();

  /// Captures the current build generation.
  ///
  /// The token becomes outdated after the next [refresh], [invalidate],
  /// [rebuild], or [stopBuild], and when the Cubit closes. Check it after an
  /// await, before setting the state:
  ///
  /// ```dart
  /// Future<void> loadMore() async {
  ///   final AsyncTaskToken token = this.token();
  ///   final List<Product> next = await repository.fetchNextPage();
  ///   if (token.isOutdated) return;
  ///   setData([...state.data, ...next]);
  /// }
  /// ```
  @protected
  @nonVirtual
  @useResult
  AsyncTaskToken token() => _task.token();

  /// Sets [AsyncInitial].
  ///
  /// {@template cubit_kit.async_cubit.set}
  /// Does nothing inside an outdated build, or once the Cubit is closed.
  /// {@endtemplate}
  @protected
  @nonVirtual
  void setInitial() => _set(AsyncInitial<T>());

  /// Sets [AsyncLoading] with [message], or [loadingMessage] by default.
  ///
  /// {@macro cubit_kit.async_cubit.set}
  @protected
  @nonVirtual
  void setLoading({String? message, double? progress}) {
    _set(AsyncLoading<T>(message ?? loadingMessage, progress));
  }

  /// Sets [AsyncData] with [data].
  ///
  /// {@macro cubit_kit.async_cubit.set}
  @protected
  @nonVirtual
  void setData(T data) => _set(AsyncData<T>(data));

  /// Sets an [AsyncError] that retries with [refresh], and passes the error
  /// to [addError].
  ///
  /// {@macro cubit_kit.async_cubit.set}
  @protected
  @nonVirtual
  void setError(Object error, StackTrace stackTrace) {
    final AsyncError<T> next = AsyncError<T>(
      error,
      stackTrace,
      onRetry: _retry,
    );
    _set(next);

    if (!isClosed && state == next) addError(error, stackTrace);
  }

  void _set(AsyncState<T> next) {
    if (!isClosed) emit(next);
  }

  void _reportFailure(Object error, StackTrace stackTrace) {
    addError(error, stackTrace);
  }

  void _retry() => refresh().ignore();

  @override
  @mustCallSuper
  Future<void> close() {
    _task.dispose();
    return super.close();
  }
}
