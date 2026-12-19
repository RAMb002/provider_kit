part of 'view_state_builder.dart';

/// Private implementation of [ViewStateBuilder].
///
/// Configures a builder for a directly provided [ViewStateListenable].
class _ViewStateBuilder<T>
    extends ViewStateBuilderBase<T> {
  const _ViewStateBuilder({
    super.key,
    required super.listenable,
    super.rebuildWhen,
    required super.dataBuilder,
    super.initialBuilder,
    super.errorBuilder,
    super.loadingBuilder,
    super.emptyBuilder,
    super.isSliver,
    super.child,
  });
}
