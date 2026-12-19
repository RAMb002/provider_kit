part of 'state_listener.dart';

/// Provider selector implementation.
///
/// Selects a [core.StateListenable] from a Provider-managed object.
class _StateListenerSelect<P extends ChangeNotifier, T>
    extends _CallbackStateListenerBase<P, T> {
  const _StateListenerSelect({
    super.key,
    required super.selector,
    required super.listener,
    super.listenWhen,
    super.callListenerOnInit,
    super.child,
  });

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);

    properties.add(
      ObjectFlagProperty<SelectStateListenable<P, T>>.has('selector', selector),
    );
  }
}
