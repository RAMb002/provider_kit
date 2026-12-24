import 'dart:async';

import 'package:bloc_concurrency/bloc_concurrency.dart';
import 'package:cubit_kit/cubit_kit.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/recording_observer.dart';
import '../helpers/uncaught_errors.dart';

/// Something a handler does, which can differ between two implementations.
enum _Job {
  nothing,
  emitOnce,
  emitTwice,
  emitTheSame,
  emitAfterAwait,
  emitAfterTimer,
  emitAStream,
  listenToAStream,
  throwAtOnce,
  throwAfterAwait,
  throwInAStream;

  FutureOr<void> run(int state, Emitter<int> emit) {
    switch (this) {
      case nothing:
        return null;
      case emitOnce:
        emit(state + 1);
      case emitTwice:
        emit(state + 1);
        emit(state + 2);
      case emitTheSame:
        emit(state);
      case emitAfterAwait:
        return _emitAfterAwait(state, emit);
      case emitAfterTimer:
        return Future.delayed(Duration.zero, () => emit(state + 1));
      case emitAStream:
        return emit.forEach(
          Stream.fromIterable([10, 20]),
          onData: (value) => state + value,
        );
      case listenToAStream:
        return emit.onEach(
          Stream.fromIterable([10, 20]),
          onData: (value) => emit(state + value),
        );
      case throwAtOnce:
        throw 'at once';
      case throwAfterAwait:
        return Future.error('after await');
      case throwInAStream:
        return emit.forEach(
          Stream<int>.error('in a stream'),
          onData: (value) => value,
        );
    }
  }

  Future<void> _emitAfterAwait(int state, Emitter<int> emit) async {
    emit(state + 1);
    await null;
    emit(state + 2);
    await null;
    emit(state + 3);
  }
}

class _PlainBloc extends Bloc<_Job, int> {
  _PlainBloc(EventTransformer<_Job>? transformer) : super(0) {
    on<_Job>((event, emit) => event.run(state, emit), transformer: transformer);
  }
}

class _SourceBloc extends SourceBloc<_Job, int> {
  _SourceBloc(EventTransformer<_Job>? transformer) : super(0) {
    on<_Job>((event, emit) => event.run(state, emit), transformer: transformer);
  }
}

/// Everything that can be observed of one run of a Bloc.
typedef _Record = ({List<String> log, List<int> states, List<Object> uncaught});

/// Adds [jobs] to a Bloc with [microtasks] between them, then closes it.
Future<_Record> _record(
  Bloc<_Job, int> Function() create, {
  required List<_Job> jobs,
  required int microtasks,
}) async {
  final RecordingObserver observer = RecordingObserver();
  final List<int> states = [];

  final List<Object> uncaught = await runCatchingUncaught(() async {
    Bloc.observer = observer;
    final Bloc<_Job, int> bloc = create();
    bloc.stream.listen(states.add);
    for (final _Job job in jobs) {
      bloc.add(job);
      for (int i = 0; i < microtasks; i++) {
        await null;
      }
    }
    await pumpEventQueue(times: 3);
    // Closing right after an event is a part of the comparison.
    bloc.add(jobs.first);
    await bloc.close();
    await pumpEventQueue(times: 3);
  });

  return (log: observer.log, states: states, uncaught: uncaught);
}

/// Counts without a task.
class _CounterBloc extends SourceBloc<int, int> {
  _CounterBloc() : super(0) {
    on<int>((event, emit) => emit(state + event));
  }
}

/// Registers its handler after the default transformer may have changed.
class _LateHandlerBloc extends SourceBloc<int, int> {
  _LateHandlerBloc() : super(0);

  void register() {
    on<int>((event, emit) async {
      await Future<void>.delayed(Duration.zero);
      emit(state + event);
    });
  }
}

