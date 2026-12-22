import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:state_widgets/src/engine/dependency_subscription.dart';
import 'package:state_widgets/src/engine/dependency_tracker.dart';
import 'package:state_widgets/src/engine/rebuild_scheduler.dart';
import 'package:state_widgets/src/engine/tracked_dependencies.dart';

/// {@template state_widgets.watch_builder}
/// Rebuilds when any state source read through `.watch` in its [builder]
/// changes.
///
/// It's the simplest way to build from several sources: read them in the
/// builder, and the widget tracks them.
///
/// ```dart
/// WatchBuilder(
///   builder: (context, child) {
///     final int count = counter.watch;
///     final User user = session.watch;
///
///     return Text('${user.name}: $count');
///   },
/// );
/// ```
///
/// The tracked sources follow what the builder reads, so conditional reads
/// work naturally:
///
/// ```dart
/// WatchBuilder(
///   builder: (context, child) {
///     if (!auth.watch.isSignedIn) return const SignInPage();
///
///     return Text(profile.watch.name);
///   },
/// );
/// ```
///
/// Here, `profile` is only tracked while the user is signed in.
///
/// The builder must read at least one source through `.watch`. To rebuild
/// only when a combined value changes, or to listen as well, use
/// `StateBuilder.combine` or `StateConsumer.combine`.
/// {@endtemplate}
class WatchBuilder extends StatefulWidget {
  /// {@macro state_widgets.watch_builder}
  const WatchBuilder({super.key, required this.builder, this.child});

  /// Builds the widget, and reads the sources it depends on through `.watch`.
  ///
  /// Every source read through `.watch` is tracked.
  final Widget Function(BuildContext context, Widget? child) builder;

  /// A widget passed to [builder], which isn't rebuilt when a tracked source
  /// changes.
  final Widget? child;

  @override
  State<WatchBuilder> createState() => _WatchBuilderState();

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties
      ..add(
        ObjectFlagProperty<
          Widget Function(BuildContext context, Widget? child)
        >.has('builder', builder),
      )
      ..add(DiagnosticsProperty<Widget?>('child', child, defaultValue: null));
  }
}

class _WatchBuilderState extends State<WatchBuilder> {
  late final DependencySubscription _subscription = DependencySubscription(
    onChange: _handleChange,
  );

  final RebuildScheduler _rebuildScheduler = RebuildScheduler();

  /// The dependencies resolved by the latest build.
  final TrackedDependencies _resolvedDependencies = TrackedDependencies();

  void _handleChange() {
    if (!mounted) return;

    _rebuildScheduler.request(
      isMounted: () => mounted,
      rebuild: () => setState(() {}),
    );
  }

  @override
  Widget build(BuildContext context) {
    // The builder runs while its dependencies are collected, so each build
    // tracks exactly the sources it read.
    final DependencyCollection<Widget> collection = DependencyTracker.collect(
      context,
      () => widget.builder(context, widget.child),
      widgetName: 'WatchBuilder',
    );

    _subscription.sync(collection.sources);
    _resolvedDependencies
      ..sync(collection.resolvedDependencies)
      ..register(context);

    return collection.value;
  }

  @override
  void dispose() {
    _subscription.dispose();
    super.dispose();
  }
}
