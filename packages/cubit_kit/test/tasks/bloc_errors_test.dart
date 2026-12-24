import 'dart:async';

import 'package:cubit_kit/cubit_kit.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/items_bloc.dart';
import '../helpers/recording_observer.dart';
import '../helpers/uncaught_errors.dart';

/// A Bloc whose [onError] can fail.
class _FailingHookBloc extends SourceBloc<int, AsyncState<int>> {
  _FailingHookBloc({this.hookError}) : super(const AsyncInitial()) {
    on<int>((event, emit) => task.refresh());
  }

  final Object? hookError;
  final List<String> calls = [];

  late final FutureTask<int> task = futureTask(
    build: () async => throw 'offline',
    loadEvent: 0,
    onError: (error, stackTrace) => calls.add('task $error'),
  );

  @override
  void onError(Object error, StackTrace stackTrace) {
    super.onError(error, stackTrace);
    calls.add('bloc $error');
    if (hookError case final Object error) throw error;
  }
}

/// A Bloc whose `update` fails for the data of a stream.
class _FailingUpdateBloc extends SourceBloc<int, AsyncState<int>> {
  _FailingUpdateBloc() : super(const AsyncInitial()) {
    on<int>((event, emit) => task.refresh());
  }

  final List<Object> errors = [];

  late final StreamTask<int> task = streamTask(
    build: () => Stream.value(1),
    loadEvent: 0,
    select: (state) => state,
    update: (state, next) => next.isData ? throw 'bug' : next,
  );

  @override
  void onError(Object error, StackTrace stackTrace) {
    super.onError(error, stackTrace);
    errors.add(error);
  }
}

/// An error with value equality, like those of the equatable package.
final class _Offline {
  _Offline();

  @override
  bool operator ==(Object other) => other is _Offline;

  @override
  int get hashCode => 0;
}

