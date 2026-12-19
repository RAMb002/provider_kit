part of 'state_consumer.dart';

/// Direct [core.StateListenable] implementation.
class _StateConsumer<T>
    extends _CallbackStateConsumerBase<core.StateListenable<T>, T> {
  const _StateConsumer({
    super.key,
    required core.StateListenable<T> listenable,
    required super.builder,
    required super.listener,
    super.rebuildWhen,
    super.listenWhen,
    super.callListenerOnInit,
    super.child,
  }) : super(listenable: listenable);

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);

    properties.add(
      DiagnosticsProperty<core.StateListenable<T>>('listenable', listenable),
    );
  }
}

/// Shared implementation for callback-based [StateConsumer] variants.
abstract class _CallbackStateConsumerBase<P extends Object, T>
    extends ProviderStateConsumerBase<P, T> {
  const _CallbackStateConsumerBase({
    super.key,
    required this.builder,
    required this.listener,
    super.listenable,
    super.selector,
    super.rebuildWhen,
    super.listenWhen,
    super.callListenerOnInit,
    super.child,
  });

  /// {@macro change_notifier_kit.state_builder.builder}
  final core.StateWidgetBuilder<T> builder;

  /// {@macro change_notifier_kit.state_listener.listener}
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
