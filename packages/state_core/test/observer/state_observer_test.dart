import 'package:state_core/state_core.dart';
import 'package:test/test.dart';

final class _Source implements StateSource<int> {
  @override
  int get state => 0;

  @override
  StateSubscription subscribe(StateSourceListener<int> listener) {
    return StateSubscription(() {});
  }
}

final class _SilentObserver extends StateObserver {
  const _SilentObserver();
}

final class _RecordingObserver extends StateObserver {
  final List<String> events = <String>[];

  @override
  void onCreate(StateSource<Object?> source) {
    super.onCreate(source);
    events.add('create');
  }

  @override
  void onChange(StateSource<Object?> source, StateChange<Object?> change) {
    super.onChange(source, change);
    events.add('change $change');
  }

  @override
  void onError(
    StateSource<Object?> source,
    Object error,
    StackTrace stackTrace,
  ) {
    super.onError(source, error, stackTrace);
    events.add('error $error');
  }

  @override
  void onDispose(StateSource<Object?> source) {
    super.onDispose(source);
    events.add('dispose');
  }
}

void main() {
  group('StateObserver', () {
    test('ignores every event by default', () {
      const StateObserver observer = _SilentObserver();
      final _Source source = _Source();

      expect(() {
        observer.onCreate(source);
        observer.onChange(source, const StateChange<int>(previous: 0, next: 1));
        observer.onError(source, StateError('failed'), StackTrace.empty);
        observer.onDispose(source);
      }, returnsNormally);
    });

    test('receives the events a source reports', () {
      final _RecordingObserver observer = _RecordingObserver();
      final _Source source = _Source();

      observer.onCreate(source);
      observer.onChange(source, const StateChange<int>(previous: 0, next: 1));
      observer.onError(source, 'failed', StackTrace.empty);
      observer.onDispose(source);

      expect(observer.events, <String>[
        'create',
        'change StateChange(0 -> 1)',
        'error failed',
        'dispose',
      ]);
    });
  });
}
