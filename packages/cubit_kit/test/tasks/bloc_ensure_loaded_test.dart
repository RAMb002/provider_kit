import 'dart:async';

import 'package:bloc_concurrency/bloc_concurrency.dart';
import 'package:cubit_kit/cubit_kit.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/items_bloc.dart';
import '../helpers/uncaught_errors.dart';

typedef _AccountState = ({AsyncState<String> user, AsyncState<String> orders});

/// Loads the orders of a user that another task loads.
class _AccountBloc extends SourceBloc<String, _AccountState> {
  _AccountBloc()
    : super((user: const AsyncInitial(), orders: const AsyncInitial())) {
    on<String>((event, emit) {
      events.add(event);
      return event == 'user' ? userTask.refresh() : ordersTask.refresh();
    });
  }

  final List<String> events = [];
  final List<Completer<String>> users = [];
  final List<Object> errors = [];

  late final FutureTask<String> userTask = futureTask(
    build: () {
      users.add(Completer());
      return users.last.future;
    },
    loadEvent: 'user',
    select: (state) => state.user,
    update: (state, user) => (user: user, orders: state.orders),
  );

  late final FutureTask<String> ordersTask = futureTask(
    build: () async => 'orders of ${await userTask.ensureLoaded()}',
    loadEvent: 'orders',
    select: (state) => state.orders,
    update: (state, orders) => (user: state.user, orders: orders),
  );

  @override
  void onError(Object error, StackTrace stackTrace) {
    super.onError(error, stackTrace);
    errors.add(error);
  }
}

/// Handles every event, a load or a job, one after another.
class _SequentialBloc extends SourceBloc<Object, AsyncState<int>> {
  _SequentialBloc() : super(const AsyncInitial()) {
    on<Object>((event, emit) {
      return event is Future<void> Function() ? event() : task.refresh();
    }, transformer: sequential());
  }

  int builds = 0;

  late final FutureTask<int> task = futureTask(
    build: () async => ++builds,
    loadEvent: 'load',
  );
}

