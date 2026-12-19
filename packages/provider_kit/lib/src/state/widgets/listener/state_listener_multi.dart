part of 'state_listener.dart';

/// Implementation of [StateListener.multi].
///
/// Supports Provider dependency resolution through `of<P>()` inside
/// the listenables callback.
class _MultiStateListener<T> extends ProviderMultiStateListenerBase<T> {
  const _MultiStateListener({
    super.key,
    required super.listenables,
    required this.listener,
    super.listenWhen,
    super.callListenerOnInit,
    super.child,
  });

  /// {@macro change_notifier_kit.multi_state.listener_param}
  final core.ListenerCallback<T> listener;

  @override
  void onStateChange(BuildContext context, T state) {
    listener(context, state);
  }

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);

    properties.add(
      ObjectFlagProperty<core.ListenerCallback<T>>.has('listener', listener),
    );
  }
}

/// ProviderKit base class for multi-state listeners.
///
/// Provides the shared configuration and dependency resolution
/// integration for ProviderKit multi-state listener implementations.
///
/// State collection, dependency tracking, subscriptions, equality checks,
/// and listener scheduling are handled by ChangeNotifierKit.
// ignore: invalid_use_of_internal_member
abstract class ProviderMultiStateListenerBase<T> extends StateListener<T> implements MultiStateListenerDelegate<T> {
  const ProviderMultiStateListenerBase({
    super.key,
    required this.listenables,
    super.listenWhen,
    super.callListenerOnInit,
    super.child,
  }) : super.base();

  /// {@macro change_notifier_kit.multi_state.listenables_param}
  ///
  /// {@template provider_kit.multi_state.listenables_param}
  ///
  /// ### Resolving Listenables from Provider
  ///
  /// ProviderKit also supports resolving Provider-managed objects through
  /// `of<P>()` inside this callback.
  ///
  /// Provider instance dependencies and state dependencies are tracked
  /// separately. When Provider supplies a replacement notifier, this
  /// callback is evaluated again and its newly resolved listenables are
  /// synchronized automatically.
  ///
  /// **Listening to multiple Provider-managed notifiers**
  ///
  /// ```dart
  /// listenables: () => (
  ///   user: of<UserNotifier>().watch,
  ///   auth: of<AuthNotifier>().watch,
  /// )
  /// ```
  ///
  /// **Listening to nested listenables**
  ///
  /// You can also access listenables owned by a provided notifier, such as
  /// mutations and state fields, through `.watch`.
  ///
  /// ```dart
  /// listenables: () {
  ///   final auth = of<AuthNotifier>();
  ///
  ///   return (
  ///     save: auth.saveMutation.watch,
  ///     user: auth.userField.watch,
  ///   );
  /// }
  /// ```
  ///
  /// There is no need to use `.select` inside the [listenables] callback.
  /// {@endtemplate}
  final core.MultiStateListenables<T> listenables;

  @override
  String get debugWidgetName => 'StateListener<$T>.multi';

  @override
  State<ProviderMultiStateListenerBase<T>> createState() =>
      _ProviderMultiStateListenerBaseState<T>();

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

/// Connects the ProviderKit multi-state listener configuration to the
/// ChangeNotifierKit multi-state engine.
class _ProviderMultiStateListenerBaseState<T>
    extends SingleChildState<ProviderMultiStateListenerBase<T>> {
  @override
  Widget buildWithChild(BuildContext context, Widget? child) {
    return MultiStateEngine<T>(
      listenables: widget.listenables,
      listener: widget.onStateChange,
      listenWhen: widget.listenWhen,
      callListenerOnInit: widget.callListenerOnInit,
      widgetName: widget.debugWidgetName,
      missingDependencyDiagnostic:
          providerMultiStateMissingDependencyDiagnostic(widget.debugWidgetName),
      child: child,
    );
  }
}
