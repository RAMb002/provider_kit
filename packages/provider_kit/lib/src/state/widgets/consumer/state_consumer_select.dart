part of 'state_consumer.dart';

/// Provider selector implementation.
///
/// Selects a [core.StateListenable] from a Provider-managed object.
class _StateConsumerSelect<P extends ChangeNotifier, T>
    extends _CallbackStateConsumerBase<P, T> {
  const _StateConsumerSelect({
    super.key,
    required super.selector,
    required super.builder,
    required super.listener,
    super.rebuildWhen,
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
