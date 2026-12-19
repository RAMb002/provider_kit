// ignore_for_file: invalid_use_of_internal_member

part of 'state_builder.dart';

/// Implementation of [StateBuilder.multi].
///
/// Supports Provider dependency resolution through `of<P>()` inside
/// the listenables callback.
class _MultiStateBuilder<T> extends ProviderMultiStateBuilderBase<T> {
  const _MultiStateBuilder({
    super.key,
    required super.listenables,
    required this.builder,
    super.rebuildWhen,
    super.child,
  });

  /// {@macro change_notifier_kit.multi_state.builder_param}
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

/// ProviderKit base class for multi-state builders.
///
/// Provides the shared configuration and dependency resolution integration
/// for ProviderKit multi-state builder implementations.
///
/// State collection, dependency tracking, subscriptions, equality checks,
/// and rebuild scheduling are handled by ChangeNotifierKit.
abstract class ProviderMultiStateBuilderBase<T> extends StateBuilder<T>
    implements MultiStateBuilderDelegate<T> {
  const ProviderMultiStateBuilderBase({
    super.key,
    required this.listenables,
    super.rebuildWhen,
    super.child,
  }) : super.base();

  /// {@macro change_notifier_kit.multi_state.listenables_param}
  ///
  /// {@macro provider_kit.multi_state.listenables_param}
  final core.MultiStateListenables<T> listenables;

  @override
  String get debugWidgetName => 'StateBuilder<$T>.multi';

  @override
  State<ProviderMultiStateBuilderBase<T>> createState() =>
      _ProviderMultiStateBuilderBaseState<T>();

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);

    properties.add(
      ObjectFlagProperty<core.MultiStateListenables<T>>.has(
        'listenables',
        listenables,
      ),
    );
  }
}

/// Connects the ProviderKit multi-state builder configuration to the
/// ChangeNotifierKit multi-state engine.
class _ProviderMultiStateBuilderBaseState<T>
    extends State<ProviderMultiStateBuilderBase<T>> {
  @override
  Widget build(BuildContext context) {
    return MultiStateEngine<T>(
      listenables: widget.listenables,
      builder: widget.build,
      rebuildWhen: widget.rebuildWhen,
      widgetName: widget.debugWidgetName,
      missingDependencyDiagnostic:
          providerMultiStateMissingDependencyDiagnostic(widget.debugWidgetName),
      child: widget.child,
    );
  }
}
