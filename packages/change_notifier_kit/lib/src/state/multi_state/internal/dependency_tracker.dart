part of '../multi_state.dart';

/// Tracks dependencies discovered during a listenables evaluation.
///
/// Dependency collection is scoped and synchronous. Each call to [collect]
/// creates its own scope, and the scope is always removed when the evaluation
/// finishes, including when an exception is thrown.
///
/// Two kinds of dependencies can be collected:
///
/// - State dependencies discovered through `StateListenable.watch`.
/// - Resolved dependencies obtained through [resolveDependency].
///
/// State dependencies are subscribed to through [_DependencySubscription].
/// Resolved dependencies are tracked separately so the owning widget can
/// detect when a resolved object is replaced.
final class _DependencyTracker {
  static final List<_DependencyScope> _scopes = <_DependencyScope>[];

  /// Whether a dependency-collecting callback is currently being evaluated.
  static bool get isCollecting => _scopes.isNotEmpty;

  /// Records [listenable] as a state dependency in the current scope.
  ///
  /// If there is no active collection, the dependency is ignored.
  ///
  /// The dependency is later subscribed to through
  /// [_DependencySubscription].
  static void record(StateListenable listenable) {
    if (_scopes.isEmpty) {
      return;
    }

    _scopes.last.dependencies.add(listenable);
  }

  /// Resolves a dependency through a package integration.
  ///
  /// The resolved object is registered for identity tracking. It is not
  /// automatically subscribed to for state changes.
  ///
  /// To observe state changes, access a [StateListenable] exposed by the
  /// resolved object through `.watch` inside the dependency-collecting
  /// callback.
  ///
  /// [key] identifies the dependency within the current collection.
  /// Repeated resolutions using the same key replace the previous registration
  /// within that collection.
  ///
  /// [resolve] obtains the current object using the active collection's
  /// [BuildContext].
  ///
  /// [registerDependency] provides the mechanism for detecting when the
  /// resolved object is replaced. Its callback is retained and invoked later
  /// by the owning widget during its build.
  ///
  /// Must be called synchronously inside a supported multi-state
  /// dependency-collecting callback through the integration API.
  ///
  /// Throws [StateError] when called outside an active collection.
  static T resolveDependency<T extends Object>({
    required Object key,
    required T Function(BuildContext context) resolve,
    required void Function(BuildContext context, T value) registerDependency,
  }) {
    if (_scopes.isEmpty) {
      throw StateError(
        'Dependencies can only be resolved inside a '
        'dependency-collecting callback of a supported multi-state widget.',
      );
    }

    final _DependencyScope scope = _scopes.last;

    final T value = resolve(scope.context);

    scope.resolvedDependencies[key] = _ResolvedDependency(
      identity: value,
      registerDependency: (context) {
        registerDependency(context, value);
      },
    );

    return value;
  }

  /// Evaluates [callback] and collects the dependencies accessed during
  /// that evaluation.
  ///
  /// State dependencies are collected through `.watch`, while resolved
  /// dependencies are collected through [resolveDependency].
  ///
  /// [missingDependencyDiagnostic] overrides the default diagnostic when no
  /// dependencies are collected. It is intended for package integrations
  /// that can provide more specific guidance.
  ///
  /// At least one state or resolved dependency must be collected.
  ///
  /// Any exception thrown by [callback] propagates normally. The active
  /// collection scope is removed even when an exception occurs.
  static _DependencyCollection<T> collect<T>(
    BuildContext context,
    T Function() callback, {
    required String widgetName,
    String? missingDependencyDiagnostic,
  }) {
    final _DependencyScope scope = _DependencyScope(context: context);

    _scopes.add(scope);

    try {
      final T value = callback();

      assert(
        scope.dependencies.isNotEmpty || scope.resolvedDependencies.isNotEmpty,
        missingDependencyDiagnostic ??
            '$widgetName requires at least one dependency.\n\n'
                'Use `.watch` to observe a StateListenable, or resolve a '
                'dependency through a supported integration.',
      );

      return _DependencyCollection<T>(
        value: value,
        dependencies: scope.dependencies,
        resolvedDependencies: Map<Object, _ResolvedDependency>.unmodifiable(
          scope.resolvedDependencies,
        ),
      );
    } finally {
      assert(
        _scopes.isNotEmpty,
        'Dependency tracker scope was unexpectedly empty.',
      );

      assert(
        identical(_scopes.last, scope),
        'Dependency tracker scope was modified unexpectedly.',
      );

      _scopes.removeLast();
    }
  }
}
