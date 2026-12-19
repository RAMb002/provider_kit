part of 'state_builder.dart';

/// Base class for [StateBuilder] implementations.
///
/// Provides the shared listenable, rebuild predicate, and child configuration
/// used by state-based builder widgets.
abstract class StateBuilderBase<T> extends StateBuilder<T>
    implements StateBuilderDelegate<T> {
  const StateBuilderBase({
    super.key,
    required this.listenable,
    super.rebuildWhen,
    super.child,
  }) : super.base();

  /// {@macro change_notifier_kit.state_listener.listenable}
  final StateListenable<T> listenable;

  @override
  State<StateBuilderBase<T>> createState() => _StateBuilderBaseState<T>();
}

/// The state class for [StateBuilderBase].
class _StateBuilderBaseState<T> extends State<StateBuilderBase<T>> {
  @override
  Widget build(BuildContext context) {
    return StateEngine<T>(
      listenable: widget.listenable,
      rebuildWhen: widget.rebuildWhen,
      builder: widget.build,
      widgetName: widget.debugWidgetName,
      child: widget.child,
    );
  }
}