// An uncaught error fails a test, so these also check that nothing is
// reported a second time as the failure of the handler.
void main() {
  group('A failed load', () {
    test('is emitted, and reported once', () async {
      final RecordingObserver observer = recordObserver();
      final ItemsBloc bloc = closeAfterTest(ItemsBloc())
        ..add(const ItemsRequested());
      await pumpEventQueue();
      bloc.failLoad('offline');
      await pumpEventQueue();

      expect(bloc.transitions, [
        'ItemsRequested: loading',
        'ItemsRequested: error offline',
      ]);
      expect(bloc.errors, ['offline']);
      expect(bloc.taskErrors, ['offline']);
      expect(observer.errors, ['offline']);
      expect(observer.log.last, 'done ItemsRequested');
    });

    test('keeps the data', () async {
      final ItemsBloc bloc = await withItems(ItemsBloc());

      bloc.add(const ItemsRequested());
      await pumpEventQueue();
      bloc.failLoad('offline');
      await pumpEventQueue();

      expect(bloc.transitions, isEmpty);
      expect(bloc.errors, ['offline']);
      expect(bloc.done, hasLength(1));
    });

    test('stops a handler that awaits it', () async {
      final ItemsBloc bloc = closeAfterTest(ItemsBloc());
      final List<String> steps = [];

      bloc.handle((_) async {
        steps.add('before');
        await bloc.itemsTask.refresh();
        steps.add('after');
      });
      await pumpEventQueue();
      bloc.failLoad('offline');
      await pumpEventQueue();

      expect(steps, ['before']);
      expect(bloc.errors, ['offline']);
      expect(bloc.done, hasLength(1));
    });

    test('can be caught in the handler', () async {
      final ItemsBloc bloc = closeAfterTest(ItemsBloc());

      bloc.handle((emit) async {
        try {
          await bloc.itemsTask.rebuild();
        } catch (error) {
          emit(bloc.state.copyWith(filter: 'caught $error'));
        }
      });
      await pumpEventQueue();
      bloc.failLoad('offline');
      await pumpEventQueue();

      expect(bloc.transitions.last, 'Handled: caught offline');
      expect(bloc.errors, ['offline']);
    });

    test('does not stop a handler that does not await it', () async {
      final ItemsBloc bloc = closeAfterTest(ItemsBloc());

      bloc.handle((emit) async {
        unawaited(bloc.itemsTask.refresh());
        await pumpEventQueue();
        bloc.failLoad('offline');
        await pumpEventQueue();
        emit(bloc.state.copyWith(filter: 'after'));
      });
      await pumpEventQueue(times: 100);

      expect(bloc.transitions.last, 'Handled: after');
      expect(bloc.errors, ['offline']);
    });

    test('is reported once to every handler that awaits it', () async {
      final ItemsBloc bloc = closeAfterTest(ItemsBloc());
      bloc
        ..add(const ItemsRequested())
        ..handle((_) => bloc.itemsTask.refresh())
        ..handle((_) => bloc.itemsTask.ensureLoaded());
      await pumpEventQueue();
      bloc.failLoad('offline');
      await pumpEventQueue();

      expect(bloc.errors, ['offline']);
      expect(bloc.done, hasLength(3));
    });

    test('is reported beside the failure of another task', () async {
      final ItemsBloc bloc = closeAfterTest(ItemsBloc())
        ..open = () => throw 'no socket';

      bloc.handle((_) async {
        await Future.wait([bloc.liveTask.refresh(), bloc.itemsTask.refresh()]);
      });
      await pumpEventQueue();
      bloc.failLoad('offline');
      await pumpEventQueue();

      expect(bloc.errors, ['no socket', 'offline']);
      expect(bloc.done, hasLength(1));
    });

    test('is not reported when another build has replaced it', () async {
      final ItemsBloc bloc = closeAfterTest(ItemsBloc())
        ..add(const FilterChanged('a'));
      await pumpEventQueue();
      bloc.add(const FilterChanged('b'));
      await pumpEventQueue();

      bloc.loads.first.result.completeError('old');
      bloc.completeLoad('new');
      await pumpEventQueue();

      expect(bloc.errors, isEmpty);
      expect(bloc.state.items, const AsyncData<String>('new'));
    });

    test('calls onError of the Bloc, then of the task', () async {
      final _FailingHookBloc bloc = _FailingHookBloc()..add(0);
      addTearDown(bloc.close);

      await pumpEventQueue();

      expect(bloc.calls, ['bloc offline', 'task offline']);
    });

    test('calls onError of the task even when the one before throws', () async {
      final List<Object> uncaught = await runCatchingUncaught(() async {
        final _FailingHookBloc bloc = _FailingHookBloc(hookError: 'hook')
          ..add(0);
        await pumpEventQueue();
        await bloc.close();

        expect(bloc.calls, ['bloc offline', 'task offline']);
      });

      expect(uncaught, ['hook']);
    });
  });

  group('A failing handler', () {
    test('is reported like in any Bloc', () async {
      final RecordingObserver observer = recordObserver();
      final List<Object> uncaught = await runCatchingUncaught(() async {
        final ItemsBloc bloc = ItemsBloc()..handle((_) => throw 'bug');
        await pumpEventQueue();
        await bloc.close();
      });

      expect(uncaught, ['bug']);
      expect(observer.log, [
        'create',
        'event Handled',
        'error bug',
        'done Handled with bug',
        'close',
      ]);
    });

    test('is reported like in any Bloc after its load is done', () async {
      final RecordingObserver observer = recordObserver();
      final List<Object> uncaught = await runCatchingUncaught(() async {
        final ItemsBloc bloc = ItemsBloc();
        bloc.handle((_) async {
          try {
            await bloc.itemsTask.refresh();
          } catch (_) {
            throw 'bug';
          }
        });
        await pumpEventQueue();
        bloc.failLoad('offline');
        await pumpEventQueue();
        await bloc.close();
      });

      expect(uncaught, ['bug']);
      expect(observer.errors, ['offline', 'bug']);
      expect(observer.log, contains('done Handled with bug'));
    });

    test('is reported, even when its error equals that of a load', () async {
      final _Offline own = _Offline();
      final List<Object> uncaught = await runCatchingUncaught(() async {
        final ItemsBloc bloc = ItemsBloc();
        bloc.handle((_) async {
          try {
            await bloc.itemsTask.refresh();
          } catch (_) {
            throw own;
          }
        });
        await pumpEventQueue();
        bloc.failLoad(_Offline());
        await pumpEventQueue();
        expect(bloc.errors, hasLength(2));
        expect(bloc.errors.last, same(own));
        await bloc.close();
      });

      expect(uncaught.single, same(own));
    });

    test('is reported at once, while its load goes on', () async {
      final List<Object> uncaught = await runCatchingUncaught(() async {
        final ItemsBloc bloc = ItemsBloc();
        bloc.handle((_) {
          bloc.itemsTask.refresh();
          throw 'bug';
        });
        await pumpEventQueue();
        expect(bloc.errors, ['bug']);
        expect(bloc.done, isEmpty);

        bloc.completeLoad('first');
        await pumpEventQueue();
        expect(bloc.transitions.last, 'Handled: data first');
        expect(bloc.errors, ['bug']);
        expect(bloc.done, hasLength(1));
        await bloc.close();
      });

      expect(uncaught, ['bug']);
    });
  });

  group('An error thrown by update', () {
    test('for the data of a stream is emitted, and reported once', () async {
      final _FailingUpdateBloc bloc = _FailingUpdateBloc()..add(0);
      addTearDown(bloc.close);
      await pumpEventQueue();

      expect(show(bloc.state), 'error bug');
      expect(bloc.errors, ['bug']);
    });

    test('is reported once when the load is awaited', () async {
      final List<Object> uncaught = await runCatchingUncaught(() async {
        final ItemsBloc bloc = ItemsBloc()
          ..updateError = 'bug'
          ..add(const ItemsRequested());
        await pumpEventQueue();

        expect(bloc.errors, ['bug']);
        expect(bloc.done, hasLength(1));
        await bloc.close();
      });

      expect(uncaught, ['bug']);
    });

    test('is not lost when nothing awaits the load', () async {
      final List<Object> uncaught = await runCatchingUncaught(() async {
        final ItemsBloc bloc = ItemsBloc()..updateError = 'bug';
        bloc.handle((_) {
          bloc.itemsTask.refresh();
        });
        await pumpEventQueue();

        expect(bloc.errors, ['bug']);
        expect(bloc.done, hasLength(1));
        await bloc.close();
      });

      expect(uncaught, ['bug']);
    });
  });
}
