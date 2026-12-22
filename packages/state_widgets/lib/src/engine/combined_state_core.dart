import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:state_core/state_core.dart';
import 'package:state_widgets/src/engine/dependency_subscription.dart';
import 'package:state_widgets/src/engine/dependency_tracker.dart';
import 'package:state_widgets/src/engine/listener_queue.dart';
import 'package:state_widgets/src/engine/rebuild_scheduler.dart';
import 'package:state_widgets/src/engine/tracked_dependencies.dart';
import 'package:state_widgets/src/state/state_widget_callbacks.dart';

/// The mechanics shared by the engines of the `.combine` widgets.
///
/// It collects the combined state, keeps the subscriptions to the sources
/// read through `.watch`, tracks dependencies resolved by integration
/// packages, and schedules listener calls and rebuilds.
///
/// It decides nothing about changes or callbacks: each engine does that.
@internal
final class CombinedStateCore<T> {
  /// Creates the core, which calls [onDependencyChange] when any watched
  /// source changes.
  CombinedStateCore({required VoidCallback onDependencyChange})
    : _subscription = DependencySubscription(onChange: onDependencyChange);

  final DependencySubscription _subscription;

  /// Delivers listener calls, holding them back until the initial one.
  final ListenerQueue listenerQueue = ListenerQueue();

  /// Rebuilds the owning widget now or after the current frame.
  final RebuildScheduler rebuildScheduler = RebuildScheduler();

  /// The latest combined state, which changes are compared against.
  late T state;

  /// The dependencies resolved by the latest collection.
  final TrackedDependencies _resolvedDependencies = TrackedDependencies();

  /// Runs [callback] with [context] and collects the combined state and its
  /// dependencies.
  ///
  /// [context] is the owning widget's context, which also resolves
  /// dependencies. [widgetName] names the owning widget in diagnostics.
  DependencyCollection<T> collect({
    required BuildContext context,
    required CombinedStateSource<T> callback,
    required String widgetName,
  }) {
    return DependencyTracker.collect<T>(
      context,
      () => callback(context),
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
    return _resolvedDependencies.sync(dependencies);
  }

  /// Whether a resolved dependency now resolves to another object than in
  /// the latest collection.
  ///
  /// Called while the owning widget builds, with its [context]. A provider
  /// can replace an object without notifying a widget that is already about
  /// to rebuild, so the engine checks before building.
  bool hasReplacedDependency(BuildContext context) {
    return _resolvedDependencies.hasReplacement(context);
  }

  /// Makes [context] depend on whatever provides each resolved dependency.
  ///
  /// Called while the owning widget builds.
  void trackResolvedDependencies(BuildContext context) {
    _resolvedDependencies.register(context);
  }

  /// Cancels every subscription and drops the queued listener calls.
  void dispose() {
    _subscription.dispose();
    listenerQueue.clear();
  }
}
