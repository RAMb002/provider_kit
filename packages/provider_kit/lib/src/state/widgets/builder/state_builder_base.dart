// ignore_for_file: invalid_use_of_internal_member

part of 'state_builder.dart';

/// Shared base implementation for ProviderKit StateBuilder variants.
///
/// Resolves the appropriate StateListenable and delegates state building
/// to ChangeNotifierKit.
abstract class ProviderStateBuilderBase<P extends Object, T>
    extends StateBuilder<T>
    implements StateBuilderDelegate<T> {
  const ProviderStateBuilderBase({
    super.key,
    this.listenable,
    this.selector,
    super.rebuildWhen,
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
  State<ProviderStateBuilderBase<P, T>> createState() =>
      _ProviderStateBuilderBaseState<P, T>();
}

/// Resolves the listenable and delegates to ChangeNotifierKit.
class _ProviderStateBuilderBaseState<P extends Object, T>
    extends State<ProviderStateBuilderBase<P, T>> {
  @override
  Widget build(BuildContext context) {
    return ProviderResolver<P, T>(
      listenable: widget.listenable,
      selector: widget.selector,
      builder: (context, listenable) {
        return core.StateBuilder<T>(
          listenable: listenable,
          builder: widget.build,
          rebuildWhen: widget.rebuildWhen,
          child: widget.child,
        );
      },
    );
  }
}
