import 'package:meta/meta.dart';
import 'package:state_core/src/observer/state_change.dart';
import 'package:state_core/src/source/state_source.dart';

/// Observes every [StateSource] that reports to it, for example to log
/// changes and errors.
///
/// ```dart
/// final class LogObserver extends StateObserver {
///   const LogObserver();
///
///   @override
///   void onChange(StateSource<Object?> source, StateChange<Object?> change) {
///     super.onChange(source, change);
///     print('${source.runtimeType}: $change');
///   }
/// }
/// ```
///
/// Packages whose sources report take the observer through their
/// configuration. Pass the same observer to each of them to observe every
/// source in one place.
///
/// ### Rules for sources that report
///
/// - Skip the call when no observer is configured, so no [StateChange] is
///   created when nothing observes.
/// - Call [onChange] before the new state is applied.
/// - Catch exceptions thrown by the observer and report them, so an observer
///   can never break a state update.
abstract class StateObserver {
  /// Creates an observer.
  const StateObserver();

  /// Called when [source] is created.
  @mustCallSuper
  void onCreate(StateSource<Object?> source) {}

  /// Called before [source] applies [change].
  @mustCallSuper
  void onChange(StateSource<Object?> source, StateChange<Object?> change) {}

  /// Called when [source] reports an error.
  @mustCallSuper
  void onError(
    StateSource<Object?> source,
    Object error,
    StackTrace stackTrace,
  ) {}

  /// Called when [source] is disposed.
  @mustCallSuper
  void onDispose(StateSource<Object?> source) {}
}
