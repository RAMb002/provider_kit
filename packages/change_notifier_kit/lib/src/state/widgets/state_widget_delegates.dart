import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

@internal
abstract interface class StateListenerDelegate<T> {
  /// {@template change_notifier_kit.state_listener.on_state_change}
  /// Handles a state change after `listenWhen` allows the notification.
  /// {@endtemplate}
  void onStateChange(BuildContext context, T state);
}

@internal
abstract interface class StateBuilderDelegate<T> {
  /// {@template change_notifier_kit.state_builder.build}
  /// Builds the widget the widget tree based on the current state.
  /// {@endtemplate}
  Widget build(BuildContext context, T state, Widget? child);
}

@internal
abstract interface class MultiStateListenerDelegate<T> {
  /// {@template change_notifier_kit.multi_state.on_state_change}
  /// Handles a listener notification for the current combined state.
  ///
  /// Concrete listener widgets implement this method to provide their
  /// listener behavior.
  /// {@endtemplate}
  void onStateChange(BuildContext context, T state);
}

@internal
abstract interface class MultiStateBuilderDelegate<T> {
  /// {@template change_notifier_kit.multi_state.build}
  /// Builds the widget tree from the current combined state.
  /// {@endtemplate}
  Widget build(BuildContext context, T state, Widget? child);
}
