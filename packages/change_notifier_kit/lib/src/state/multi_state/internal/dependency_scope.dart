part of '../multi_state.dart';

/// Represents one active dependency collection scope.
///
/// A scope owns the dependencies discovered during a single listenables
/// evaluation, including state dependencies and resolved dependencies.
///
/// The scope is temporary and exists only while its collection callback
/// is being evaluated.
final class _DependencyScope {
  _DependencyScope({required this.context});

  /// Context used by package integrations to resolve dependencies.
  ///
  /// Resolved instances are obtained during collection, while their
  /// dependency registrations are established separately during the
  /// owning widget's build.
  final BuildContext context;

  /// State dependencies discovered through `.watch`.
  ///
  /// Uses identity-based equality so that distinct listenable instances
  /// are tracked independently, regardless of their equality implementation.
  final Set<StateListenable> dependencies = Set<StateListenable>.identity();

  /// Resolved dependencies discovered during collection.
  ///
  /// Each dependency is identified by its key. Repeated resolutions using
  /// the same key replace the previous registration within this scope.
  final Map<Object, _ResolvedDependency> resolvedDependencies =
      <Object, _ResolvedDependency>{};
}