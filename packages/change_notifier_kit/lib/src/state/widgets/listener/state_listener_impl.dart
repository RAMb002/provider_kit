part of 'state_listener.dart';

class _StateListener<T> extends StateListenerBase<T> {
  const _StateListener({
    super.key,
    required this.listener,
    required super.listenable,
    super.listenWhen,
    super.callListenerOnInit,
    super.child,
  });

  /// {@template change_notifier_kit.state_listener.listener}
  /// The listener function that is called when the state changes.
  /// {@endtemplate}
  final ListenerCallback<T> listener;

  @override
  void onStateChange(BuildContext context, T state) {
    listener(context, state);
  }

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);

    properties
      ..add(DiagnosticsProperty<StateListenable<T>>('listenable', listenable))
      ..add(ObjectFlagProperty<ListenerCallback<T>>.has('listener', listener));
  }
}