// ignore_for_file: invalid_use_of_internal_member

part of 'view_state_consumer.dart';

/// Private implementation of [ViewStateConsumer.multi].
///
/// Provides the concrete multi-view-state consumer configuration.
class _MultiViewStateConsumer<T>
    extends ProviderMultiViewStateConsumerBase<T> {
  const _MultiViewStateConsumer({
    super.key,
    required super.listenables,
    required super.dataBuilder,
    super.initialBuilder,
    super.loadingBuilder,
    super.emptyBuilder,
    super.errorBuilder,
    super.initialStateListener,
    super.loadingStateListener,
    super.emptyStateListener,
    super.errorStateListener,
    super.dataStateListener,
    super.rebuildWhen,
    super.listenWhen,
    super.callListenerOnInit,
    super.isSliver,
    super.child,
  });
}

/// Base class for multi-view-state [ViewStateConsumer] implementations.
///
/// Provides the configuration and default behavior shared by Provider-backed
/// multi-view-state consumers.
///
/// Delegates dependency collection, Provider dependency tracking, aggregation,
/// rebuilding, and listener scheduling to ChangeNotifierKit's
/// [MultiViewStateEngine].
abstract class ProviderMultiViewStateConsumerBase<T>
    extends ViewStateConsumer<T>
    implements
        MultiViewStateBuilderDelegate<T>,
        MultiViewStateListenerDelegate<T> {
  const ProviderMultiViewStateConsumerBase({
    super.key,
    required this.listenables,
    required super.dataBuilder,
    super.initialBuilder,
    super.loadingBuilder,
    super.emptyBuilder,
    super.errorBuilder,
    super.initialStateListener,
    super.loadingStateListener,
    super.emptyStateListener,
    super.errorStateListener,
    super.dataStateListener,
    this.rebuildWhen,
    this.listenWhen,
    super.callListenerOnInit,
    super.isSliver = false,
    super.child,
  }) : super.base();

  /// {@macro change_notifier_kit.multi_view_state.listenables_param}
  ///
  /// {@macro provider_kit.multi_state.listenables_param}
  ///
  /// The returned value becomes the combined state passed to [dataBuilder],
  /// [dataStateListener], [listenWhen], and [rebuildWhen].
  final core.MultiStateListenables<T> listenables;

  /// {@macro change_notifier_kit.multi_view_state_builder.rebuild_when}
  final core.RebuildWhen<T>? rebuildWhen;

  /// {@macro change_notifier_kit.multi_view_state_listener.listen_when}
  final core.ListenWhen<T>? listenWhen;

  @override
  String get debugWidgetName => 'ViewStateConsumer<$T>.multi';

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
  void onStateChange(
    BuildContext context,
    T state,
    MultiViewStateAggregateSnapshot aggregate,
  ) {
    MultiViewStateUtils.handleListener(
      context,
      state,
      aggregate,
      errorStateListener,
      initialStateListener,
      loadingStateListener,
      emptyStateListener,
      dataStateListener,
    );
  }

  @override
  State<ProviderMultiViewStateConsumerBase<T>> createState() =>
      _ProviderMultiViewStateConsumerBaseState<T>();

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
      )
      ..add(
        ObjectFlagProperty<core.ListenWhen<T>?>.has(
          'listenWhen',
          listenWhen,
        ),
      );
  }
}

/// Connects [ProviderMultiViewStateConsumerBase] to the shared
/// ChangeNotifierKit [MultiViewStateEngine].
///
/// Both building and listening are delegated to the corresponding overridable
/// methods on [ProviderMultiViewStateConsumerBase].
class _ProviderMultiViewStateConsumerBaseState<T>
    extends State<ProviderMultiViewStateConsumerBase<T>> {
  @override
  Widget build(BuildContext context) {
    return MultiViewStateEngine<T>(
      listenables: widget.listenables,
      widgetName: widget.debugWidgetName,
      rebuildWhen: widget.rebuildWhen,
      listenWhen: widget.listenWhen,
      callListenerOnInit: widget.callListenerOnInit,
      builder: widget.build,
      listener: widget.onStateChange,
      missingDependencyDiagnostic:
          providerMultiViewStateMissingDependencyDiagnostic(
        widget.debugWidgetName,
      ),
      child: widget.child,
    );
  }
}