import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:state_widgets/src/engine/dependency_tracker.dart';

/// The dependencies a widget resolved through integration packages, as of
/// its latest collection.
///
/// The widget depends on whatever provides each one, and a dependency it
/// registered in an earlier build stays registered with that provider. Each
/// registration can tell whether the widget still tracks its object, so it
/// can ignore changes once the widget no longer reads it.
@internal
final class TrackedDependencies {
  Map<Object, ResolvedDependency> _latest = const {};

  /// Keeps [dependencies] as the latest.
  ///
  /// Returns whether a dependency was added or removed, or now resolves to a
  /// different object.
  bool sync(Map<Object, ResolvedDependency> dependencies) {
    final Map<Object, ResolvedDependency> previous = _latest;
    _latest = dependencies;

    if (previous.length != dependencies.length) return true;

    for (final MapEntry<Object, ResolvedDependency> entry in previous.entries) {
      final ResolvedDependency? next = dependencies[entry.key];

      if (next == null || !identical(entry.value.identity, next.identity)) {
        return true;
      }
    }

    return false;
  }

  /// Whether a dependency now resolves to another object than in the latest
  /// collection.
  ///
  /// A provider can replace an object without notifying the widget, such as
  /// when the widget is already about to rebuild. Called while the widget
  /// builds, with its [context].
  bool hasReplacement(BuildContext context) {
    for (final ResolvedDependency dependency in _latest.values) {
      if (!identical(dependency.resolve(context), dependency.identity)) {
        return true;
      }
    }

    return false;
  }

  /// Makes [context] depend on whatever provides each dependency.
  ///
  /// Called while the widget builds.
  void register(BuildContext context) {
    for (final MapEntry<Object, ResolvedDependency> entry in _latest.entries) {
      final Object key = entry.key;
      final Object identity = entry.value.identity;

      entry.value.registerDependency(
        context,
        () => identical(_latest[key]?.identity, identity),
      );
    }
  }
}
