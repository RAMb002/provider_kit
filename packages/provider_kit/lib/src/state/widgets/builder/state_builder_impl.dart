part of 'state_builder.dart';

/// Direct [core.StateListenable] implementation.
class _StateBuilder<T>
    extends _CallbackStateBuilderBase<core.StateListenable<T>, T> {
  const _StateBuilder({
    super.key,
    required core.StateListenable<T> listenable,
    required super.builder,
    super.rebuildWhen,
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

/// Shared implementation for callback-based [StateBuilder] variants.
abstract class _CallbackStateBuilderBase<P extends Object, T>
    extends ProviderStateBuilderBase<P, T> {
  const _CallbackStateBuilderBase({
    super.key,
    required this.builder,
    super.listenable,
    super.selector,
    super.rebuildWhen,
    super.child,
  });

  /// {@macro change_notifier_kit.state_builder.builder}
  final core.StateWidgetBuilder<T> builder;

  @override
  Widget build(BuildContext context, T state, Widget? child) {
    return builder(context, state, child);
  }

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);

    properties.add(
      ObjectFlagProperty<core.StateWidgetBuilder<T>>.has('builder', builder),
    );
  }
}
