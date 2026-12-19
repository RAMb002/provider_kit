part of 'view_state_consumer.dart';

/// Base class for single-view-state-listenable [ViewStateConsumer]
/// implementations.
///
/// Stores the listenable configuration and delegates state tracking,
/// rebuilding, and listener scheduling to [StateEngine].
abstract class ViewStateConsumerBase<T> extends ViewStateConsumer<T>
    implements ViewStateListenerDelegate<T>, ViewStateBuilderDelegate<T> {
  const ViewStateConsumerBase({
    super.key,
    required this.listenable,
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
  final ViewStateListenable<T> listenable;

  /// {@macro change_notifier_kit.view_state_builder.rebuild_when}
  final RebuildWhen<ViewState<T>>? rebuildWhen;

  /// {@macro change_notifier_kit.view_state_listener.listen_when}
  final ListenWhen<ViewState<T>>? listenWhen;

  @override
  State<ViewStateConsumerBase<T>> createState() =>
      _ViewStateConsumerBaseState<T>();

  @override
  Widget build(BuildContext context, ViewState<T> state, Widget? child) {
    return ViewStateWidgetUtils.buildStateWidget<T>(
      context,
      listenable,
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
  void onStateChange(BuildContext context, ViewState<T> state) {
    ViewStateWidgetUtils.handleListener<T>(
      state: state,
      context: context,
      listenable: listenable,
      initialStateListener: initialStateListener,
      loadingStateListener: loadingStateListener,
      dataStateListener: dataStateListener,
      emptyStateListener: emptyStateListener,
      errorStateListener: errorStateListener,
    );
  }

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);

    properties
      ..add(
        DiagnosticsProperty<ViewStateListenable<T>>(
          'listenable',
          listenable,
          defaultValue: null,
        ),
      )
      ..add(
        ObjectFlagProperty<RebuildWhen<ViewState<T>>?>.has(
          'rebuildWhen',
          rebuildWhen,
        ),
      )
      ..add(
        ObjectFlagProperty<ListenWhen<ViewState<T>>?>.has(
          'listenWhen',
          listenWhen,
        ),
      );
  }
}

/// Delegates single-listenable state tracking, rebuilding, and listener
/// scheduling to [StateEngine].
class _ViewStateConsumerBaseState<T> extends State<ViewStateConsumerBase<T>> {
  @override
  Widget build(BuildContext context) {
    return StateEngine<ViewState<T>>(
      listenable: widget.listenable,
      rebuildWhen: widget.rebuildWhen,
      listenWhen: widget.listenWhen,
      callListenerOnInit: widget.callListenerOnInit,
      builder: widget.build,
      listener: widget.onStateChange,
      widgetName: widget.debugWidgetName,
      child: widget.child,
    );
  }
}
