// ignore_for_file: invalid_use_of_internal_member

part of 'view_state_builder.dart';

/// Private implementation of [ViewStateBuilder.multi].
///
/// Provides the concrete multi-view-state builder configuration.
class _MultiViewStateBuilder<T> extends ProviderMultiViewStateBuilderBase<T> {
  const _MultiViewStateBuilder({
    super.key,
    required super.listenables,
    required super.dataBuilder,
    super.initialBuilder,
    super.errorBuilder,
    super.loadingBuilder,
    super.emptyBuilder,
    super.rebuildWhen,
    super.isSliver,
    super.child,
  });
}

/// Base class for multi-view-state [ViewStateBuilder] implementations.
///
/// Delegates collection, Provider dependency tracking, aggregation, and
/// rebuilding to ChangeNotifierKit's [MultiViewStateEngine].
abstract class ProviderMultiViewStateBuilderBase<T> extends ViewStateBuilder<T>
    implements MultiViewStateBuilderDelegate<T> {
  const ProviderMultiViewStateBuilderBase({
    super.key,
    required this.listenables,
    required super.dataBuilder,
    super.initialBuilder,
    super.errorBuilder,
    super.loadingBuilder,
    super.emptyBuilder,
    this.rebuildWhen,
    super.isSliver,
    super.child,
  }) : super.base();

  /// {@macro change_notifier_kit.multi_view_state.listenables_param}
  ///
  /// {@macro provider_kit.multi_view_state.listenables_param}
  ///
  /// The returned value becomes the combined state passed to [dataBuilder]
  /// and [rebuildWhen].
  final core.MultiStateListenables<T> listenables;

  /// {@macro change_notifier_kit.multi_view_state_builder.rebuild_when}
  final core.RebuildWhen<T>? rebuildWhen;

  @override
  String get debugWidgetName => 'ViewStateBuilder<$T>.multi';

  @override
  Widget build(
    BuildContext context,
    T state,
    MultiViewStateAggregateSnapshot aggregate,
    Widget? child,
  ) {
    return MultiViewStateUtils.handleBuilder(
      state,
      aggregate,
      errorBuilder,
      context,
      isSliver,
      initialBuilder,
      loadingBuilder,
      emptyBuilder,
      dataBuilder,
      child,
    );
  }

  @override
  State<ProviderMultiViewStateBuilderBase<T>> createState() =>
      _ProviderMultiViewStateBuilderBaseState<T>();

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);

    properties
      ..add(
        ObjectFlagProperty<core.MultiStateListenables<T>>.has(
          'listenables',
          listenables,
        ),
      )
      ..add(
        ObjectFlagProperty<core.RebuildWhen<T>?>.has(
          'rebuildWhen',
          rebuildWhen,
        ),
      );
  }
}

class _ProviderMultiViewStateBuilderBaseState<T>
    extends State<ProviderMultiViewStateBuilderBase<T>> {
  @override
  Widget build(BuildContext context) {
    return MultiViewStateEngine<T>(
      listenables: widget.listenables,
      widgetName: widget.debugWidgetName,
      rebuildWhen: widget.rebuildWhen,
      builder: widget.build,
      missingDependencyDiagnostic:
          providerMultiViewStateMissingDependencyDiagnostic(
            widget.debugWidgetName,
          ),

      child: widget.child,
    );
  }
}
