// ignore_for_file: invalid_use_of_protected_member

import 'dart:async';

import 'package:cubit_kit/cubit_kit.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/recording_observer.dart';

class _EmptyBloc extends SourceBloc<int, AsyncState<int>> {
  _EmptyBloc() : super(const AsyncInitial());
}

/// Saves notes one at a time, and shows the last result in its state.
class _NotesBloc extends SourceBloc<String, String> {
  _NotesBloc() : super('') {
    on<String>((event, emit) async {
      final MutationResult<String> result = await saveMutation.run(
        () => save(event),
      );
      emit(switch (result) {
        MutationSucceeded(:final String data) => 'saved $data',
        MutationErrored(:final Object error) => 'failed $error',
        MutationIgnored() => 'ignored',
      });
    });
  }

  Future<String> Function(String note) save = (note) async => note;

  late final Mutation<String> saveMutation = mutation();
}

void main() {
  group('A mutation of a Bloc', () {
    test('runs in an event handler, which emits its result', () async {
      final _NotesBloc bloc = _NotesBloc();
      addTearDown(bloc.close);

      bloc.add('milk');
      await pumpEventQueue();
      expect(bloc.state, 'saved milk');

      bloc
        ..save = ((_) => throw 'offline')
        ..add('bread');
      await pumpEventQueue();
      expect(bloc.state, 'failed offline');
    });

    test('is no source of events or states of the Bloc', () async {
      final RecordingObserver observer = recordObserver();
      final _NotesBloc bloc = _NotesBloc();
      addTearDown(bloc.close);

      await bloc.saveMutation.run(() async => 'outside');

      expect(observer.log, ['create']);
      expect(bloc.saveMutation.state.isSuccess, isTrue);
    });

    test('takes its own concurrency', () async {
      final _EmptyBloc bloc = _EmptyBloc();
      addTearDown(bloc.close);
      final Mutation<int> mutation = bloc.mutation(
        concurrency: MutationConcurrency.ignoreIfBusy,
      );

      final Future<MutationResult<int>> first = mutation.run(() async => 1);
      final Future<MutationResult<int>> second = mutation.run(() async => 2);

      expect(await first, isA<MutationSucceeded<int>>());
      expect(await second, isA<MutationIgnored<int>>());
    });

    test('is disposed when the Bloc closes, a group too', () async {
      final _EmptyBloc bloc = _EmptyBloc();
      final Mutation<int> mutation = bloc.mutation();
      final MutationGroup<int> group = bloc.mutationGroup(
        keepAliveStates: const {KeepAliveState.error},
        concurrency: MutationConcurrency.queue,
      );
      final Mutation<int> grouped = group('item');
      expect(group.keepAliveStates, {KeepAliveState.error});
      expect(group.concurrency, MutationConcurrency.queue);

      await bloc.close();

      expect(mutation.isDisposed, isTrue);
      expect(grouped.isDisposed, isTrue);
    });
  });

  group('disposeWith', () {
    test('cancels a subscription before the Bloc handles more', () async {
      final _NotesBloc bloc = _NotesBloc();
      final StreamController<String> notes = StreamController(sync: true);
      addTearDown(notes.close);
      notes.stream.listen(bloc.add).disposeWith(bloc);

      notes.add('milk');
      final Future<void> closed = bloc.close();
      expect(notes.hasListener, isFalse);
      await closed;
    });

    test(
      'still closes when a resource fails, and passes on the error',
      () async {
        final StateError error = StateError('dispose failed');
        final _EmptyBloc bloc = _EmptyBloc();
        final Mutation<int> mutation = bloc.mutation();
        bloc.ownResource(() => throw error);

        await expectLater(bloc.close(), throwsA(same(error)));

        expect(bloc.isClosed, isTrue);
        expect(mutation.isDisposed, isTrue);
      },
    );
  });

  test('A closed Bloc creates no mutation', () async {
    final _EmptyBloc bloc = _EmptyBloc();
    await bloc.close();

    expect(bloc.mutation<int>, throwsStateError);
    expect(bloc.mutationGroup<int>, throwsStateError);
  });
}
