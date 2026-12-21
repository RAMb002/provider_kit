import 'package:change_notifier_kit/change_notifier_kit.dart';

/// One event an observer received.
typedef ObservedEvent = (
  String event,
  StateSource<Object?> source,
  Object? value,
);

/// Records every event it receives, in order.
class SpyObserver extends StateObserver {
  final List<ObservedEvent> events = <ObservedEvent>[];

  List<Object?> valuesOf(String event) {
    return <Object?>[
      for (final ObservedEvent observed in events)
        if (observed.$1 == event) observed.$3,
    ];
  }

  @override
  void onCreate(StateSource<Object?> source) {
    super.onCreate(source);
    events.add(('create', source, null));
  }

  @override
  void onChange(StateSource<Object?> source, StateChange<Object?> change) {
    super.onChange(source, change);
    events.add(('change', source, change));
  }

  @override
  void onError(
    StateSource<Object?> source,
    Object error,
    StackTrace stackTrace,
  ) {
    super.onError(source, error, stackTrace);
    events.add(('error', source, error));
  }

  @override
  void onDispose(StateSource<Object?> source) {
    super.onDispose(source);
    events.add(('dispose', source, null));
  }
}

/// Throws from [failingEvent] after recording it.
class ThrowingObserver extends SpyObserver {
  ThrowingObserver(this.failingEvent);

  final String failingEvent;

  void _fail(String event) {
    if (event == failingEvent) throw StateError('observer $event failed');
  }

  @override
  void onCreate(StateSource<Object?> source) {
    super.onCreate(source);
    _fail('create');
  }

  @override
  void onChange(StateSource<Object?> source, StateChange<Object?> change) {
    super.onChange(source, change);
    _fail('change');
  }

  @override
  void onError(
    StateSource<Object?> source,
    Object error,
    StackTrace stackTrace,
  ) {
    super.onError(source, error, stackTrace);
    _fail('error');
  }

  @override
  void onDispose(StateSource<Object?> source) {
    super.onDispose(source);
    _fail('dispose');
  }
}