void main() {
  group('A SourceBloc', () {
    test('works like any Bloc, and is a source', () async {
      final RecordingObserver observer = recordObserver();
      final _CounterBloc bloc = _CounterBloc();
      final List<int> states = [];
      bloc
        ..subscribe(states.add)
        ..add(1)
        ..add(2);

      await pumpEventQueue();
      await bloc.close();

      expect(bloc, isA<Bloc<int, int>>());
      expect(bloc, isA<StateSource<int>>());
      expect(states, [1, 3]);
      expect(observer.log, [
        'create',
        'event 1',
        'event 2',
        'transition 1',
        'change 1',
        'done 1',
        'transition 2',
        'change 3',
        'done 2',
        'close',
      ]);
    });

    test('rejects an event without a handler, and a second handler', () async {
      final _LateHandlerBloc bloc = _LateHandlerBloc();
      addTearDown(bloc.close);

      expect(() => bloc.add(1), throwsStateError);
      bloc.register();
      expect(bloc.register, throwsStateError);
    });

    test('rejects an event after it closed', () async {
      final _CounterBloc bloc = _CounterBloc();
      await bloc.close();

      expect(() => bloc.add(1), throwsStateError);
    });

    test(
      'keeps the Bloc.transformer that was set when it was created',
      () async {
        final EventTransformer<dynamic> previous = Bloc.transformer;
        addTearDown(() => Bloc.transformer = previous);

        Bloc.transformer = restartable();
        final _LateHandlerBloc bloc = _LateHandlerBloc();
        addTearDown(bloc.close);
        Bloc.transformer = previous;
        bloc
          ..register()
          ..add(1)
          ..add(2);
        await pumpEventQueue();

        expect(bloc.state, 2);
      },
    );
  });

  group('A SourceBloc without tasks does exactly what a Bloc does', () {
    final Map<String, EventTransformer<_Job>?> transformers = {
      'the default transformer': null,
      'concurrent': concurrent(),
      'droppable': droppable(),
      'restartable': restartable(),
      'sequential': sequential(),
    };

    tearDown(() => Bloc.observer = const _SilentObserver());

    for (final MapEntry(key: String name, value: transformer)
        in transformers.entries) {
      test('with $name', () async {
        for (final _Job first in _Job.values) {
          for (final _Job second in _Job.values) {
            for (final int microtasks in [0, 1, 2, 3, 4, 6]) {
              final List<_Job> jobs = [first, second, _Job.emitOnce];
              final [_Record plain, _Record source] = [
                for (final Bloc<_Job, int> Function() create in [
                  () => _PlainBloc(transformer),
                  () => _SourceBloc(transformer),
                ])
                  await _record(create, jobs: jobs, microtasks: microtasks),
              ];

              final String reason = '$jobs with $microtasks microtasks';
              expect(source.log, plain.log, reason: reason);
              expect(source.states, plain.states, reason: reason);
              expect(source.uncaught, plain.uncaught, reason: reason);
            }
          }
        }
      });
    }

    test('with a transformer set as Bloc.transformer', () async {
      final EventTransformer<dynamic> previous = Bloc.transformer;
      addTearDown(() => Bloc.transformer = previous);

      for (final EventTransformer<dynamic> transformer in [
        concurrent<dynamic>(),
        restartable<dynamic>(),
        sequential<dynamic>(),
      ]) {
        Bloc.transformer = transformer;
        for (final _Job job in _Job.values) {
          final List<_Job> jobs = [job, job, _Job.emitOnce];
          final _Record plain = await _record(
            () => _PlainBloc(null),
            jobs: jobs,
            microtasks: 1,
          );
          final _Record source = await _record(
            () => _SourceBloc(null),
            jobs: jobs,
            microtasks: 1,
          );

          expect(source.log, plain.log, reason: '$jobs');
          expect(source.states, plain.states, reason: '$jobs');
          expect(source.uncaught, plain.uncaught, reason: '$jobs');
        }
      }
    });
  });
}

/// The observer that a test starts with.
class _SilentObserver extends BlocObserver {
  const _SilentObserver();
}
