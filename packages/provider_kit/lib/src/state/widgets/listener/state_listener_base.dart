// ignore_for_file: invalid_use_of_internal_member

part of 'state_listener.dart';

/// Shared base implementation for ProviderKit StateListener variants.
///
/// Resolves the appropriate StateListenable and delegates state listening
/// to ChangeNotifierKit.
abstract class ProviderStateListenerBase<P extends Object, T>
    extends StateListener<T>
    implements StateListenerDelegate<T> {
  const ProviderStateListenerBase({
    super.key,
    this.listenable,
    this.selector,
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

  /// {@template provider_kit.state_listener.selector}
  /// Selects the [core.StateListenable] whose state should be observed from a
  /// Provider-managed object.
  ///
  /// The callback receives the provided object and returns the listenable
  /// to observe. This is useful for listening to resources owned by a
  /// notifier, such as a `Mutation` or `StateField`.
  ///
  /// The callback may be evaluated multiple times, so return an existing
  /// listenable rather than creating a new instance.
  /// {@endtemplate}
  final SelectStateListenable<P, T>? selector;

  @override
  State<ProviderStateListenerBase<P, T>> createState() =>
      _ProviderStateListenerBaseState<P, T>();
}

/// Resolves the listenable and delegates to ChangeNotifierKit.
class _ProviderStateListenerBaseState<P extends Object, T>
    extends SingleChildState<ProviderStateListenerBase<P, T>> {
  @override
  Widget buildWithChild(BuildContext context, Widget? child) {
    return ProviderResolver<P, T>(
      listenable: widget.listenable,
      selector: widget.selector,
      builder: (context, listenable) {
        return core.StateListener<T>(
          listenable: listenable,
          listener: widget.onStateChange,
          listenWhen: widget.listenWhen,
          callListenerOnInit: widget.callListenerOnInit,
          child: child,
        );
      },
    );
  }
}
