import 'package:change_notifier_kit/src/core/internal/kit_settings.dart';
import 'package:change_notifier_kit/src/utils/flutter_error_reporting.dart';
import 'package:flutter/foundation.dart';
import 'package:state_core/state_core.dart';

/// The foundation of every ChangeNotifierKit notifier.
///
/// A [NotifierBase] is a [ChangeNotifier] and a [StateSource], so it works
/// with `Listenable` APIs and with the state widgets. It reports its creation,
/// changes, errors, and disposal to the [StateObserver] configured through
/// `ChangeNotifierKit.configure`.
///
/// Apps extend `StateNotifier`, `AsyncStateNotifier`, `FutureNotifier`, or
/// `StreamNotifier` instead of this class.
///
/// ### Hooks
///
/// - [onChange] runs before the state is replaced.
/// - [onError] runs when the notifier reports an error.
///
/// Exceptions thrown by a hook or the observer are reported to
/// [FlutterError.reportError]. They never stop the state update or the
/// observer notification.
abstract class NotifierBase<State> extends ChangeNotifier
    implements StateSource<State> {
  /// Creates a notifier and reports it to the observer.
  NotifierBase() {
    _notifyObserver('onCreate', (observer) => observer.onCreate(this));

    if (kFlutterMemoryAllocationsEnabled) {
      ChangeNotifier.maybeDispatchObjectCreation(this);
    }
  }

  bool _disposed = false;

  /// Whether this notifier is not yet disposed.
  @protected
  bool get mounted => !_disposed;

  /// Throws in debug mode when [notifier] is already disposed.
  ///
  /// [operation] describes what was attempted.
  @protected
  static bool debugAssertNotDisposed(
    NotifierBase<Object?> notifier, [
    String? operation,
  ]) {
    assert(() {
      if (notifier._disposed) {
        throw FlutterError(
          'A ${notifier.runtimeType} was used after being disposed.\n'
          '${operation == null ? '' : 'Attempted operation: $operation\n'}'
          'Once dispose() has been called on a ${notifier.runtimeType}, '
          'it can no longer be used.',
        );
      }
      return true;
    }());

    return true;
  }

  /// Calls [listener] with the new state after every change.
  @override
  StateSubscription subscribe(StateSourceListener<State> listener) {
    void notify() => listener(state);

    addListener(notify);
    return StateSubscription(() => removeListener(notify));
  }

  /// Called before the state changes from [StateChange.previous] to
  /// [StateChange.next].
  ///
  /// Use it for logging or analytics. It can't cancel the change. Don't set
  /// the state from here.
  @protected
  void onChange(StateChange<State> change) {}

  /// Runs [onChange], then reports [change] to the observer.
  @protected
  @nonVirtual
  void dispatchChange(StateChange<State> change) {
    assert(debugAssertNotDisposed(this, 'dispatchChange'));

    try {
      onChange(change);
    } catch (error, stackTrace) {
      reportErrorToFlutter(
        error,
        stackTrace,
        message: 'While running onChange of $runtimeType',
      );
    }

    if (_disposed) return;

    _notifyObserver('onChange', (observer) => observer.onChange(this, change));
  }

  /// Called when this notifier reports an error, such as a failed build that
  /// became an error state.
  @protected
  void onError(Object error, StackTrace stackTrace) {}

  /// Runs [onError], then reports the error to the observer.
  @protected
  @nonVirtual
  void dispatchError(Object error, StackTrace stackTrace) {
    assert(debugAssertNotDisposed(this, 'dispatchError'));

    if (_disposed) return;

    try {
      onError(error, stackTrace);
    } catch (hookError, hookStackTrace) {
      reportErrorToFlutter(
        hookError,
        hookStackTrace,
        message: 'While running onError of $runtimeType',
      );
    }

    // The hook may have disposed this notifier.
    if (_disposed) return;

    _notifyObserver(
      'onError',
      (observer) => observer.onError(this, error, stackTrace),
    );
  }

  /// Reports an error to the observer without running [onError].
  @protected
  @nonVirtual
  void dispatchErrorToObserver(Object error, StackTrace stackTrace) {
    assert(debugAssertNotDisposed(this, 'dispatchErrorToObserver'));

    if (_disposed) return;

    _notifyObserver(
      'onError',
      (observer) => observer.onError(this, error, stackTrace),
    );
  }

  /// Reports the disposal to the observer, then disposes the notifier.
  ///
  /// Calling it again has no effect.
  @override
  @mustCallSuper
  void dispose() {
    if (_disposed) return;

    _disposed = true;
    _notifyObserver('onDispose', (observer) => observer.onDispose(this));
    super.dispose();
  }

  void _notifyObserver(String event, void Function(StateObserver) notify) {
    final StateObserver? observer = KitSettings.observer;
    if (observer == null) return;

    try {
      notify(observer);
    } catch (error, stackTrace) {
      reportErrorToFlutter(
        error,
        stackTrace,
        message: 'While notifying the observer of $event',
      );
    }
  }
}
