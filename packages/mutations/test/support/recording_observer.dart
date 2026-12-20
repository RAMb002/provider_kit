import 'package:mutations/mutations.dart';
import 'package:test/test.dart';

/// A [StateObserver] that records every event it receives.
///
/// [onChanged] runs after a change is recorded, to act on the source while
/// the change is being reported.
final class RecordingObserver extends StateObserver {
  RecordingObserver({this.onChanged});

  final void Function(StateSource<Object?> source, StateChange<Object?> change)?
  onChanged;

  final List<StateSource<Object?>> created = <StateSource<Object?>>[];
  final List<StateChange<Object?>> changes = <StateChange<Object?>>[];
  final List<Object> errors = <Object>[];
  final List<StateSource<Object?>> disposed = <StateSource<Object?>>[];

  /// Configures this as the observer of mutations until the end of the test.
  RecordingObserver install() {
    configureMutations(observer: this);
    addTearDown(resetMutationsForTesting);
    return this;
  }

  @override
  void onCreate(StateSource<Object?> source) {
    super.onCreate(source);
    created.add(source);
  }

  @override
  void onChange(StateSource<Object?> source, StateChange<Object?> change) {
    super.onChange(source, change);
    changes.add(change);
    onChanged?.call(source, change);
  }

  @override
  void onError(
    StateSource<Object?> source,
    Object error,
    StackTrace stackTrace,
  ) {
    super.onError(source, error, stackTrace);
    errors.add(error);
  }

  @override
  void onDispose(StateSource<Object?> source) {
    super.onDispose(source);
    disposed.add(source);
  }
}
