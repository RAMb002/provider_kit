import 'dart:async';

import 'package:bloc_concurrency/bloc_concurrency.dart';
import 'package:cubit_kit/cubit_kit.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/items_bloc.dart';
import '../helpers/recording_observer.dart';

/// Writes each event through a mutation, one after another.
class _OutboxBloc extends SourceBloc<String, List<String>> {
  _OutboxBloc() : super(const []) {
    on<String>((event, emit) async {
      await sendMutation.run(() async {
        await Future<void>.delayed(const Duration(milliseconds: 1));
        sent.add(event);
      });
      emit([...state, event]);
    }, transformer: sequential());
  }

  final List<String> sent = [];

  late final Mutation<void> sendMutation = mutation();
}

/// Creates its task in the first handler that needs it.
class _LateBloc extends SourceBloc<int, AsyncState<int>> {
  _LateBloc() : super(const AsyncInitial()) {
    on<int>((event, emit) async {
      await task.refresh();
      isHandled = true;
    });
  }

  int builds = 0;
  bool isHandled = false;

  late final FutureTask<int> task = futureTask(
    build: () async => ++builds,
    loadEvent: 0,
  );
}

void main() {
  group('Closing a Bloc', () {
    test('ends a running load quietly', () async {
      final ItemsBloc bloc = closeAfterTest(ItemsBloc())
        ..add(const ItemsRequested());
      await pumpEventQueue();

      await bloc.close();
      bloc.completeLoad('late');
      await pumpEventQueue();

      expect(bloc.transitions, ['ItemsRequested: loading']);
      expect(bloc.done, hasLength(1));
      expect(bloc.errors, isEmpty);
      expect(bloc.itemsTask.isDisposed, isTrue);
    });

    test('ignores a load that fails later', () async {
      final ItemsBloc bloc = closeAfterTest(ItemsBloc())
        ..add(const ItemsRequested());
      await pumpEventQueue();

      await bloc.close();
      bloc.failLoad('late');
      await pumpEventQueue();

      expect(bloc.errors, isEmpty);
      expect(bloc.taskErrors, isEmpty);
    });

    test('cancels an open stream, and ends its handler', () async {
      final ItemsBloc bloc = closeAfterTest(ItemsBloc())
        ..add(const LiveRequested());
      await pumpEventQueue();

      await bloc.close();

      expect(bloc.streams.single.hasListener, isFalse);
      expect(bloc.done, hasLength(1));
    });

    test('is not blocked by a stream in a sequential handler', () async {
      final ItemsBloc bloc =
          closeAfterTest(ItemsBloc(onLiveRequested: sequential()))
            ..add(const LiveRequested())
            ..add(const LiveRequested());
      await pumpEventQueue();
      expect(bloc.streams, hasLength(1));

      await bloc.close().timeout(const Duration(seconds: 1));

      expect(bloc.done, hasLength(2));
      expect(bloc.streams, hasLength(1));
    });

    test('releases the callers outside a handler', () async {
      final ItemsBloc bloc = closeAfterTest(ItemsBloc());
      final Future<void> running = bloc.itemsTask.refresh();
      await pumpEventQueue();
      final Future<void> queued = bloc.itemsTask.rebuild();

      final Future<void> closed = bloc.close();

      await expectLater(running, completes);
      await expectLater(queued, completes);
      await closed;
    });

    test('ignores later loads, without an event', () async {
      final ItemsBloc bloc = await withItems(ItemsBloc());
      await bloc.close();

      await bloc.itemsTask.refresh();
      await bloc.itemsTask.rebuild();
      await bloc.itemsTask.invalidate();
      bloc.itemsTask
        ..stopBuild()
        ..startBuild()
        ..publish(const AsyncData('late'));

      expect(bloc.added, isEmpty);
      expect(bloc.errors, isEmpty);
      expect(bloc.state.items, const AsyncData<String>('first'));
    });

    test('never adds a load event for a lost state', () async {
      final ItemsBloc bloc = closeAfterTest(
        ItemsBloc(onHandled: restartable()),
      );
      bloc.handle((_) => bloc.itemsTask.refresh());
      await pumpEventQueue();
      bloc.handle((_) {});
      await pumpEventQueue();

      final Future<void> closed = bloc.close();
      bloc.completeLoad('lost');
      await closed;
      await pumpEventQueue();

      expect(bloc.added, hasLength(2));
      expect(bloc.errors, isEmpty);
    });

    test('still handles the events before it, also their writes', () async {
      final _OutboxBloc bloc = _OutboxBloc()
        ..add('first')
        ..add('second')
        ..add('third');

      await bloc.close();

      expect(bloc.sent, ['first', 'second', 'third']);
      expect(bloc.state, ['first', 'second', 'third']);
      expect(bloc.sendMutation.isDisposed, isTrue);
    });

    test('lets a queued handler create a task, which does nothing', () async {
      final _LateBloc bloc = _LateBloc()..add(0);

      await bloc.close();
      await pumpEventQueue();

      expect(bloc.isHandled, isTrue);
      expect(bloc.builds, 0);
      expect(bloc.task.isDisposed, isTrue);
    });

    test('disposes a task that is created while another one stops', () async {
      final ItemsBloc bloc = ItemsBloc();
      bloc
        ..open = () {
          return StreamController<int>(onCancel: () => bloc.itemsTask).stream;
        }
        ..add(const LiveRequested());
      await pumpEventQueue();

      await bloc.close();

      expect(bloc.itemsTask.isDisposed, isTrue);
      expect(bloc.liveTask.isDisposed, isTrue);
      expect(bloc.done, hasLength(1));
    });

    test('disposes everything, and closes once more without harm', () async {
      final RecordingObserver observer = recordObserver();
      final ItemsBloc bloc = ItemsBloc();
      final Mutation<int> mutation = Mutation<int>().disposeWith(bloc);
      bloc.itemsTask;

      await bloc.close();
      await bloc.close();

      expect(mutation.isDisposed, isTrue);
      expect(bloc.itemsTask.isDisposed, isTrue);
      // A Bloc notifies its observer on every close.
      expect(observer.log, ['create', 'close', 'close']);
    });

    test('at any moment of a load causes no error and no late state', () async {
      for (int microtasks = 0; microtasks < 40; microtasks++) {
        final ItemsBloc bloc = ItemsBloc(onHandled: restartable())
          ..load = () async {
            await null;
            await null;
            return 'data';
          };
        bloc
          ..add(const ItemsRequested())
          ..add(const LiveRequested())
          ..add(const FilterChanged('b'))
          ..handle((_) => bloc.itemsTask.ensureLoaded());
        unawaited(bloc.itemsTask.refresh());
        for (int i = 0; i < microtasks; i++) {
          await null;
        }

        final Future<void> closed = bloc.close();
        final List<String> transitions = [...bloc.transitions];
        await closed.timeout(const Duration(seconds: 1));
        await pumpEventQueue();

        // Handlers still emit until Bloc cancels them, but no task does.
        expect(
          bloc.transitions.skip(transitions.length),
          everyElement('FilterChanged: b'),
          reason: 'closed after $microtasks microtasks',
        );
        expect(bloc.errors, isEmpty, reason: '$microtasks microtasks');
        expect(bloc.emittedOutside, isEmpty);
        expect(bloc.done, hasLength(bloc.added.length));
      }
    });
  });

  test('A plain Bloc also handles the events added before it closes', () async {
    // The behavior that a SourceBloc keeps, see the tests above.
    final _PlainOutbox bloc = _PlainOutbox()
      ..add('first')
      ..add('second');

    await bloc.close();

    expect(bloc.state, ['first', 'second']);
  });
}

class _PlainOutbox extends Bloc<String, List<String>> {
  _PlainOutbox() : super(const []) {
    on<String>((event, emit) async {
      await Future<void>.delayed(const Duration(milliseconds: 1));
      emit([...state, event]);
    }, transformer: sequential());
  }
}
