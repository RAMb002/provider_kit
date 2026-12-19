// ignore_for_file: invalid_use_of_internal_member

part of 'view_state_listener.dart';

/// Base class for ProviderKit [ViewStateListener] implementations.
///
/// Resolves the listenable through [ProviderResolver] and delegates state
/// subscription, filtering, scheduling, and disposal to ChangeNotifierKit.
abstract class ProviderViewStateListenerBase<
  P extends core.ViewStateListenable<T>,
  T
>
    extends ViewStateListener<T>
    implements ProviderViewStateListenerDelegate<T> {
  const ProviderViewStateListenerBase({
    super.key,
    this.listenable,
    this.listenWhen,
    super.initialStateListener,
    super.loadingStateListener,
    super.emptyStateListener,
    super.errorStateListener,
    super.dataStateListener,
    super.callListenerOnInit,
    super.child,
  }) : super.base();

  /// {@macro change_notifier_kit.view_state_widget.listenable}
  ///
  /// When null, the listenable is resolved from the current [BuildContext].
  final P? listenable;

  /// {@macro change_notifier_kit.view_state_listener.listen_when}
  final core.ListenWhen<core.ViewState<T>>? listenWhen;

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
  State<ProviderViewStateListenerBase<P, T>> createState() =>
      _ProviderViewStateListenerBaseState<P, T>();

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);

    properties.add(
      ObjectFlagProperty<core.ListenWhen<core.ViewState<T>>?>.has(
        'listenWhen',
        listenWhen,
      ),
    );
  }
}

/// Connects [ProviderViewStateListenerBase] to ProviderResolver and the shared
/// ChangeNotifierKit [StateEngine].
class _ProviderViewStateListenerBaseState<
  P extends core.ViewStateListenable<T>,
  T
>
    extends SingleChildState<ProviderViewStateListenerBase<P, T>> {
  @override
  Widget buildWithChild(BuildContext context, Widget? child) {
    return ProviderResolver<P, core.ViewState<T>>(
      listenable: widget.listenable,
      builder: (context, resolved) {
        final viewStateListenable = resolved as core.ViewStateListenable<T>;
        return StateEngine<core.ViewState<T>>(
          listenable: resolved,
          listenWhen: widget.listenWhen,
          callListenerOnInit: widget.callListenerOnInit,
          listener: (context, state) {
            widget.onStateChange(context, state, viewStateListenable);
          },
          widgetName: widget.debugWidgetName,
          child: child,
        );
      },
    );
  }
}
