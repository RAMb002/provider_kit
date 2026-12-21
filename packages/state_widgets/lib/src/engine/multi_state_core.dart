import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:state_core/state_core.dart';
import 'package:state_widgets/src/engine/dependency_subscription.dart';
import 'package:state_widgets/src/engine/dependency_tracker.dart';
import 'package:state_widgets/src/engine/listener_queue.dart';
import 'package:state_widgets/src/engine/rebuild_scheduler.dart';

/// The mechanics shared by the engines of the `.multi` widgets.
///
/// It collects the combined state, keeps the subscriptions to the sources
/// read through `.watch`, tracks dependencies resolved by integration
/// packages, and schedules listener calls and rebuilds.
///
/// It decides nothing about changes or callbacks: each engine does that.
@internal
final class MultiStateCore<T> {
  /// Creates the core, which calls [onDependencyChange] when any watched
  /// source changes.
  MultiStateCore({required VoidCallback onDependencyChange})
    : _subscription = DependencySubscription(onChange: onDependencyChange);

  final DependencySubscription _subscription;

  /// Delivers listener calls, holding them back until the initial one.
  final ListenerQueue listenerQueue = ListenerQueue();

  /// Rebuilds the owning widget now or after the current frame.
  final RebuildScheduler rebuildScheduler = RebuildScheduler();

  /// The latest combined state, which changes are compared against.
  late T state;

  /// The dependencies resolved by the latest collection.
  Map<Object, ResolvedDependency> _resolvedDependencies = const {};

  bool _hasBuilt = false;

  /// Whether the owning widget has built at least once.
  ///
  /// The first `didChangeDependencies` comes before the first build, so
  /// resolved dependencies are only checked for replacement after it.
  bool get hasBuilt => _hasBuilt;

  /// Whether the latest collection resolved any dependency.
  bool get hasResolvedDependencies => _resolvedDependencies.isNotEmpty;

  /// Runs [callback] and collects the combined state and its dependencies.
  ///
  /// [context] resolves dependencies, and [widgetName] names the owning widget
  /// in diagnostics.
  DependencyCollection<T> collect({
    required BuildContext context,
    required T Function() callback,
    required String widgetName,
  }) {
    return DependencyTracker.collect<T>(
      context,
      callback,
      widgetName: widgetName,
    );
  }

  /// Subscribes to the new sources in [sources] and cancels the rest.
  ///
  /// Returns whether the set of sources changed.
  bool syncSources(Set<StateSource<Object?>> sources) {
    return _subscription.sync(sources);
  }

  /// Keeps the dependencies resolved by the latest collection.
  ///
  /// Returns whether a dependency was added or removed, or now resolves to a
  /// different object.
  bool syncResolvedDependencies(Map<Object, ResolvedDependency> dependencies) {
    final Map<Object, ResolvedDependency> previous = _resolvedDependencies;
    _resolvedDependencies = dependencies;

    if (previous.length != dependencies.length) return true;

    for (final MapEntry<Object, ResolvedDependency> entry in previous.entries) {
      final ResolvedDependency? next = dependencies[entry.key];

      if (next == null || !identical(entry.value.identity, next.identity)) {
        return true;
      }
    }

    return false;
  }

  /// Makes [context] depend on whatever provides each resolved dependency.
  ///
  /// Called while the owning widget builds.
  void trackResolvedDependencies(BuildContext context) {
    for (final ResolvedDependency dependency in _resolvedDependencies.values) {
      dependency.registerDependency(context);
    }

    _hasBuilt = true;
  }

  /// Cancels every subscription and drops the queued listener calls.
  void dispose() {
    _subscription.dispose();
    listenerQueue.clear();
  }
}
