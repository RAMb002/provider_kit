// ignore_for_file: invalid_use_of_internal_member

part of 'view_state_consumer.dart';

/// Base class for ProviderKit [ViewStateConsumer] implementations.
///
/// Uses [ProviderResolver] to obtain the listenable when one is not supplied
/// directly, then delegates state tracking, rebuilding, listener scheduling,
/// and disposal to ChangeNotifierKit.
///
/// Provides default implementations for building and handling ViewState
/// changes. Subclasses can override either behavior independently.
abstract class ProviderViewStateConsumerBase<
  P extends core.ViewStateListenable<T>,
  T
> extends ViewStateConsumer<T>
    implements
        ProviderViewStateBuilderDelegate<T>,
        ProviderViewStateListenerDelegate<T> {
  const ProviderViewStateConsumerBase({
    super.key,
    this.listenable,
    this.rebuildWhen,
    this.listenWhen,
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
    super.callListenerOnInit,
    super.isSliver,
    super.child,
  }) : super.base();

  /// {@macro change_notifier_kit.view_state_widget.listenable}
  ///
  /// When null, the listenable is resolved from the current [BuildContext].
  final P? listenable;

  /// {@macro change_notifier_kit.view_state_builder.rebuild_when}
  final core.RebuildWhen<core.ViewState<T>>? rebuildWhen;

  /// {@macro change_notifier_kit.view_state_listener.listen_when}
  final core.ListenWhen<core.ViewState<T>>? listenWhen;


  @override
  Widget build(
    BuildContext context,
    core.ViewState<T> state,
    Widget? child,
    core.ViewStateListenable<T> resolvedListenable,
  ) {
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
  void onStateChange(
    BuildContext context,
    core.ViewState<T> state,
    core.ViewStateListenable<T> resolvedListenable,
  ) {
    ViewStateWidgetUtils.handleListener<T>(
      context: context,
      listenable: resolvedListenable,
      state: state,
      initialStateListener: initialStateListener,
      loadingStateListener: loadingStateListener,
      dataStateListener: dataStateListener,
      emptyStateListener: emptyStateListener,
      errorStateListener: errorStateListener,
    );
  }

  @override
  State<ProviderViewStateConsumerBase<P, T>> createState() =>
      _ProviderViewStateConsumerBaseState<P, T>();

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);

    properties
      ..add(
        ObjectFlagProperty<core.RebuildWhen<core.ViewState<T>>?>.has(
          'rebuildWhen',
          rebuildWhen,
        ),
      )
      ..add(
        ObjectFlagProperty<core.ListenWhen<core.ViewState<T>>?>.has(
          'listenWhen',
          listenWhen,
        ),
      );
  }
}

/// Connects [ProviderViewStateConsumerBase] to ProviderResolver and the
/// ChangeNotifierKit [StateEngine].
///
/// Both the builder and listener receive the same resolved listenable.
class _ProviderViewStateConsumerBaseState<
  P extends core.ViewStateListenable<T>,
  T
> extends State<ProviderViewStateConsumerBase<P, T>> {
  @override
  Widget build(BuildContext context) {
    return ProviderResolver<P, core.ViewState<T>>(
      listenable: widget.listenable,
      builder: (context, resolved) {
        final viewStateListenable =
            resolved as core.ViewStateListenable<T>;

        return StateEngine<core.ViewState<T>>(
          listenable: viewStateListenable,
          rebuildWhen: widget.rebuildWhen,
          listenWhen: widget.listenWhen,
          callListenerOnInit: widget.callListenerOnInit,
          builder: (context, state, child) {
            return widget.build(
              context,
              state,
              child,
              viewStateListenable,
            );
          },
          listener: (context, state) {
            widget.onStateChange(
              context,
              state,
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