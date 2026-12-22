import 'package:flutter/widgets.dart';
import 'package:state_widgets/src/engine/dependency_tracker.dart';

/// Resolves a dependency inside a callback that tracks `.watch`, such as the
/// `builder` of a `WatchBuilder` or the `source` callback of a `.combine`
/// widget.
///
/// It isn't part of the public API: it's for packages of this project that
/// integrate a dependency-injection library, which import it from `src`. For
/// example, a `provider` integration resolves a notifier from the widget tree:
///
/// ```dart
/// T of<T extends Object>() {
///   return resolveTrackedDependency<T>(
///     key: T,
///     resolve: (context) => Provider.of<T>(context, listen: false),
///     registerDependency: (context, value, isTracked) {
///       context.select<T, bool>(
///         (provided) => !isTracked() || identical(provided, value),
///       );
///     },
///   );
/// }
/// ```
///
/// - [key] identifies the dependency within one run of the callback.
///   Resolving the same key again replaces the earlier registration.
/// - [resolve] reads the object from the context of the widget running the
///   callback. The widget also calls it while it builds, to check that the
///   object wasn't replaced without notifying it.
/// - [registerDependency] makes that widget depend on whatever provides the
///   object. It's called while the widget builds. When the object is
///   replaced, the widget runs the callback again and starts from the new
///   object.
/// - `isTracked`, passed to [registerDependency], tells whether the widget
///   still tracks that object. A registration stays with the provider after
///   the callback stops reading the object, or reads a replacement: once
///   `isTracked` returns `false`, the registration must ignore changes.
///
/// The resolved object isn't subscribed to. Read a source it exposes through
/// `.watch` to react to its changes.
///
/// Throws a [StateError] when called outside such a callback.
T resolveTrackedDependency<T extends Object>({
  required Object key,
  required T Function(BuildContext context) resolve,
  required void Function(
    BuildContext context,
    T value,
    bool Function() isTracked,
  )
  registerDependency,
}) {
  return DependencyTracker.resolveDependency<T>(
    key: key,
    resolve: resolve,
    registerDependency: registerDependency,
  );
}

/// Whether a callback that tracks `.watch` is running, such as the `builder`
/// of a `WatchBuilder` or the `source` callback of a `.combine` widget.
///
/// It isn't part of the public API. An integration package uses it to choose
/// how to look up an object: through [resolveTrackedDependency] inside such
/// a callback, which can run outside a build, or directly from the context
/// anywhere else.
bool get isTrackingDependencies => DependencyTracker.isCollecting;
