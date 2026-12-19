
part of 'state_builder.dart';

/// Provider selector implementation.
///
/// Selects a [core.StateListenable] from a Provider-managed object.
class _StateBuilderSelect<P extends ChangeNotifier, T>
    extends _CallbackStateBuilderBase<P, T> {
  const _StateBuilderSelect({
    super.key,
    required super.selector,
    required super.builder,
    super.rebuildWhen,
    super.child,
  });

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);

    properties.add(
      ObjectFlagProperty<SelectStateListenable<P, T>>.has(
        'selector',
        selector,
      ),
    );
  }
}
