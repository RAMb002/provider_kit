part of '../multi_state.dart';

/// Internal core shared by multi-state and multi-view-state implementations.
///
/// This class owns the mechanics required to collect combined state values,
/// track dependencies, maintain subscriptions, and manage shared
/// listener/rebuild scheduling.
///
/// It intentionally contains no state-comparison or callback semantics.
/// Those behaviors belong to the concrete multi-state implementations.
///
/// Dependencies resolved through package integrations are tracked separately
/// from state dependencies discovered through `.watch`.
final class _MultiStateCore<T> {
  _MultiStateCore({
    required VoidCallback onDependencyChange,
    this.missingDependencyDiagnostic,
  }) : _dependencySubscription = _DependencySubscription(
         onChange: onDependencyChange,
       );

  /// Optional diagnostic shown when no dependencies are collected.
  ///
  /// Package integrations can provide more specific guidance without
  /// coupling the core to their APIs.
  ///
  /// When omitted, the default ChangeNotifierKit diagnostic is used.
  final String? missingDependencyDiagnostic;

  /// The most recently collected combined state.
  ///
  /// This acts as the baseline for both [ListenWhen] and [RebuildWhen]
  /// comparisons.
  late T state;

  /// Manages subscriptions to state dependencies discovered through
  /// `.watch`.
  final _DependencySubscription _dependencySubscription;

  /// Dependencies resolved during the latest collection.
  ///
  /// Each entry stores the resolved object's identity and a callback used
  /// to register the dependency with the owning widget's [BuildContext].
  ///
  /// These dependencies are tracked separately from state subscriptions
  /// because they detect when a resolved object is replaced.
  Map<Object, _ResolvedDependency> _resolvedDependencies =
      const <Object, _ResolvedDependency>{};

  /// Whether the owning widget has completed its initial build.
  ///
  /// This prevents the initial [didChangeDependencies] lifecycle callback
  /// from processing resolved dependencies before the first build has
  /// registered them.
  bool _hasBuilt = false;

  /// Manages deferred listener delivery.
  final ListenerQueue listenerQueue = ListenerQueue();

  /// Manages immediate and deferred rebuild requests.
  final RebuildScheduler rebuildScheduler = RebuildScheduler();

  /// Whether the initial build has completed.
  bool get hasBuilt => _hasBuilt;

  /// Whether the latest collection contains resolved dependencies.
  bool get hasResolvedDependencies => _resolvedDependencies.isNotEmpty;

  /// Collects the current combined state and its dependencies.
  ///
  /// Evaluates [listenables] inside a temporary dependency collection scope.
  ///
  /// State dependencies discovered through `.watch` and dependencies
  /// resolved through the integration API are collected separately.
  ///
  /// [context] is used when resolving dependencies.
  /// [widgetName] identifies the owning widget in dependency diagnostics.
  _DependencyCollection<T> collect({
    required BuildContext context,
    required MultiStateListenables<T> listenables,
    required String widgetName,
  }) {
    return _DependencyTracker.collect<T>(
      context,
      listenables,
      widgetName: widgetName,
      missingDependencyDiagnostic: missingDependencyDiagnostic,
    );
  }

  /// Synchronizes active state subscriptions with [nextDependencies].
  ///
  /// Newly discovered dependencies are subscribed to, and dependencies no
  /// longer present in the collection are unsubscribed from.
  ///
  /// Returns `true` when the dependency membership changes.
  bool syncDependencies(Set<StateListenable> nextDependencies) {
    return _dependencySubscription.sync(nextDependencies);
  }

  /// Synchronizes the currently resolved dependencies.
  ///
  /// Dependencies are compared by their key and resolved object identity.
  /// A dependency is considered changed when it is added, removed, or
  /// resolves to a different object.
  ///
  /// The latest registrations are retained even when their resolved
  /// identities have not changed.
  ///
  /// Returns `true` when the dependency membership or resolved identities
  /// change.
  bool syncResolvedDependencies(
    Map<Object, _ResolvedDependency> nextDependencies,
  ) {
    final previousDependencies = _resolvedDependencies;

    bool changed = previousDependencies.length != nextDependencies.length;

    if (!changed) {
      for (final entry in previousDependencies.entries) {
        final next = nextDependencies[entry.key];

        if (next == null || !identical(entry.value.identity, next.identity)) {
          changed = true;
          break;
        }
      }
    }

    _resolvedDependencies = nextDependencies;

    return changed;
  }

  /// Registers the current resolved dependencies with [context].
  ///
  /// Each dependency provides a registration callback. It is invoked during
  /// the owning widget's build so the integration can establish the
  /// appropriate inherited dependency.
  ///
  /// Marks the initial build as completed after registration.
  void trackResolvedDependencies(BuildContext context) {
    for (final dependency in _resolvedDependencies.values) {
      dependency.registerDependency(context);
    }

    _hasBuilt = true;
  }

  /// Releases all resources owned by this core.
  void dispose() {
    _dependencySubscription.dispose();
    listenerQueue.clear();
  }
}