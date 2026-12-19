part of 'state_consumer.dart';

/// Private implementation of [StateConsumer].
///
/// Configures a consumer for a [StateListenable] passed directly to the widget.
class _StateConsumer<T> extends StateConsumerBase<T> {
  const _StateConsumer({
    super.key,
    required super.listenable,
    required this.builder,
    required this.listener,
    super.rebuildWhen,
    super.listenWhen,
    super.callListenerOnInit,
    super.child,
  });

  /// {@macro change_notifier_kit.state_builder.builder}
  final StateWidgetBuilder<T> builder;

  /// {@macro change_notifier_kit.state_listener.listener}
  final ListenerCallback<T> listener;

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
      ..add(DiagnosticsProperty<StateListenable<T>?>('listenable', listenable))
      ..add(ObjectFlagProperty<StateWidgetBuilder<T>>.has('builder', builder))
      ..add(ObjectFlagProperty<ListenerCallback<T>>.has('listener', listener));
  }
}
