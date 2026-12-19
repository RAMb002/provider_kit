part of '../multi_state.dart';

/// Represents a dependency resolved through a package integration.
///
/// The core compares [identity] with the previously resolved instance to
/// detect replacement and invokes [registerDependency] during the owning
/// widget's build to establish the integration's dependency tracking.
final class _ResolvedDependency {
  const _ResolvedDependency({
    required this.identity,
    required this.registerDependency,
  });

  /// The identity of the resolved instance.
  final Object identity;

  /// Registers the integration-specific dependency with the owning context.
  ///
  /// This allows the owning widget to be notified when the resolved instance
  /// is replaced.
  final void Function(BuildContext context) registerDependency;
}