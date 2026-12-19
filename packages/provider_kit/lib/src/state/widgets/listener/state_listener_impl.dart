part of 'state_listener.dart';

/// Direct [core.StateListenable] implementation.
class _StateListener<T>
    extends _CallbackStateListenerBase<core.StateListenable<T>, T> {
  const _StateListener({
    super.key,
    required core.StateListenable<T> listenable,
    required super.listener,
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

/// Shared implementation for callback-based [StateListener] variants.
abstract class _CallbackStateListenerBase<P extends Object, T>
    extends ProviderStateListenerBase<P, T> {
  const _CallbackStateListenerBase({
    super.key,
    required this.listener,
    super.listenable,
    super.selector,
    super.listenWhen,
    super.callListenerOnInit,
    super.child,
  });

  /// {@macro provider_kit.state_listener.listener}
  final core.ListenerCallback<T> listener;

  @override
  void onStateChange(BuildContext context, T state) {
    listener(context, state);
  }

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties.add(
      ObjectFlagProperty<core.ListenerCallback<T>>.has('listener', listener),
    );
  }
}