void main() {
  group('ensureLoaded in an event handler', () {
    test('returns the data without loading', () async {
      final ItemsBloc bloc = await withItems(ItemsBloc());

      bloc.handle((emit) async {
        final String items = await bloc.itemsTask.ensureLoaded();
        emit(bloc.state.copyWith(filter: 'order of $items'));
      });
      await pumpEventQueue();

      expect(bloc.transitions, ['Handled: order of first']);
      expect(bloc.loads, hasLength(1));
      expect(bloc.added, hasLength(1));
    });

    test('loads in this handler when there is no data', () async {
      final ItemsBloc bloc = closeAfterTest(ItemsBloc());

      bloc.handle((emit) async {
        final String items = await bloc.itemsTask.ensureLoaded();
        emit(bloc.state.copyWith(filter: 'order of $items'));
      });
      await pumpEventQueue();
      bloc.completeLoad('first');
      await pumpEventQueue();

      expect(bloc.transitions, [
        'Handled: loading',
        'Handled: data first',
        'Handled: order of first',
      ]);
      expect(bloc.added, hasLength(1));
    });

    test('waits for the load that is running', () async {
      final ItemsBloc bloc = closeAfterTest(ItemsBloc())
        ..add(const ItemsRequested());
      await pumpEventQueue();
      String? items;

      bloc.handle((_) async => items = await bloc.itemsTask.ensureLoaded());
      await pumpEventQueue();
      bloc.completeLoad('first');
      await pumpEventQueue();

      expect(items, 'first');
      expect(bloc.loads, hasLength(1));
      expect(bloc.added, hasLength(2));
    });

    test(
      'stops the handler when the load fails, and reports it once',
      () async {
        final ItemsBloc bloc = closeAfterTest(ItemsBloc())
          ..add(const ItemsRequested());
        await pumpEventQueue();
        final List<String> steps = [];

        bloc.handle((_) async {
          await bloc.itemsTask.ensureLoaded();
          steps.add('after');
        });
        await pumpEventQueue();
        bloc.failLoad('offline');
        await pumpEventQueue();

        expect(steps, isEmpty);
        expect(bloc.errors, ['offline']);
        expect(bloc.done, hasLength(2));
      },
    );

    test('reports the first error of a stream once', () async {
      final ItemsBloc bloc = closeAfterTest(ItemsBloc());

      bloc.handle((_) => bloc.liveTask.ensureLoaded());
      await pumpEventQueue();
      bloc.streams.single.addError('offline');
      await pumpEventQueue();

      expect(show(bloc.state.live), 'error offline');
      expect(bloc.errors, ['offline']);
    });

    test('waits for the rebuild that was requested outside', () async {
      final ItemsBloc bloc = await withItems(ItemsBloc());
      final List<String> items = [];

      // The request is still queued when this handler starts.
      bloc.handle((_) async => items.add(await bloc.itemsTask.ensureLoaded()));
      unawaited(bloc.itemsTask.rebuild());
      await pumpEventQueue();
      expect(items, isEmpty);

      bloc.completeLoad('second');
      await pumpEventQueue();
      expect(items, ['second']);
    });

    test('waits for the rebuild that was requested during a load', () async {
      final ItemsBloc bloc = closeAfterTest(ItemsBloc())
        ..add(const ItemsRequested());
      await pumpEventQueue();
      final List<String> items = [];

      bloc.handle((_) async => items.add(await bloc.itemsTask.ensureLoaded()));
      unawaited(bloc.itemsTask.rebuild());
      bloc.completeLoad('old');
      await pumpEventQueue();
      expect(items, isEmpty);

      bloc.completeLoad('new');
      await pumpEventQueue();
      expect(items, ['new']);
    });

    test('does not wait for an event that this handler blocks', () async {
      final _SequentialBloc bloc = _SequentialBloc()..add('load');
      addTearDown(bloc.close);
      await pumpEventQueue();
      final List<int> data = [];

      bloc.add(() async {
        // The load event waits until this handler is done.
        unawaited(Zone.root.run(bloc.task.rebuild));
        data.add(await bloc.task.ensureLoaded());
      });
      await pumpEventQueue();

      expect(data, [2]);
      expect(bloc.state, const AsyncData<int>(3));
    });

    test('fails the handler when the load is stopped', () async {
      final List<Object> uncaught = await runCatchingUncaught(() async {
        final ItemsBloc bloc = ItemsBloc();
        bloc.handle((_) => bloc.itemsTask.ensureLoaded());
        await pumpEventQueue();

        bloc.itemsTask.stopBuild();
        await pumpEventQueue();
        expect(bloc.errors.single, isStateError);
        await bloc.close();
      });

      expect(uncaught.single, isStateError);
    });

    test('adds no event when it is stopped at once', () async {
      final ItemsBloc bloc = closeAfterTest(ItemsBloc());
      final Future<String> items = bloc.itemsTask.ensureLoaded();

      bloc.itemsTask.stopBuild();

      await expectLater(items, throwsStateError);
      await pumpEventQueue();
      expect(bloc.added, isEmpty);
      expect(bloc.loads, isEmpty);
    });

    test('stops the handler quietly when the Bloc closes', () async {
      final ItemsBloc bloc = closeAfterTest(ItemsBloc());
      final List<String> steps = [];
      bloc.handle((_) async {
        await bloc.itemsTask.ensureLoaded();
        steps.add('after');
      });
      await pumpEventQueue();

      await bloc.close();
      await pumpEventQueue();

      expect(steps, isEmpty);
      expect(bloc.errors, isEmpty);
      expect(bloc.done, hasLength(1));
    });

    test('stops a cancelled handler quietly', () async {
      final ItemsBloc bloc = closeAfterTest(
        ItemsBloc(onHandled: restartable()),
      );
      final Completer<void> gate = Completer();
      final List<String> steps = [];
      bloc.handle((_) async {
        await gate.future;
        await bloc.itemsTask.ensureLoaded();
        steps.add('after');
      });
      await pumpEventQueue();
      bloc.handle((_) {});
      await pumpEventQueue();

      gate.complete();
      await pumpEventQueue();

      expect(steps, isEmpty);
      expect(bloc.errors, isEmpty);
      expect(bloc.loads, isEmpty);
      expect(bloc.done, hasLength(2));
    });

    test(
      'never spins in a cancelled handler while a load is requested',
      () async {
        final ItemsBloc bloc = closeAfterTest(
          ItemsBloc(onHandled: restartable()),
        );
        final Completer<void> gate = Completer();
        final Completer<void> beforeLoad = Completer();
        bloc
          ..beforeLoad = (() => beforeLoad.future)
          ..handle((_) async {
            await gate.future;
            await bloc.itemsTask.ensureLoaded();
          });
        await pumpEventQueue();
        bloc.handle((_) {});
        unawaited(bloc.itemsTask.refresh());
        await pumpEventQueue();

        // Loading again and again here would block every timer.
        gate.complete();
        await Future<void>.delayed(const Duration(milliseconds: 1));
        expect(bloc.done, hasLength(2));

        beforeLoad.complete();
        await pumpEventQueue();
        bloc.completeLoad('first');
        await pumpEventQueue();
        expect(bloc.state.items, const AsyncData<String>('first'));
      },
    );
  });

  group('ensureLoaded outside an event handler', () {
    test('returns the data without an event', () async {
      final ItemsBloc bloc = await withItems(ItemsBloc());

      expect(await bloc.itemsTask.ensureLoaded(), 'first');
      expect(bloc.added, isEmpty);
    });

    test('adds the load event when there is no data', () async {
      final ItemsBloc bloc = closeAfterTest(ItemsBloc());

      final Future<String> items = bloc.itemsTask.ensureLoaded();
      await pumpEventQueue();
      expect(bloc.added, [const ItemsRequested()]);
      bloc.completeLoad('first');

      expect(await items, 'first');
      expect(bloc.transitions.last, 'ItemsRequested: data first');
    });

    test('waits for the load that is running', () async {
      final ItemsBloc bloc = closeAfterTest(ItemsBloc())
        ..add(const ItemsRequested());
      await pumpEventQueue();

      final Future<String> items = bloc.itemsTask.ensureLoaded();
      await pumpEventQueue();
      bloc.completeLoad('first');

      expect(await items, 'first');
      expect(bloc.added, hasLength(1));
    });

    test('fails with the error of the load', () async {
      final ItemsBloc bloc = closeAfterTest(ItemsBloc());

      final Future<String> items = bloc.itemsTask.ensureLoaded();
      await pumpEventQueue();
      bloc.failLoad('offline');

      await expectLater(items, throwsA('offline'));
      expect(bloc.errors, ['offline']);
    });

    test('waits for a rebuild that was just requested', () async {
      final ItemsBloc bloc = await withItems(ItemsBloc());

      unawaited(bloc.itemsTask.rebuild());
      final Future<String> items = bloc.itemsTask.ensureLoaded();
      await pumpEventQueue();
      expect(bloc.added, hasLength(1));
      bloc.completeLoad('second');

      expect(await items, 'second');
    });

    test('returns the data when the event of a rebuild was dropped', () async {
      final ItemsBloc bloc = await withItems(
        ItemsBloc(onItemsRequested: droppable()),
      );
      final Completer<void> gate = Completer();
      bloc
        ..beforeLoad = (() => gate.future)
        ..isSkipped = true
        ..add(const ItemsRequested());
      await pumpEventQueue();
      // The handler above is still running, so this event is dropped.
      await bloc.itemsTask.rebuild();

      expect(await bloc.itemsTask.ensureLoaded(), 'first');
      expect(bloc.added, hasLength(2));
      expect(bloc.loads, hasLength(1));

      gate.complete();
    });

    test('fails when the handler of the load event does not load', () async {
      final ItemsBloc bloc = closeAfterTest(ItemsBloc())..isSkipped = true;

      await expectLater(bloc.itemsTask.ensureLoaded(), throwsStateError);

      expect(bloc.added, hasLength(1));
      expect(bloc.loads, isEmpty);
    });

    test('fails when the Bloc closes', () async {
      final ItemsBloc bloc = closeAfterTest(ItemsBloc());
      final Future<String> items = bloc.itemsTask.ensureLoaded();
      await pumpEventQueue();

      final Future<void> closed = bloc.close();

      await expectLater(items, throwsStateError);
      await closed;
    });
  });

  group('ensureLoaded in the build of another task', () {
    test('loads both in the handler of the event', () async {
      final _AccountBloc bloc = _AccountBloc()..add('orders');
      addTearDown(bloc.close);
      await pumpEventQueue();
      expect(show(bloc.state.user), 'loading');
      expect(show(bloc.state.orders), 'loading');

      bloc.users.single.complete('ada');
      await pumpEventQueue();

      expect(show(bloc.state.orders), 'data orders of ada');
      expect(bloc.events, ['orders']);
    });

    test('joins a load that another event started', () async {
      final _AccountBloc bloc = _AccountBloc()
        ..add('user')
        ..add('orders');
      addTearDown(bloc.close);
      await pumpEventQueue();

      bloc.users.single.complete('ada');
      await pumpEventQueue();

      expect(show(bloc.state.orders), 'data orders of ada');
    });

    test('shows the failure in both, and one retry loads both', () async {
      final _AccountBloc bloc = _AccountBloc()..add('orders');
      addTearDown(bloc.close);
      await pumpEventQueue();
      bloc.users.single.completeError('offline');
      await pumpEventQueue();
      expect(show(bloc.state.user), 'error offline');
      expect(show(bloc.state.orders), 'error offline');
      // Both tasks report their failed load.
      expect(bloc.errors, ['offline', 'offline']);

      (bloc.state.orders as AsyncError<String>).onRetry!();
      await pumpEventQueue();
      bloc.users.last.complete('ada');
      await pumpEventQueue();

      expect(show(bloc.state.user), 'data ada');
      expect(show(bloc.state.orders), 'data orders of ada');
      expect(bloc.events, ['orders', 'orders']);
    });
  });
}
