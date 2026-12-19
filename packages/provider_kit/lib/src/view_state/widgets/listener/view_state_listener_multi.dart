// ignore_for_file: invalid_use_of_internal_member

part of 'view_state_listener.dart';

/// Private implementation of [ViewStateListener.multi].
///
/// Provides the concrete multi-view-state listener configuration.
class _MultiViewStateListener<T> extends ProviderMultiViewStateListenerBase<T> {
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
/// Delegates collection, Provider dependency tracking, aggregation, and
/// scheduling to ChangeNotifierKit's [core_multi.MultiViewStateEngine].
abstract class ProviderMultiViewStateListenerBase<T>
    extends ViewStateListener<T>
    implements MultiViewStateListenerDelegate<T> {
  const ProviderMultiViewStateListenerBase({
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

  /// {@macro change_notifier_kit.multi_view_state.listenables_param}
  ///
  /// {@template provider_kit.multi_view_state.listenables_param}
  /// When view-state listenables are exposed through providers, use `of<T>()`
  /// inside the `listenables` callback to resolve and watch them.
  ///
  /// This also tracks the provider dependencies. When a provider supplies a
  /// different listenable, the `listenables` callback is re-evaluated to resolve
  /// the listenables again.
  ///
  /// ```dart
  /// listenables: () => (
  ///   user: of<UserNotifier>().watch,
  ///   profile: of<ProfileNotifier>().watch,
  ///   settings: of<SettingsNotifier>().watch,
  /// )
  /// ```
  /// {@endtemplate}
  final core.MultiStateListenables<T> listenables;

  /// {@macro change_notifier_kit.multi_view_state_listener.listen_when}
  final core.ListenWhen<T>? listenWhen;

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
  State<ProviderMultiViewStateListenerBase<T>> createState() =>
      _ProviderMultiViewStateListenerBaseState<T>();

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
        ObjectFlagProperty<core.ListenWhen<T>?>.has('listenWhen', listenWhen),
      );
  }
}

class _ProviderMultiViewStateListenerBaseState<T>
    extends SingleChildState<ProviderMultiViewStateListenerBase<T>> {
  @override
  Widget buildWithChild(BuildContext context, Widget? child) {
    return MultiViewStateEngine<T>(
      listenables: widget.listenables,
      widgetName: widget.debugWidgetName,
      listenWhen: widget.listenWhen,
      callListenerOnInit: widget.callListenerOnInit,
      listener: widget.onStateChange,
      missingDependencyDiagnostic:
          providerMultiViewStateMissingDependencyDiagnostic(widget.debugWidgetName),
      child: child,
    );
  }
}
