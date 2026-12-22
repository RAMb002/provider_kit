import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:state_core/state_core.dart';

/// Collects the dependencies a callback reads while it runs.
///
/// Collection is scoped and synchronous. Each call to [collect] opens its own
/// scope, which is closed when the callback returns, even when it throws.
/// Scopes nest, and a dependency is recorded in the innermost one.
///
/// Two kinds of dependencies are collected:
///
/// - Sources read through `.watch`, which the owning widget subscribes to.
/// - Objects resolved through [resolveDependency] by an integration package,
///   whose replacement the owning widget tracks.
@internal
abstract final class DependencyTracker {
  static final List<_DependencyScope> _scopes = [];

  /// Whether a callback is being collected.
  static bool get isCollecting => _scopes.isNotEmpty;

  /// Records [source] as a dependency of the callback being collected.
  ///
  /// Does nothing when no callback is being collected.
  static void record(StateSource<Object?> source) {
    if (_scopes.isEmpty) return;

    _scopes.last.sources.add(source);
  }

  /// Resolves a dependency for an integration package, and registers it so
  /// the owning widget can tell when it's replaced.
  ///
  /// The resolved object isn't subscribed to. Read a source it exposes through
  /// `.watch` to react to state changes.
  ///
  /// [key] identifies the dependency within the collection: resolving the
  /// same key again replaces the earlier registration. [resolve] reads the
  /// object from the owning widget's context. [registerDependency] is called
  /// with the object while the owning widget builds, to depend on whatever
  /// provides it, along with a check that tells whether the widget still
  /// tracks that object.
  ///
  /// Throws a [StateError] when no callback is being collected.
  static T resolveDependency<T extends Object>({
    required Object key,
    required T Function(BuildContext context) resolve,
    required void Function(
      BuildContext context,
      T value,
      bool Function() isTracked,
    )
    registerDependency,
  }) {
    if (_scopes.isEmpty) {
      throw StateError(
        'Dependencies can only be resolved inside the callback of a widget '
        'that tracks `.watch`, such as WatchBuilder or a `.combine` widget.',
      );
    }

    final _DependencyScope scope = _scopes.last;
    final T value = resolve(scope.context);

    scope.resolvedDependencies[key] = ResolvedDependency(
      identity: value,
      resolve: resolve,
      registerDependency: (context, isTracked) {
        registerDependency(context, value, isTracked);
      },
    );

    return value;
  }

  /// Runs [callback] and collects the dependencies it reads.
  ///
  /// [context] is the owning widget's context, used to resolve dependencies.
  /// [widgetName] names the owning widget in diagnostics.
  ///
  /// Asserts that at least one dependency is read. An exception thrown by
  /// [callback] propagates.
  static DependencyCollection<T> collect<T>(
    BuildContext context,
    T Function() callback, {
    required String widgetName,
  }) {
    final _DependencyScope scope = _DependencyScope(context);

    _scopes.add(scope);

    try {
      final T value = callback();

      assert(
        scope.sources.isNotEmpty || scope.resolvedDependencies.isNotEmpty,
        '$widgetName requires at least one dependency.\n\n'
        'Read a StateSource through `.watch` inside the callback, or resolve '
        'one through a supported integration.',
      );

      return DependencyCollection<T>(
        value: value,
        sources: scope.sources,
        resolvedDependencies: Map.unmodifiable(scope.resolvedDependencies),
      );
    } finally {
      assert(
        identical(_scopes.last, scope),
        'The dependency scopes were changed unexpectedly.',
      );

      _scopes.removeLast();
    }
  }
}

/// The result of one collection: the callback's value and the dependencies it
/// read.
@internal
final class DependencyCollection<T> {
  /// Creates the result of one collection.
  const DependencyCollection({
    required this.value,
    required this.sources,
    required this.resolvedDependencies,
  });

  /// The value the callback returned.
  final T value;

  /// The sources read through `.watch`, in the order they were first read.
  final Set<StateSource<Object?>> sources;

  /// The dependencies resolved through integration packages, by key.
  final Map<Object, ResolvedDependency> resolvedDependencies;
}

/// A dependency resolved through an integration package.
@internal
final class ResolvedDependency {
  /// Creates a resolved dependency.
  const ResolvedDependency({
    required this.identity,
    required this.resolve,
    required this.registerDependency,
  });

  /// The resolved object, compared by identity to detect its replacement.
  final Object identity;

  /// Resolves the object again from the owning widget's context.
  final Object Function(BuildContext context) resolve;

  /// Makes the owning widget depend on whatever provides the object.
  ///
  /// Called while the owning widget builds. `isTracked` tells whether the
  /// widget still tracks this object: once it returns `false`, the widget no
  /// longer reads it, or reads a replacement, and a dependency registered
  /// for it must ignore its changes.
  final void Function(BuildContext context, bool Function() isTracked)
  registerDependency;
}

/// The dependencies read by one running callback.
final class _DependencyScope {
  _DependencyScope(this.context);

  /// The owning widget's context, used to resolve dependencies.
  final BuildContext context;

  /// The sources read through `.watch`, compared by identity so that equal
  /// but distinct sources are tracked separately.
  final Set<StateSource<Object?>> sources = Set.identity();

  /// The resolved dependencies, by key.
  final Map<Object, ResolvedDependency> resolvedDependencies = {};
}
