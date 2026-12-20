import 'dart:async';

import 'package:meta/meta.dart';
import 'package:listen/listen.dart' show ValueNotifier;
import 'package:state_core/state_core.dart';

/// Holds the state of a [StateSource] and notifies its subscribers.
///
/// Built on [ValueNotifier] from the listen package. Its owner keeps it
/// private, so that [subscribe] is the only way to listen to the source.
///
/// A listener can dispose this notifier while it notifies: the remaining
/// listeners are skipped, and the underlying [ValueNotifier], which can't be
/// disposed during a notification, is released once the notification ends.
@internal
final class SourceNotifier<S> extends ValueNotifier<S> {
  /// Creates a notifier holding [value].
  ///
  /// [onUnsubscribe] is called each time a subscription is cancelled.
  SourceNotifier(super.value, {this._onUnsubscribe});

  final void Function()? _onUnsubscribe;

  int _notificationDepth = 0;
  bool _isDisposed = false;
  bool _isReleaseDeferred = false;

  /// Whether [dispose] has been called.
  bool get isDisposed => _isDisposed;

  /// Whether any subscription is active.
  ///
  /// A subscription cancelled during a notification is only removed once the
  /// notification ends, so read this after notifications, for example in a
  /// microtask.
  bool get hasSubscribers => hasListeners;

  /// Calls [listener] with each new value, until the returned
  /// [StateSubscription] is cancelled or this notifier is disposed.
  ///
  /// Errors thrown by [listener] are reported to the current zone and don't
  /// stop the other listeners.
  StateSubscription subscribe(StateSourceListener<S> listener) {
    void handleChange() {
      // A listener can dispose this notifier while the others are notified.
      if (_isDisposed) return;

      try {
        listener(value);
      } catch (error, stackTrace) {
        Zone.current.handleUncaughtError(error, stackTrace);
      }
    }

    addListener(handleChange);

    return StateSubscription(() {
      removeListener(handleChange);
      _onUnsubscribe?.call();
    });
  }

  @override
  void notifyListeners() {
    _notificationDepth++;
    try {
      super.notifyListeners();
    } finally {
      _notificationDepth--;
    }

    if (_notificationDepth == 0 && _isReleaseDeferred) super.dispose();
  }

  /// Stops notifying and releases the listeners, once any notification in
  /// progress ends.
  ///
  /// Calling it more than once has no effect.
  @override
  void dispose() {
    if (_isDisposed) return;
    _isDisposed = true;

    if (_notificationDepth > 0) {
      _isReleaseDeferred = true;
      return;
    }

    super.dispose();
  }
}
