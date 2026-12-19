import 'package:change_notifier_kit/change_notifier_kit.dart'
    show ViewStateListenable, ViewState;
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

/// Internal contract for ProviderKit ViewState listener implementations.
///
/// Allows ProviderKit to pass the listenable associated with the widget to
/// its state-change handler, including when that listenable is resolved
/// through Provider.
@internal
abstract interface class ProviderViewStateListenerDelegate<T> {
  /// Called when the observed [ViewState] changes.
  ///
  /// [resolvedListenable] is the listenable associated with this widget.
  /// For regular constructors, it is the instance passed through
  /// `listenable`. For `.of` constructors, it is the instance obtained
  /// from Provider.
  void onStateChange(
    BuildContext context,
    ViewState<T> state,
    ViewStateListenable<T> resolvedListenable,
  );
}

/// Internal contract for ProviderKit ViewState builder implementations.
///
/// Allows ProviderKit to pass the listenable associated with the widget to
/// its builder, including when that listenable is resolved through Provider.
@internal
abstract interface class ProviderViewStateBuilderDelegate<T> {
  /// Builds the widget for the current [ViewState].
  ///
  /// [resolvedListenable] is the listenable associated with this widget.
  /// For regular constructors, it is the instance passed through
  /// `listenable`. For `.of` constructors, it is the instance obtained
  /// from Provider.
  Widget build(
    BuildContext context,
    ViewState<T> state,
    Widget? child,
    ViewStateListenable<T> resolvedListenable,
  );
}