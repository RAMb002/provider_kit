import 'package:async_state/async_state.dart';
import 'package:change_notifier_kit/src/state/state_field.dart';
import 'package:flutter/foundation.dart';
import 'package:mutations/mutations.dart';
import 'package:rate_kit/rate_kit.dart';
import 'package:state_core/state_core.dart' show ResourceOwner, ResourceScope;

/// Provides automatic lifecycle management for ChangeNotifierKit resources
/// created by a [ChangeNotifier].
///
/// Resources created through this mixin are automatically disposed when
/// the notifier is disposed.
///
/// `StateNotifier`, `FutureNotifier`, and the other notifiers of
/// ChangeNotifierKit already include it. Add it to a [ChangeNotifier] of your
/// own.
///
/// {@template change_notifier_kit.resources_mixin.common}
/// Owned resources are declared with `late final`, and created when they're
/// first accessed. Tasks are the exception: see [futureTask].
///
/// Supported resources:
///
/// - [StateField]
/// - [Mutation]
/// - [MutationGroup]
/// - [FutureTask]
/// - [StreamTask]
/// - [Debounce]
/// - [Throttle]
///
/// To dispose a resource you create yourself, such as your own [AsyncTask]
/// or a `TextEditingController`, call `disposeWith(this)` on it.
/// For [Debounce] and [Throttle], use [debounce] and [throttle] when you need
/// a dedicated resource, or [debounceRun] and [throttleRun] for simpler usage
/// with an internally managed shared resource.
/// {@endtemplate}
///
/// ```dart
/// class SearchProvider extends ChangeNotifier
///     with NotifierResourcesMixin {
///   late final StateField<String> searchQuery = stateField('');
///   late final Mutation<bool> searchMutation = mutation();
///   late final MutationGroup<bool> searchGroup = mutationGroup();
///   late final Debounce searchDebounce = debounce(
///     duration: const Duration(milliseconds: 300),
///   );
///   late final Throttle searchThrottle = throttle();
/// }
/// ```
///
/// {@template change_notifier_kit.resources_mixin.no_manual_dispose}
/// No manual `dispose()` call is required for the resources:
///
/// ```dart
/// // ❌ Not needed.
/// @override
/// void dispose() {
///   searchQuery.dispose();
///   searchMutation.dispose();
///   searchGroup.dispose();
///   searchDebounce.dispose();
///   searchThrottle.dispose();
///   super.dispose();
/// }
/// ```
/// {@endtemplate}
///
/// When using the `provider` package, `ChangeNotifierProvider` automatically
/// disposes a notifier created by its `create` callback when the provider is
/// removed from the widget tree. The resources owned by this mixin are then
/// disposed automatically as part of the notifier's lifecycle.
///
/// ```dart
/// ChangeNotifierProvider(
///   create: (_) => SearchProvider(),
///   child: const SearchPage(),
/// );
/// ```
mixin NotifierResourcesMixin on ChangeNotifier implements ResourceScope {
  late final ResourceOwner _resourceOwner = ResourceOwner();

  /// Disposes [dispose]'s resource with this notifier.
  ///
  /// Used by `disposeWith`; call `disposeWith` instead.
  @internal
  @override
  void ownResource(VoidCallback dispose) {
    _resourceOwner.own(dispose, onDispose: (callback) => callback());
  }

  late final Debounce _defaultDebounce = debounce();
  late final Throttle _defaultThrottle = throttle();

  /// Creates a [StateField] managed by this mixin.
  ///
  /// The [StateField] is automatically disposed when the notifier is disposed.
  @protected
  StateField<T> stateField<T>(T initialState) {
    return _resourceOwner.own(
      StateField<T>(initialState),
      onDispose: (resource) => resource.dispose(),
    );
  }

  /// Creates a [Mutation] managed by this mixin.
  ///
  /// The mutation is automatically disposed when the notifier is disposed.
  ///
  /// Uses the application-wide [MutationConcurrency] policy by default.
  /// Set [concurrency] to override it for this mutation.
  @protected
  Mutation<T> mutation<T>({MutationConcurrency? concurrency}) {
    return _resourceOwner.own(
      Mutation<T>(concurrency: concurrency),
      onDispose: (resource) => resource.dispose(),
    );
  }

  /// Creates a [MutationGroup] managed by this mixin.
  ///
  /// The mutation group is automatically disposed when the notifier is
  /// disposed.
  ///
  /// Uses the application-wide [MutationConcurrency] policy by default.
  /// Set [concurrency] to override it for this group. The selected policy
  /// applies independently to each keyed mutation.
  @protected
  MutationGroup<T> mutationGroup<T>({
    Set<KeepAliveState> keepAliveStates = const {},
    MutationConcurrency? concurrency,
  }) {
    return _resourceOwner.own(
      MutationGroup<T>(
        keepAliveStates: keepAliveStates,
        concurrency: concurrency,
      ),
      onDispose: (resource) => resource.dispose(),
    );
  }

  /// {@template change_notifier_kit.resources_mixin.future_task}
  /// Creates a [FutureTask] managed by this mixin.
  ///
  /// `getState` returns the current [AsyncState], and `setState` saves the new
  /// one. It can be a part of a larger state:
  ///
  /// ```dart
  /// late final FutureTask<List<Product>> productsTask = futureTask(
  ///   build: repository.fetchProducts,
  ///   getState: () => state.products,
  ///   setState: (products) =>
  ///       state = (filters: state.filters, products: products),
  /// );
  /// ```
  ///
  /// The parameters are those of the [FutureTask] constructor.
  ///
  /// {@macro change_notifier_kit.resources_mixin.task_creation}
  /// {@endtemplate}
  ///
  /// {@template change_notifier_kit.resources_mixin.task_creation}
  /// Creating the task loads nothing. Call its `startBuild()` in the
  /// notifier's constructor, or in `State.initState`, to load the data right
  /// away. Without it, the task loads on the first call to `refresh()`,
  /// `rebuild()`, or `ensureLoaded()`.
  /// {@endtemplate}
  ///
  /// The task is automatically disposed when the notifier is disposed.
  @protected
  FutureTask<T> futureTask<T>({
    required Future<T> Function() build,
    required AsyncState<T> Function() getState,
    required void Function(AsyncState<T> next) setState,
    void Function(Object error, StackTrace stackTrace)? onError,
    String? loadingMessage,
  }) {
    return _resourceOwner.own(
      FutureTask<T>(
        build: build,
        getState: getState,
        setState: setState,
        onError: onError,
        loadingMessage: loadingMessage,
      ),
      onDispose: (resource) => resource.dispose(),
    );
  }

  /// {@template change_notifier_kit.resources_mixin.stream_task}
  /// Creates a [StreamTask] managed by this mixin.
  ///
  /// It works like [futureTask], with a `build` that returns a [Stream]. The
  /// parameters are those of the [StreamTask] constructor.
  ///
  /// {@macro change_notifier_kit.resources_mixin.task_creation}
  /// {@endtemplate}
  ///
  /// The task is automatically disposed when the notifier is disposed.
  @protected
  StreamTask<T> streamTask<T>({
    required Stream<T> Function() build,
    required AsyncState<T> Function() getState,
    required void Function(AsyncState<T> next) setState,
    void Function(Object error, StackTrace stackTrace)? onError,
    String? loadingMessage,
  }) {
    return _resourceOwner.own(
      StreamTask<T>(
        build: build,
        getState: getState,
        setState: setState,
        onError: onError,
        loadingMessage: loadingMessage,
      ),
      onDispose: (resource) => resource.dispose(),
    );
  }

  /// {@template change_notifier_kit.resources_mixin.debounce_usage}
  /// Use this when you need a dedicated [Debounce] instance and direct access
  /// to its API.
  ///
  /// ```dart
  /// late final Debounce searchDebounce = debounce();
  ///
  /// searchDebounce.run(() => search());
  /// ```
  ///
  /// Use [debounceRun] for simpler usage when you do not need direct access
  /// to the [Debounce] instance.
  /// {@endtemplate}
  ///
  /// Creates a [Debounce] managed by this mixin.
  ///
  /// The debounce is automatically disposed when the notifier is disposed.
  ///
  /// {@macro change_notifier_kit.resources_mixin.debounce_usage}
  @protected
  Debounce debounce({
    Duration duration = const Duration(milliseconds: 300),
    bool leading = false,
    bool? trailing,
    Duration? maxWait,
  }) {
    return _resourceOwner.own(
      Debounce(
        duration: duration,
        leading: leading,
        trailing: trailing,
        maxWait: maxWait,
      ),
      onDispose: (resource) => resource.dispose(),
    );
  }

  /// {@template change_notifier_kit.resources_mixin.debounce_run_usage}
  /// Runs [operation] using a shared [Debounce] managed by this mixin.
  ///
  /// Use this for simple debounce operations when you do not need direct
  /// access to a [Debounce] instance.
  ///
  /// ```dart
  /// debounceRun(() => search());
  /// ```
  ///
  /// Calls without a [key] share the same debounce state. Providing different
  /// keys creates independent debounce operations.
  /// {@endtemplate}
  ///
  /// The shared debounce is created lazily on first use and is automatically
  /// disposed when the notifier is disposed.
  @protected
  void debounceRun(
    void Function() operation, {
    Object? key,
    Duration? duration,
  }) {
    _defaultDebounce.run(operation, key: key, duration: duration);
  }

  /// {@template change_notifier_kit.resources_mixin.throttle_usage}
  /// Use this when you need a dedicated [Throttle] instance and direct access
  /// to its API.
  ///
  /// ```dart
  /// late final Throttle submitThrottle = throttle();
  ///
  /// submitThrottle.run(() => submit());
  /// ```
  ///
  /// Use [throttleRun] for simpler usage when you do not need direct access
  /// to the [Throttle] instance.
  /// {@endtemplate}
  ///
  /// Creates a [Throttle] managed by this mixin.
  ///
  /// The throttle is automatically disposed when the notifier is disposed.
  ///
  /// {@macro change_notifier_kit.resources_mixin.throttle_usage}
  @protected
  Throttle throttle({
    Duration duration = const Duration(milliseconds: 300),
    bool? leading,
    bool trailing = false,
  }) {
    return _resourceOwner.own(
      Throttle(duration: duration, leading: leading, trailing: trailing),
      onDispose: (resource) => resource.dispose(),
    );
  }

  /// {@template change_notifier_kit.resources_mixin.throttle_run_usage}
  /// Runs [operation] using a shared [Throttle] managed by this mixin.
  ///
  /// Use this for simple throttle operations when you do not need direct
  /// access to a [Throttle] instance.
  ///
  /// ```dart
  /// throttleRun(() => submit());
  /// ```
  ///
  /// Calls without a [key] share the same throttle state. Providing different
  /// keys creates independent throttle operations.
  /// {@endtemplate}
  ///
  /// The shared throttle is created lazily on first use and is automatically
  /// disposed when the notifier is disposed.
  @protected
  void throttleRun(void Function() operation, {Object? key}) {
    _defaultThrottle.run(operation, key: key);
  }

  @override
  void dispose() {
    try {
      _resourceOwner.dispose();
    } finally {
      super.dispose();
    }
  }
}
