part of 'state_listener.dart';

/// An abstract base class for [StateListener] that provides common functionality.
abstract class StateListenerBase<T> extends StateListener<T>
    implements StateListenerDelegate<T> {
  const StateListenerBase({
    super.key,
    required this.listenable,
    super.listenWhen,
    super.callListenerOnInit,
    super.child,
  }) : super.base();

  /// {@template change_notifier_kit.state_listener.listenable}
  /// The listenable whose state should be listened to.
  /// {@endtemplate}
  final StateListenable<T> listenable;

  @override
  State<StateListenerBase<T>> createState() => _StateListenerState<T>();
}

class _StateListenerState<T> extends SingleChildState<StateListenerBase<T>> {
  @override
  Widget buildWithChild(BuildContext context, Widget? child) {
    return StateEngine<T>(
      listenable: widget.listenable,
      listenWhen: widget.listenWhen,
      callListenerOnInit: widget.callListenerOnInit,
      listener: widget.onStateChange,
      widgetName: widget.debugWidgetName,
      child: child,
    );
  }
}
