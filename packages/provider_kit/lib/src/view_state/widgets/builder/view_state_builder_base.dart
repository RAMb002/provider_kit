part of 'view_state_builder.dart';

/// Base class for Provider-backed [ViewStateBuilder] implementations.
///
/// Resolves the listenable through [ProviderResolver] and delegates state
/// tracking and rebuilding to ChangeNotifierKit.
abstract class ProviderViewStateBuilderBase<
  P extends core.ViewStateListenable<T>,
  T
>
    extends ViewStateBuilder<T>
    implements ProviderViewStateBuilderDelegate<T> {
  const ProviderViewStateBuilderBase({
    super.key,
    this.listenable,
    this.rebuildWhen,
    required super.dataBuilder,
    super.initialBuilder,
    super.errorBuilder,
    super.loadingBuilder,
    super.emptyBuilder,
    super.isSliver,
    super.child,
  }) : super.base();

  /// {@macro change_notifier_kit.view_state_widget.listenable}
  ///
  /// When null, the listenable is resolved from the current [BuildContext].
  final P? listenable;

  /// {@macro change_notifier_kit.view_state_builder.rebuild_when}
  final core.RebuildWhen<core.ViewState<T>>? rebuildWhen;

  @override
  Widget build(
    BuildContext context,
    core.ViewState<T> state,
    Widget? child,
    core.ViewStateListenable<T> resolvedListenable,
  ) {
    // ignore: invalid_use_of_internal_member
    return ViewStateWidgetUtils.buildStateWidget<T>(
      context,
      resolvedListenable,
      state,
      initialBuilder,
      dataBuilder,
      errorBuilder,
      loadingBuilder,
      emptyBuilder,
      isSliver,
      child,
    );
  }

  @override
  State<ProviderViewStateBuilderBase<P, T>> createState() =>
      _ProviderViewStateBuilderBaseState<P, T>();

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);

    properties.add(
      ObjectFlagProperty<core.RebuildWhen<core.ViewState<T>>?>.has(
        'rebuildWhen',
        rebuildWhen,
      ),
    );
  }
}

/// Connects [ProviderViewStateBuilderBase] to ProviderResolver and the shared
/// ChangeNotifierKit [StateEngine].
class _ProviderViewStateBuilderBaseState<
  P extends core.ViewStateListenable<T>,
  T
>
    extends State<ProviderViewStateBuilderBase<P, T>> {
  @override
  Widget build(BuildContext context) {
    return ProviderResolver<P, core.ViewState<T>>(
      listenable: widget.listenable,
      builder: (context, resolved) {
        final viewStateListenable = resolved as core.ViewStateListenable<T>;

        return StateEngine<core.ViewState<T>>(
          listenable: resolved,
          rebuildWhen: widget.rebuildWhen,
          builder: (context, state, child) {
            return widget.build(
              context,
              state,
              child,
              viewStateListenable,
            );
          },
          widgetName: widget.debugWidgetName,
          child: widget.child,
        );
      },
    );
  }
}
