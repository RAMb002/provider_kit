import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:state_core/state_core.dart';
import 'package:state_widgets/src/engine/listener_queue.dart';
import 'package:state_widgets/src/engine/rebuild_scheduler.dart';
import 'package:state_widgets/src/engine/should_notify.dart';
import 'package:state_widgets/src/state/state_widget_callbacks.dart';

/// The engine behind the widgets that observe one [StateSource]: builders,
/// listeners, and consumers.
///
/// It subscribes to [source], compares each new state with the previous one,
/// and decides what to do:
///
/// - With a [builder], it rebuilds when [buildWhen] allows the change.
/// - With a [listener], it calls the listener when [listenWhen] allows it.
/// - With both, it does each independently, as a consumer.
@internal
final class StateEngine<T> extends StatefulWidget {
  /// Creates the engine for one source.
  const StateEngine({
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

  /// The source whose state is observed.
  final StateSource<T> source;

  /// Called when the state changes and [listenWhen] allows the change.
  final StateWidgetListener<T>? listener;

  /// Decides whether [listener] is called for a change.
  final ListenWhen<T>? listenWhen;

  /// Decides whether [builder] rebuilds for a change.
  final BuildWhen<T>? buildWhen;

  /// Whether [listener] is called once with the initial state, after the
  /// first frame.
  ///
  /// Changes that arrive before that call are delivered after it, in order.
  final bool callListenerOnInit;

  /// Builds the widget from the latest state that [buildWhen] allowed.
  ///
  /// Without a builder, the engine shows [child].
  final StateWidgetBuilder<T>? builder;

  /// Passed to [builder], or shown as is when there's no builder.
  final Widget? child;

  /// The name of the public widget using this engine, for diagnostics.
  final String widgetName;

  @override
  State<StateEngine<T>> createState() => _StateEngineState<T>();
}

class _StateEngineState<T> extends State<StateEngine<T>> {
  final ListenerQueue _listenerQueue = ListenerQueue();
  final RebuildScheduler _rebuildScheduler = RebuildScheduler();

  late StateSource<T> _source;
  late StateSubscription _subscription;

  /// The state the latest change was compared against.
  late T _previousState;

  /// The state passed to the builder.
  late T _state;

  @override
  void initState() {
    super.initState();

    _listen(widget.source);

    if (widget.callListenerOnInit && widget.listener != null) {
      _scheduleInitialListener();
    }
  }

  @override
  void didUpdateWidget(StateEngine<T> oldWidget) {
    super.didUpdateWidget(oldWidget);

    // A new source starts a new baseline, without calling the listener or
    // the builder's filter.
    if (!identical(_source, widget.source)) {
      _subscription.cancel();
      _listen(widget.source);
    }

    // A builder added to a listener-only engine starts from the current
    // state.
    if (oldWidget.builder == null && widget.builder != null) {
      _state = _source.state;
    }
  }

  /// Subscribes to [source] and takes its state as the baseline.
  void _listen(StateSource<T> source) {
    _source = source;
    _state = source.state;
    _previousState = _state;
    _subscription = source.subscribe(_handleChange);
  }

  /// Calls the listener with the initial state after the first frame.
  void _scheduleInitialListener() {
    final T initialState = _state;
    final StateWidgetListener<T> listener = widget.listener!;

    _listenerQueue.scheduleInitialListener(
      initialCallback: () => listener(context, initialState),
      isMounted: () => mounted,
    );
  }

  /// Rebuilds and calls the listener for [state], each when its filter
  /// allows the change.
  void _handleChange(T state) {
    if (!mounted) return;

    final T previousState = _previousState;
    _previousState = state;

    final bool shouldListen =
        widget.listener != null &&
        shouldNotify<T>(previousState, state, widget.listenWhen);

    final bool shouldRebuild =
        widget.builder != null &&
        shouldNotify<T>(previousState, state, widget.buildWhen);

    // Take the new build state before calling the listener, so a change the
    // listener makes isn't overwritten by this one afterwards.
    if (shouldRebuild) {
      _state = state;

      _rebuildScheduler.request(
        isMounted: () => mounted,
        rebuild: () => setState(() {}),
      );
    }

    if (shouldListen) {
      _listenerQueue.dispatch(() => widget.listener?.call(context, state));
    }
  }

  @override
  void dispose() {
    _listenerQueue.clear();
    _subscription.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final StateWidgetBuilder<T>? builder = widget.builder;

    if (builder != null) return builder(context, _state, widget.child);

    assert(widget.child != null, '${widget.widgetName} requires a child.');

    return widget.child!;
  }
}
