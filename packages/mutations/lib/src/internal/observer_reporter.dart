import 'dart:async';

import 'package:meta/meta.dart';
import 'package:state_core/state_core.dart';

import 'package:mutations/src/mutations_configuration.dart';

/// Reports the events of a [StateSource] to the observer set through
/// [configureMutations].
///
/// Does nothing when no observer is set. An observer that throws never
/// interrupts the source: its error is reported to the current zone.
@internal
final class ObserverReporter<S> {
  /// Creates a reporter for the events of [source].
  const ObserverReporter(this._source);

  final StateSource<S> _source;

  /// Reports that the source was created.
  void reportCreate() {
    _report((StateObserver observer) => observer.onCreate(_source));
  }

  /// Reports a state change of the source, before it's applied.
  void reportChange(StateChange<S> change) {
    _report((StateObserver observer) => observer.onChange(_source, change));
  }

  /// Reports an error of the source.
  void reportError(Object error, StackTrace stackTrace) {
    _report(
      (StateObserver observer) => observer.onError(_source, error, stackTrace),
    );
  }

  /// Reports that the source was disposed.
  void reportDispose() {
    _report((StateObserver observer) => observer.onDispose(_source));
  }

  void _report(void Function(StateObserver observer) report) {
    final StateObserver? observer = mutationObserver;
    if (observer == null) return;

    try {
      report(observer);
    } catch (error, stackTrace) {
      Zone.current.handleUncaughtError(error, stackTrace);
    }
  }
}
