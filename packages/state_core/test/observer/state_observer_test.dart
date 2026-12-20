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
    tearDown(() {
      StateObserver.current = null;
    });

    test('has no current observer by default', () {
      expect(StateObserver.current, isNull);
    });

    test('keeps the current observer until it is cleared', () {
      const StateObserver observer = _SilentObserver();

      StateObserver.current = observer;
      expect(StateObserver.current, same(observer));

      StateObserver.current = null;
      expect(StateObserver.current, isNull);
    });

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
      StateObserver.current = observer;

      StateObserver.current?.onCreate(source);
      StateObserver.current?.onChange(
        source,
        const StateChange<int>(previous: 0, next: 1),
      );
      StateObserver.current?.onError(source, 'failed', StackTrace.empty);
      StateObserver.current?.onDispose(source);

      expect(observer.events, <String>[
        'create',
        'change StateChange(0 -> 1)',
        'error failed',
        'dispose',
      ]);
    });
  });
}
