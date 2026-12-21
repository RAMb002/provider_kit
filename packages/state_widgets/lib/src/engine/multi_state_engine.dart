import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:state_widgets/src/engine/dependency_tracker.dart';
import 'package:state_widgets/src/engine/multi_state_core.dart';
import 'package:state_widgets/src/engine/should_notify.dart';
import 'package:state_widgets/src/state/state_widget_callbacks.dart';

/// The engine behind `StateBuilder.multi`, `StateListener.multi`, and
/// `StateConsumer.multi`.
///
/// [source] runs once for each change of a watched source. Its result is the
/// combined state, and every source it reads through `.watch` is tracked, so
/// the set of sources can change from one run to the next.
///
/// With a [builder], the engine rebuilds when [buildWhen] allows the change.
/// With a [listener], it calls the listener when [listenWhen] allows it.
@internal
final class MultiStateEngine<T> extends StatefulWidget {
  /// Creates the engine for a combined state.
  const MultiStateEngine({
    super.key,
    required this.source,
    this.listener,
    this.listenWhen,
    this.buildWhen,
    this.callListenerOnInit = false,
    this.builder,
    this.child,
    required this.widgetName,
  });

  /// Reads sources through `.watch` and returns the combined state.
  final MultiStateSource<T> source;

  /// Called when the combined state changes and [listenWhen] allows it.
  final StateWidgetListener<T>? listener;

  /// Decides whether [listener] is called for a change.
  final ListenWhen<T>? listenWhen;

  /// Decides whether [builder] rebuilds for a change.
  final BuildWhen<T>? buildWhen;

  /// Whether [listener] is called once with the initial combined state, after
  /// the first frame.
  ///
  /// Changes that arrive before that call are delivered after it, in order.
  final bool callListenerOnInit;

  /// Builds the widget from the combined state.
  ///
  /// Without a builder, the engine shows [child].
  final StateWidgetBuilder<T>? builder;

  /// Passed to [builder], or shown as is when there's no builder.
  final Widget? child;

  /// The name of the public widget using this engine, for diagnostics.
  final String widgetName;

  @override
  State<MultiStateEngine<T>> createState() => _MultiStateEngineState<T>();
}

class _MultiStateEngineState<T> extends State<MultiStateEngine<T>> {
  late final MultiStateCore<T> _core = MultiStateCore(
    onDependencyChange: _handleChange,
  );

  @override
  void initState() {
    super.initState();

    _resetBaseline();

    if (widget.callListenerOnInit && widget.listener != null) {
      _scheduleInitialListener();
    }
  }

  @override
  void didUpdateWidget(MultiStateEngine<T> oldWidget) {
    super.didUpdateWidget(oldWidget);

    // The dependencies may depend on the widget's configuration, so collect
    // again. The result is a new baseline, without calling the listener or
    // the builder's filter.
    _resetBaseline();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();

    // The first call comes before the first build, when no resolved
    // dependency has been registered yet.
    if (!_core.hasBuilt || !_core.hasResolvedDependencies) return;

    // A resolved dependency was replaced: collect again for a new baseline.
    _resetBaseline();
  }

  /// Collects the combined state as a new baseline, with its dependencies.
  void _resetBaseline() {
    final DependencyCollection<T> collection = _collect();

    _core.state = collection.value;
    _core.syncResolvedDependencies(collection.resolvedDependencies);
    _core.syncSources(collection.sources);
  }

  /// Calls the listener with the initial combined state after the first
  /// frame.
  void _scheduleInitialListener() {
    final T initialState = _core.state;
    final StateWidgetListener<T> listener = widget.listener!;

    _core.listenerQueue.scheduleInitialListener(
      initialCallback: () => listener(context, initialState),
      isMounted: () => mounted,
    );
  }

  /// Collects the combined state again after a watched source changed, then
  /// rebuilds and calls the listener, each when its filter allows the change.
  void _handleChange() {
    if (!mounted) return;

    final T previous = _core.state;

    // The callback runs exactly once for this change.
    final DependencyCollection<T> collection = _collect();
    final T current = collection.value;

    final bool resolvedDependenciesChanged = _core.syncResolvedDependencies(
      collection.resolvedDependencies,
    );

    // This run may have read a different set of sources.
    _core.syncSources(collection.sources);
    _core.state = current;

    final bool shouldRebuild =
        widget.builder != null &&
        shouldNotify<T>(previous, current, widget.buildWhen);

    final bool shouldListen =
        widget.listener != null &&
        shouldNotify<T>(previous, current, widget.listenWhen);

    // A replaced resolved dependency needs a build, to depend on its new
    // provider.
    if (shouldRebuild || resolvedDependenciesChanged) {
      _core.rebuildScheduler.request(
        isMounted: () => mounted,
        rebuild: () => setState(() {}),
      );
    }

    if (shouldListen) {
      final StateWidgetListener<T> listener = widget.listener!;

      _core.listenerQueue.dispatch(() => listener(context, current));
    }
  }

  DependencyCollection<T> _collect() {
    return _core.collect(
      context: context,
      callback: widget.source,
      widgetName: widget.widgetName,
    );
  }

  @override
  void dispose() {
    _core.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    _core.trackResolvedDependencies(context);

    final StateWidgetBuilder<T>? builder = widget.builder;

    if (builder != null) return builder(context, _core.state, widget.child);

    assert(widget.child != null, '${widget.widgetName} requires a child.');

    return widget.child!;
  }
}
