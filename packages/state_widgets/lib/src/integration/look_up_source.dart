import 'package:flutter/widgets.dart';
import 'package:state_widgets/src/integration/resolve_tracked_dependency.dart';

/// Looks up an object provided above [context], for the `context.source<P>()`
/// of a package that builds on the `provider` package.
///
/// It isn't part of the public API: packages of this project import it from
/// `src`, and pass `provider`'s own lookups:
///
/// ```dart
/// extension SourceContext on BuildContext {
///   P source<P extends Object>() {
///     return lookUpSource<P>(
///       this,
///       read: (context) => Provider.of<P>(context, listen: false),
///       select: (context, selector) => context.select<P, bool>(selector),
///     );
///   }
/// }
/// ```
///
/// - [read] returns the nearest provided object without depending on it.
/// - [select] rebuilds the context only when the result of `selector`
///   changes for the provided object.
///
/// The context depends only on which object is provided: it rebuilds when a
/// provider replaces the object, never when the object notifies.
///
/// Works while a widget builds and in every callback a state widget runs,
/// including the `source` callback of a `.combine` widget, which also runs
/// outside a build. Asserts that it's called in one of them.
P lookUpSource<P extends Object>(
  BuildContext context, {
  required P Function(BuildContext context) read,
  required void Function(
    BuildContext context,
    bool Function(P provided) selector,
  )
  select,
}) {
  // A `.combine` source callback also runs when a watched source changes,
  // outside a build, so the widget running it registers the dependency
  // while it builds.
  if (isTrackingDependencies) {
    return resolveTrackedDependency<P>(
      key: P,
      resolve: read,
      registerDependency: (context, value, isTracked) {
        // Provider keeps a selector until the widget selects again, so a
        // selector for an object the widget no longer reads must ignore
        // changes.
        select(
          context,
          (provided) => !isTracked() || identical(provided, value),
        );
      },
    );
  }

  assert(
    context.widget is LayoutBuilder || context.debugDoingBuild,
    'context.source<$P>() was called outside of a build.\n\n'
    'Use it while a widget builds, such as in the source callback of a '
    'state widget. In callbacks such as onPressed, use '
    'context.read<$P>() instead.',
  );

  final P value = read(context);
  select(context, (provided) => identical(provided, value));

  return value;
}
