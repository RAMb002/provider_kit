part of 'view_state_builder.dart';

/// Private implementation of [ViewStateBuilder].
///
/// Configures a builder for a directly provided [core.ViewStateListenable].
class _ViewStateBuilder<T>
    extends ProviderViewStateBuilderBase<core.ViewStateListenable<T>, T> {
  const _ViewStateBuilder({
    super.key,
    required core.ViewStateListenable<T> listenable,
    required super.dataBuilder,
    super.initialBuilder,
    super.errorBuilder,
    super.loadingBuilder,
    super.emptyBuilder,
    super.rebuildWhen,
    super.isSliver,
    super.child,
  }) : super(listenable: listenable);

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);

    properties.add(
      DiagnosticsProperty<core.ViewStateListenable<T>>(
        'listenable',
        listenable!,
      ),
    );
  }
}
