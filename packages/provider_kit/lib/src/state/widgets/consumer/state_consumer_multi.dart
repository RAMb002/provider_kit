// ignore_for_file: invalid_use_of_internal_member

part of 'state_consumer.dart';

/// Implementation of [StateConsumer.multi].
///
/// Supports Provider dependency resolution through `of<P>()` inside
/// the listenables callback.
class _MultiStateConsumer<T> extends ProviderMultiStateConsumerBase<T> {
  const _MultiStateConsumer({
    super.key,
    required super.listenables,
    required this.builder,
    required this.listener,
    super.rebuildWhen,
    super.listenWhen,
    super.callListenerOnInit,
    super.child,
  });

  /// {@macro change_notifier_kit.multi_state.builder_param}
  final core.StateWidgetBuilder<T> builder;

  /// {@macro change_notifier_kit.multi_state.listener_param}
  final core.ListenerCallback<T> listener;

  @override
  Widget build(BuildContext context, T state, Widget? child) {
    return builder(context, state, child);
  }

  @override
  void onStateChange(BuildContext context, T state) {
    listener(context, state);
  }

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);

    properties
      ..add(
        ObjectFlagProperty<core.StateWidgetBuilder<T>>.has('builder', builder),
      )
      ..add(
        ObjectFlagProperty<core.ListenerCallback<T>>.has('listener', listener),
      );
  }
}

/// ProviderKit base class for multi-state consumers.
///
/// Provides the shared configuration and dependency resolution integration
/// for ProviderKit multi-state consumer implementations.
///
/// State collection, dependency tracking, subscriptions, equality checks,
/// rebuild scheduling, and listener scheduling are handled by ChangeNotifierKit.
abstract class ProviderMultiStateConsumerBase<T> extends StateConsumer<T>
    implements MultiStateListenerDelegate<T>, MultiStateBuilderDelegate<T> {
  const ProviderMultiStateConsumerBase({
    super.key,
    required this.listenables,
    super.rebuildWhen,
    super.listenWhen,
    super.callListenerOnInit,
    super.child,
  }) : super.base();

  /// {@macro change_notifier_kit.multi_state.listenables_param}
  ///
  /// {@macro provider_kit.multi_state.listenables_param}
  final core.MultiStateListenables<T> listenables;

  @override
  String get debugWidgetName => 'StateConsumer<$T>.multi';

  @override
  State<ProviderMultiStateConsumerBase<T>> createState() =>
      _ProviderMultiStateConsumerBaseState<T>();

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);

    properties.add(
      ObjectFlagProperty<core.MultiStateListenables<T>>.has(
        'listenables',
        listenables,
      ),
    );
  }
}

/// Connects the ProviderKit multi-state consumer configuration to the
/// ChangeNotifierKit multi-state engine.
class _ProviderMultiStateConsumerBaseState<T>
    extends State<ProviderMultiStateConsumerBase<T>> {
  @override
  Widget build(BuildContext context) {
    return MultiStateEngine<T>(
      listenables: widget.listenables,
      builder: widget.build,
      listener: widget.onStateChange,
      rebuildWhen: widget.rebuildWhen,
      listenWhen: widget.listenWhen,
      callListenerOnInit: widget.callListenerOnInit,
      widgetName: widget.debugWidgetName,
      missingDependencyDiagnostic:
          providerMultiStateMissingDependencyDiagnostic(widget.debugWidgetName),
      child: widget.child,
    );
  }
}
