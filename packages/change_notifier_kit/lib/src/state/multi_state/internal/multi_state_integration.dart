part of '../multi_state.dart';

/// Resolves a dependency during a multi-state collection.
///
/// This is an integration API intended for packages that provide
/// dependency-resolution mechanisms.
///
/// Must be called synchronously inside a supported multi-state
/// dependency-collecting callback.
///
/// [key] identifies the dependency within the current collection.
/// Repeated resolutions using the same key replace the previous registration.
///
/// [resolve] obtains the current instance using the active [BuildContext].
///
/// [registerDependency] registers the mechanism used to detect when the
/// resolved instance is replaced. The callback is retained and invoked
/// during the owning widget's build.
///
/// The resolved instance is tracked by identity but is not automatically
/// subscribed to for state changes. Use `.watch` on a [StateListenable]
/// exposed by the resolved instance when state change notifications
/// are required.
T resolveMultiStateDependency<T extends Object>({
  required Object key,
  required T Function(BuildContext context) resolve,
  required void Function(BuildContext context, T value) registerDependency,
}) {
  return _DependencyTracker.resolveDependency<T>(
    key: key,
    resolve: resolve,
    registerDependency: registerDependency,
  );
}
