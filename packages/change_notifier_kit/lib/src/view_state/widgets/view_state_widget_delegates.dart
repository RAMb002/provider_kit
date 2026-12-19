import 'package:change_notifier_kit/src/view_state/states/view_states.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:change_notifier_kit/src/state/multi_state/multi_state.dart';

@internal
abstract interface class ViewStateListenerDelegate<T> {
  /// {@template change_notifier_kit.view_state_listener.on_state_change}
  /// Handles a view-state change.
  /// {@endtemplate}
  void onStateChange(BuildContext context, ViewState<T> state);
}

@internal
abstract interface class ViewStateBuilderDelegate<T> {
  /// {@template change_notifier_kit.view_state_builder.build}
  /// Builds the widget tree from the current view state.
  /// {@endtemplate}
  Widget build(BuildContext context, ViewState<T> state, Widget? child);
}

@internal
abstract interface class MultiViewStateListenerDelegate<T> {
  /// {@template change_notifier_kit.multi_view_state.on_state_change}
  /// Handles a notification for the current combined state and aggregate.
  /// {@endtemplate}
  void onStateChange(
    BuildContext context,
    T state,
    MultiViewStateAggregate aggregate,
  );
}

@internal
abstract interface class MultiViewStateBuilderDelegate<T> {
  /// {@template change_notifier_kit.multi_view_state.build}
  /// Builds the widget tree from the current combined state and aggregate.
  /// {@endtemplate}
  Widget build(
    BuildContext context,
    T state,
    MultiViewStateAggregate aggregate,
    Widget? child,
  );
}