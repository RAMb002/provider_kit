import 'package:state_core/src/source/state_source.dart';

/// A subscription to a [StateSource], returned by [StateSource.subscribe].
///
/// Call [cancel] when the updates are no longer needed.
abstract interface class StateSubscription {
  /// Creates a subscription that runs [onCancel] the first time [cancel] is
  /// called.
  ///
  /// ```dart
  /// return StateSubscription(() => _listeners.remove(entry));
  /// ```
  factory StateSubscription(void Function() onCancel) = _CallbackSubscription;

  /// Stops the subscription.
  ///
  /// The listener is never called again after this returns. Calling [cancel]
  /// again does nothing.
  void cancel();
}

final class _CallbackSubscription implements StateSubscription {
  _CallbackSubscription(this._onCancel);

  void Function()? _onCancel;

  @override
  void cancel() {
    final void Function()? onCancel = _onCancel;
    if (onCancel == null) return;

    _onCancel = null;
    onCancel();
  }
}
