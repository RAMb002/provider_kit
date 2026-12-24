import 'package:cubit_kit/cubit_kit.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:replay_bloc/replay_bloc.dart';

import '../helpers/items_bloc.dart' show show;
import '../helpers/recording_observer.dart';
import '../helpers/test_cubits.dart';

/// Undoes its data, but no loading or error state.
class _NoteCubit extends TestFutureCubit<String>
    with ReplayCubitMixin<AsyncState<String>> {
  _NoteCubit(super.load);

  void write(String note) => setData(note);

  @override
  bool shouldReplay(AsyncState<String> state) => state.isData;
}

sealed class _NoteEvent extends ReplayEvent {
  const _NoteEvent();

  @override
  String toString() => '$runtimeType';
}

final class _Requested extends _NoteEvent {
  const _Requested();
}

final class _Written extends _NoteEvent {
  const _Written(this.note);

  final String note;
}

class _NoteBloc extends SourceBloc<_NoteEvent, AsyncState<String>>
    with ReplayBlocMixin<_NoteEvent, AsyncState<String>> {
  _NoteBloc(this.load) : super(const AsyncInitial()) {
    on<_Requested>((event, emit) => noteTask.refresh());
    on<_Written>((event, emit) => emit(AsyncData(event.note)));
  }

  Future<String> Function() load;

  late final FutureTask<String> noteTask = futureTask(
    build: () => load(),
    loadEvent: const _Requested(),
  );

  @override
  bool shouldReplay(AsyncState<String> state) => state.isData;
}

void main() {
  group('A FutureCubit with undo', () {
    test('undoes and redoes its data once for each change', () async {
      final _NoteCubit cubit = _NoteCubit(() async => 'loaded');
      addTearDown(cubit.close);
      final List<String> states = [];
      cubit.subscribe((state) => states.add(show(state)));
      await pumpEventQueue();
      expect(cubit.canUndo, isFalse);

      cubit
        ..write('first')
        ..write('second')
        ..undo()
        ..undo();
      expect(show(cubit.state), 'data loaded');
      expect(cubit.canUndo, isFalse);

      cubit.redo();
      expect(show(cubit.state), 'data first');
      await pumpEventQueue();
      expect(states, [
        'data loaded',
        'data first',
        'data second',
        'data first',
        'data loaded',
        'data first',
      ]);
    });

    test('skips the loading state of a rebuild', () async {
      final _NoteCubit cubit = _NoteCubit(() async => 'first');
      addTearDown(cubit.close);
      await pumpEventQueue();

      cubit.load = () async => 'second';
      await cubit.rebuild();
      expect(show(cubit.state), 'data second');

      cubit.undo();
      expect(show(cubit.state), 'data first');
    });
  });

  group('A SourceBloc with undo', () {
    test('undoes and redoes the states of a task', () async {
      final RecordingObserver observer = recordObserver();
      final _NoteBloc bloc = _NoteBloc(() async => 'loaded')
        ..add(const _Requested());
      addTearDown(bloc.close);
      await pumpEventQueue();
      bloc.load = () async => 'reloaded';
      bloc.add(const _Requested());
      await pumpEventQueue();
      bloc.add(const _Written('written'));
      await pumpEventQueue();
      expect(show(bloc.state), 'data written');
      observer.log.clear();

      bloc
        ..undo()
        ..undo();
      expect(show(bloc.state), 'data loaded');
      expect(bloc.canUndo, isFalse);

      bloc.redo();
      expect(show(bloc.state), 'data reloaded');
      expect(observer.log.where((entry) => !entry.startsWith('change')), [
        'event Undo',
        'transition Undo',
        'event Undo',
        'transition Undo',
        'event Redo',
        'transition Redo',
      ]);
    });

    test('still loads after an undo', () async {
      final _NoteBloc bloc = _NoteBloc(() async => 'loaded')
        ..add(const _Requested());
      addTearDown(bloc.close);
      await pumpEventQueue();
      bloc.add(const _Written('written'));
      await pumpEventQueue();
      bloc.undo();

      bloc.load = () async => 'reloaded';
      await bloc.noteTask.refresh();

      expect(show(bloc.state), 'data reloaded');
      expect(bloc.canRedo, isFalse);
    });
  });
}
