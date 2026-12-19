part of '../multi_state.dart';

/// The result of one listenables evaluation.
///
/// Contains the value produced by the callback, the state dependencies
/// discovered through `.watch`, and the dependencies resolved through
/// package integrations.
///
/// The two dependency collections serve different purposes:
///
/// - [dependencies] contains the [StateListenable] instances subscribed to
///   through [_DependencySubscription].
/// - [resolvedDependencies] contains resolved instances whose replacement
///   must be tracked by the owning widget.
final class _DependencyCollection<T> {
  const _DependencyCollection({
    required this.value,
    required this.dependencies,
    required this.resolvedDependencies,
  });

  /// The combined value produced by the listenables callback.
  final T value;

  /// State dependencies discovered through `.watch`.
  ///
  /// These are synchronized with the active subscriptions through
  /// [_DependencySubscription].
  final Set<StateListenable> dependencies;

  /// Dependencies resolved through package integrations.
  ///
  /// Each entry is identified by its key and contains the resolved instance
  /// and its dependency-registration callback. These registrations allow the
  /// owning widget to detect when a resolved instance is replaced.
  final Map<Object, _ResolvedDependency> resolvedDependencies;
}
