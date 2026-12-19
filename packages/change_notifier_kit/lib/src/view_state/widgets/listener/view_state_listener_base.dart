part of 'view_state_listener.dart';

/// Base class for [ViewStateListener] implementations.
///
/// Provides shared configuration and behavior for listening to
/// [ViewStateListenable] instances and responding to their state changes.
abstract class ViewStateListenerBase<T> extends ViewStateListener<T> implements ViewStateListenerDelegate<T> {
  const ViewStateListenerBase({
    super.key,
    required this.listenable,
    this.listenWhen,
    super.initialStateListener,
    super.loadingStateListener,
    super.emptyStateListener,
    super.errorStateListener,
    super.dataStateListener,
    super.callListenerOnInit,
    super.child,
  }) : super.base();

  /// {@template change_notifier_kit.view_state_widget.listenable}
  /// The view-state listenable whose state should be listened to.
  /// {@endtemplate}
  final ViewStateListenable<T> listenable;

  /// {@template change_notifier_kit.view_state_listener.listen_when}
  /// Determines whether the listener should be called when the view state changes.
  /// The callback receives the previous and current view states.
  ///
  /// When omitted, the state's `!=` comparison determines whether
  /// the state has changed.
  /// {@endtemplate}
  final ListenWhen<ViewState<T>>? listenWhen;

  @override
  void onStateChange(BuildContext context, ViewState<T> state) {
    ViewStateWidgetUtils.handleListener<T>(
      context: context,
      listenable: listenable,
      state: state,
      initialStateListener: initialStateListener,
      loadingStateListener: loadingStateListener,
      dataStateListener: dataStateListener,
      emptyStateListener: emptyStateListener,
      errorStateListener: errorStateListener,
    );
  }

  @override
  State<ViewStateListenerBase<T>> createState() =>
      _ViewStateListenerBaseState<T>();

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties
      ..add(
        DiagnosticsProperty<ViewStateListenable<T>>('listenable', listenable),
      )
      ..add(
        ObjectFlagProperty<ListenWhen<ViewState<T>>?>.has(
          'listenWhen',
          listenWhen,
        ),
      );
  }
}

/// Connects [ViewStateListenerBase] to the shared [StateEngine] implementation.
class _ViewStateListenerBaseState<T>
    extends SingleChildState<ViewStateListenerBase<T>> {
  @override
  Widget buildWithChild(BuildContext context, Widget? child) {
    return StateEngine<ViewState<T>>(
      listenable: widget.listenable,
      listenWhen: widget.listenWhen,
      callListenerOnInit: widget.callListenerOnInit,
      listener: widget.onStateChange,
      widgetName: widget.debugWidgetName,
      child: child,
    );
  }
}
