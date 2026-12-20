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
///
/// void main() {
///   StateObserver.current = const LogObserver();
/// }
/// ```
///
/// ### Rules for sources that report
///
/// - Read [current] once per event and skip the call when it is `null`, so
///   no [StateChange] is created when nothing observes.
/// - Call [onChange] before the new state is applied.
/// - Catch exceptions thrown by the observer and report them, so an observer
///   can never break a state update.
abstract class StateObserver {
  /// Creates an observer.
  const StateObserver();

  /// The observer that receives events, or `null` when nothing observes.
  static StateObserver? current;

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
