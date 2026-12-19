
part of 'view_state_builder.dart';

/// Private implementation of [ViewStateBuilder.of].
///
/// Resolves the [core.ViewStateListenable] from the widget tree through
/// [ProviderResolver].
class _ViewStateBuilderOf<
  P extends core.ViewStateListenable<T>,
  T
>
    extends ProviderViewStateBuilderBase<P, T> {
  const _ViewStateBuilderOf({
    super.key,
    required super.dataBuilder,
    super.initialBuilder,
    super.errorBuilder,
    super.loadingBuilder,
    super.emptyBuilder,
    super.rebuildWhen,
    super.isSliver,
    super.child,
  }) : super(listenable: null);
}
