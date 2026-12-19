part of 'view_state_listener.dart';

/// Private implementation of [ViewStateListener.multi].
///
/// Provides the concrete multi-view-state listener configuration.
class _MultiViewStateListener<T> extends MultiViewStateListenerBase<T> {
  const _MultiViewStateListener({
    super.key,
    required super.listenables,
    super.initialStateListener,
    super.loadingStateListener,
    super.emptyStateListener,
    super.errorStateListener,
    super.dataStateListener,
    super.listenWhen,
    super.callListenerOnInit,
    super.child,
  });
}

/// Base class for multi-view-state [ViewStateListener] implementations.
///
/// Provides the configuration and behavior shared by these listeners.
abstract class MultiViewStateListenerBase<T> extends ViewStateListener<T>
    implements MultiViewStateListenerDelegate<T> {
  const MultiViewStateListenerBase({
    super.key,
    required this.listenables,
    super.initialStateListener,
    super.loadingStateListener,
    super.emptyStateListener,
    super.errorStateListener,
    super.dataStateListener,
    this.listenWhen,
    super.callListenerOnInit,
    super.child,
  }) : super.base();

  /// {@template change_notifier_kit.multi_view_state.listenables_param}
  /// Builds a combined state by reading values from one or more
  /// [ViewStateListenable] instances through `.watch`. The watched listenables
  /// are automatically tracked, and the widget updates when their states change.
  ///
  /// Each listenable accessed through `.watch` must implement
  /// [ViewStateListenable].
  ///
  /// ```dart
  /// listenables: () => (
  ///   user: userNotifier.watch,
  ///   profile: profileNotifier.watch,
  ///   settings: settingsNotifier.watch,
  /// )
  /// ```
  ///
  /// The return type can be any Dart type, including a record, list, or custom
  /// object.
  /// {@endtemplate}
  ///
  /// The returned value becomes the combined state passed to [dataStateListener]
  /// and [listenWhen].
  final MultiStateListenables<T> listenables;

  /// {@template change_notifier_kit.multi_view_state_listener.listen_when}
  /// Determines whether the listener should be called when the combined view
  /// state changes.
  ///
  /// The callback receives the previous and current combined states returned
  /// by [listenables].
  ///
  /// When omitted, the state's `!=` comparison determines whether the state
  /// has changed.
  /// {@endtemplate}
  final ListenWhen<T>? listenWhen;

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
  String get debugWidgetName => 'ViewStateListener<$T>.multi';

  @override
  State<MultiViewStateListenerBase<T>> createState() =>
      _MultiViewStateListenerBaseState<T>();

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties
      ..add(
        ObjectFlagProperty<MultiStateListenables<T>>.has(
          'listenables',
          listenables,
        ),
      )
      ..add(ObjectFlagProperty<ListenWhen<T>?>.has('listenWhen', listenWhen));
  }
}

class _MultiViewStateListenerBaseState<T>
    extends SingleChildState<MultiViewStateListenerBase<T>> {
  @override
  Widget buildWithChild(BuildContext context, Widget? child) {
    return MultiViewStateEngine<T>(
      listenables: widget.listenables,
      widgetName: widget.debugWidgetName,
      listenWhen: widget.listenWhen,
      callListenerOnInit: widget.callListenerOnInit,
      listener: widget.onStateChange,
      child: child,
    );
  }
}
