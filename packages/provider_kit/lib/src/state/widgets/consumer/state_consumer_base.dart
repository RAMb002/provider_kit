// ignore_for_file: invalid_use_of_internal_member

part of 'state_consumer.dart';

/// Shared base implementation for ProviderKit StateConsumer variants.
///
/// Resolves the appropriate StateListenable and delegates state consumption
/// to ChangeNotifierKit.
abstract class ProviderStateConsumerBase<P extends Object, T>
    extends StateConsumer<T>
    implements StateListenerDelegate<T>, StateBuilderDelegate<T> {
  const ProviderStateConsumerBase({
    super.key,
    this.listenable,
    this.selector,
    super.rebuildWhen,
    super.listenWhen,
    super.callListenerOnInit,
    super.child,
  }) : assert(
         listenable == null || selector == null,
         'Provide either a listenable or a selector, not both.',
       ),
       super.base();

  /// {@macro change_notifier_kit.state_listener.listenable}
  ///
  /// When null, the listenable is resolved from the current [BuildContext].
  final core.StateListenable<T>? listenable;

  /// {@macro provider_kit.state_listener.selector}
  final SelectStateListenable<P, T>? selector;

  @override
  State<ProviderStateConsumerBase<P, T>> createState() =>
      _ProviderStateConsumerBaseState<P, T>();
}

/// Resolves the listenable and delegates to ChangeNotifierKit.
class _ProviderStateConsumerBaseState<P extends Object, T>
    extends State<ProviderStateConsumerBase<P, T>> {
  @override
  Widget build(BuildContext context) {
    return ProviderResolver<P, T>(
      listenable: widget.listenable,
      selector: widget.selector,
      builder: (context, listenable) {
        return core.StateConsumer<T>(
          listenable: listenable,
          builder: widget.build,
          listener: widget.onStateChange,
          rebuildWhen: widget.rebuildWhen,
          listenWhen: widget.listenWhen,
          callListenerOnInit: widget.callListenerOnInit,
          child: widget.child,
        );
      },
    );
  }
}
