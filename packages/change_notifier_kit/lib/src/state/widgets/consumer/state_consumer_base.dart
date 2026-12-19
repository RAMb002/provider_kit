part of 'state_consumer.dart';

/// Base class for [StateConsumer] implementations.
///
/// Provides shared configuration and behavior for single-listenable
/// consumers.
///
/// The actual listenable resolution, subscriptions, equality checks, rebuild
/// scheduling, and listener scheduling are handled by this base's state.
abstract class StateConsumerBase<T> extends StateConsumer<T>
    implements StateListenerDelegate<T>, StateBuilderDelegate<T> {
  const StateConsumerBase({
    super.key,
    required this.listenable,
    super.rebuildWhen,
    super.listenWhen,
    super.callListenerOnInit,
    super.child,
  }) : super.base();

  /// {@macro change_notifier_kit.state_listener.listenable}
  final StateListenable<T> listenable;

  @override
  State<StateConsumerBase<T>> createState() => _StateConsumerBaseState<T>();
}

class _StateConsumerBaseState<T> extends State<StateConsumerBase<T>> {
  @override
  Widget build(BuildContext context) {
    return StateEngine<T>(
      listenable: widget.listenable,
      rebuildWhen: widget.rebuildWhen,
      builder: widget.build,
      listener: widget.onStateChange,
      listenWhen: widget.listenWhen,
      callListenerOnInit: widget.callListenerOnInit,
      widgetName: widget.debugWidgetName,
      child: widget.child,
    );
  }
}
