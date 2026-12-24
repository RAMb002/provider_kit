import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';

/// Records every call of a [BlocObserver] as text, in order.
class RecordingObserver extends BlocObserver {
  final List<String> log = [];
  final List<Object> errors = [];

  @override
  void onCreate(BlocBase<Object?> bloc) {
    super.onCreate(bloc);
    log.add('create');
  }

  @override
  void onEvent(Bloc<Object?, Object?> bloc, Object? event) {
    super.onEvent(bloc, event);
    log.add('event $event');
  }

  @override
  void onTransition(
    Bloc<Object?, Object?> bloc,
    Transition<Object?, Object?> transition,
  ) {
    super.onTransition(bloc, transition);
    log.add('transition ${transition.event}');
  }

  @override
  void onChange(BlocBase<Object?> bloc, Change<Object?> change) {
    super.onChange(bloc, change);
    log.add('change ${change.nextState}');
  }

  @override
  void onError(BlocBase<Object?> bloc, Object error, StackTrace stackTrace) {
    super.onError(bloc, error, stackTrace);
    log.add('error $error');
    errors.add(error);
  }

  @override
  void onDone(
    Bloc<Object?, Object?> bloc,
    Object? event, [
    Object? error,
    StackTrace? stackTrace,
  ]) {
    super.onDone(bloc, event, error, stackTrace);
    log.add(error == null ? 'done $event' : 'done $event with $error');
  }

  @override
  void onClose(BlocBase<Object?> bloc) {
    super.onClose(bloc);
    log.add('close');
  }
}

/// Makes a [RecordingObserver] the `Bloc.observer` until the test ends.
RecordingObserver recordObserver() {
  final BlocObserver previous = Bloc.observer;
  final RecordingObserver observer = RecordingObserver();

  Bloc.observer = observer;
  addTearDown(() => Bloc.observer = previous);

  return observer;
}
