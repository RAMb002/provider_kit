import 'package:async_state/async_state.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:state_core/state_core.dart';
import 'package:state_widgets/src/async_state/internal/async_state_presentation.dart';
import 'package:state_widgets/src/async_state/internal/combined_async_state_aggregate.dart';
import 'package:state_widgets/src/engine/dependency_tracker.dart';
import 'package:state_widgets/src/engine/combined_state_core.dart';
import 'package:state_widgets/src/state/state_widget_callbacks.dart';

/// Builds a widget from the presentation of a `.combine` async widget.
typedef AsyncPresentationBuilder<T> = Widget Function(
  BuildContext context,
  AsyncStatePresentation<T> presentation,
  Widget? child,
);

/// Called with the presentation of a `.combine` async widget.
typedef AsyncPresentationListener<T> = void Function(
  BuildContext context,
  AsyncStatePresentation<T> presentation,
);

/// The engine behind `AsyncStateBuilder.combine`,
/// `AsyncStateListener.combine`, and `AsyncStateConsumer.combine`.
///
/// Like `CombinedStateEngine`, it runs [source] with its own context, and
/// again whenever a watched source changes. It also aggregates the states of
/// the watched sources, and reacts only when the aggregate, or the combined
/// value while every source has data, changes. [buildWhen] and [listenWhen]
/// then filter those changes.
///
/// Every source read through `.watch` must be a [StateSource] of
/// [AsyncState].
@internal
final class CombinedAsyncStateEngine<T> extends StatefulWidget {
  /// Creates the engine for the combined state of several async sources.
  const CombinedAsyncStateEngine({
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

  /// Reads sources through `.watch` and returns the combined value.
  final CombinedStateSource<T> source;

  /// Called when the presentation changes and [listenWhen] allows it.
  final AsyncPresentationListener<T>? listener;

  /// Decides whether [listener] is called for a change.
  final ListenWhen<T>? listenWhen;

  /// Decides whether [builder] rebuilds for a change.
  final BuildWhen<T>? buildWhen;

  /// Whether [listener] is called once with the initial presentation, after
  /// the first frame.
  final bool callListenerOnInit;

  /// Builds the widget from the presentation.
  ///
  /// Without a builder, the engine shows [child].
  final AsyncPresentationBuilder<T>? builder;

  /// Passed to [builder], or shown as is when there's no builder.
  final Widget? child;

  /// The name of the public widget using this engine, for diagnostics.
  final String widgetName;

  @override
  State<CombinedAsyncStateEngine<T>> createState() =>
      _CombinedAsyncStateEngineState<T>();
}

class _CombinedAsyncStateEngineState<T>
    extends State<CombinedAsyncStateEngine<T>> {
  late final CombinedStateCore<T> _core = CombinedStateCore(
    onDependencyChange: _handleChange,
  );

  /// Whether the initial baseline has been collected.
  bool _hasBaseline = false;

  /// The aggregate of the watched sources, as of the latest collection.
  late CombinedAsyncStateAggregate _aggregate;

  @override
  void didUpdateWidget(CombinedAsyncStateEngine<T> oldWidget) {
    super.didUpdateWidget(oldWidget);

    // The dependencies may depend on the widget's configuration, so collect
    // again, for a new baseline.
    _resetBaseline();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();

    // The first call comes right after initState, where the callback can
    // depend on inherited widgets for the first time: it collects the
    // initial baseline. A later call means something the widget depends on
    // changed, such as an inherited widget the callback looked a source up
    // from: it collects a new baseline, without calling the listener or the
    // builder's filter.
    _resetBaseline();

    if (_hasBaseline) return;

    _hasBaseline = true;

    if (widget.callListenerOnInit && widget.listener != null) {
      _scheduleInitialListener();
    }
  }

  /// Collects the combined value and the aggregate as a new baseline.
  void _resetBaseline() {
    final DependencyCollection<T> collection = _collect();

    _core.state = collection.value;
    _core.syncResolvedDependencies(collection.resolvedDependencies);
    _aggregate = _aggregateOf(collection.sources);
    _core.syncSources(collection.sources);
  }

  /// Calls the listener with the initial presentation after the first frame.
  void _scheduleInitialListener() {
    final AsyncStatePresentation<T> presentation = _aggregate.present(
      _core.state,
    );
    final AsyncPresentationListener<T> listener = widget.listener!;

    _core.listenerQueue.scheduleInitialListener(
      initialCallback: () => listener(context, presentation),
      isMounted: () => mounted,
    );
  }

  /// Collects again after a watched source changed, then rebuilds and calls
  /// the listener when the presentation changed and the filters allow it.
  void _handleChange() {
    if (!mounted) return;

    final T previous = _core.state;
    final CombinedAsyncStateAggregate previousAggregate = _aggregate;

    // The callback runs exactly once for this change.
    final DependencyCollection<T> collection = _collect();
    final T current = collection.value;

    final bool resolvedDependenciesChanged = _core.syncResolvedDependencies(
      collection.resolvedDependencies,
    );

    // This run may have read a different set of sources.
    _core.syncSources(collection.sources);

    final CombinedAsyncStateAggregate aggregate = _aggregateOf(
      collection.sources,
    );

    _core.state = current;
    _aggregate = aggregate;

    if (!_hasChanged(previous, current, previousAggregate, aggregate)) {
      // A replaced resolved dependency still needs a build, to depend on its
      // new provider.
      if (resolvedDependenciesChanged) _requestRebuild();

      return;
    }

    final bool shouldRebuild =
        widget.builder != null &&
        (widget.buildWhen?.call(previous, current) ?? true);

    final bool shouldListen =
        widget.listener != null &&
        (widget.listenWhen?.call(previous, current) ?? true);

    if (shouldRebuild || resolvedDependenciesChanged) _requestRebuild();

    if (shouldListen) {
      final AsyncPresentationListener<T> listener = widget.listener!;
      final AsyncStatePresentation<T> presentation = aggregate.present(current);

      _core.listenerQueue.dispatch(() => listener(context, presentation));
    }
  }

  /// Whether the presentation changed: the aggregate, or the combined value
  /// while every source has data.
  bool _hasChanged(
    T previous,
    T current,
    CombinedAsyncStateAggregate previousAggregate,
    CombinedAsyncStateAggregate aggregate,
  ) {
    if (!previousAggregate.isSameAs(aggregate)) return true;

    return aggregate.isData && previous != current;
  }

  void _requestRebuild() {
    _core.rebuildScheduler.request(
      isMounted: () => mounted,
      rebuild: () => setState(() {}),
    );
  }

  DependencyCollection<T> _collect() {
    return _core.collect(
      context: context,
      callback: widget.source,
      widgetName: widget.widgetName,
    );
  }

  /// Aggregates [sources], which must all be sources of [AsyncState].
  CombinedAsyncStateAggregate _aggregateOf(Set<StateSource<Object?>> sources) {
    return CombinedAsyncStateAggregate.of([
      for (final StateSource<Object?> source in sources) _asAsyncSource(source),
    ]);
  }

  AsyncStateSource _asAsyncSource(StateSource<Object?> source) {
    if (source is AsyncStateSource) return source;

    throw StateError(
      '${widget.widgetName} can only watch sources of AsyncState in its '
      '`source` callback. Received ${source.runtimeType}. To combine it with '
      'other sources, use StateBuilder.combine with AsyncStateView.',
    );
  }

  @override
  void dispose() {
    _core.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // A provider can replace a resolved dependency without notifying this
    // widget, when it's already about to rebuild. Collect again before
    // building, so the widget moves to the new object.
    if (_core.hasReplacedDependency(context)) _resetBaseline();

    _core.trackResolvedDependencies(context);

    final AsyncPresentationBuilder<T>? builder = widget.builder;

    if (builder != null) {
      return builder(context, _aggregate.present(_core.state), widget.child);
    }

    assert(widget.child != null, '${widget.widgetName} requires a child.');

    return widget.child!;
  }
}
