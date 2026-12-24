import 'dart:async';

import 'package:cubit_kit/cubit_kit.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/items_bloc.dart';

void main() {
  group('A load in an event handler', () {
    test('starts only with an event', () async {
      final ItemsBloc bloc = closeAfterTest(ItemsBloc());
      bloc.itemsTask;

      await pumpEventQueue();

      expect(bloc.loads, isEmpty);
      expect(bloc.added, isEmpty);
      expect(bloc.state.items, const AsyncInitial<String>());
    });

    test('emits its states for the event that started it', () async {
      final ItemsBloc bloc = closeAfterTest(ItemsBloc())
        ..add(const ItemsRequested());
      await pumpEventQueue();
      expect(bloc.transitions, ['ItemsRequested: loading']);

      bloc.completeLoad('first');
      await pumpEventQueue();

      expect(bloc.transitions, [
        'ItemsRequested: loading',
        'ItemsRequested: data first',
      ]);
      expect(bloc.done, [const ItemsRequested()]);
    });

    test('keeps the handler open, although nothing awaits it', () async {
      final ItemsBloc bloc = await withItems(ItemsBloc());

      bloc.add(const FilterChanged('b'));
      await pumpEventQueue();
      expect(bloc.done, isEmpty);

      bloc.completeLoad('second');
      await pumpEventQueue();
      expect(bloc.done, hasLength(1));
      expect(bloc.transitions, [
        'FilterChanged: b',
        'FilterChanged: loading',
        'FilterChanged: data second',
      ]);
    });

    test('keeps it open for a load that starts during another one', () async {
      final ItemsBloc bloc = closeAfterTest(ItemsBloc());
      final Completer<void> gate = Completer();

      bloc.handle((_) {
        bloc.itemsTask.refresh();
        gate.future.then((_) => bloc.liveTask.refresh());
      });
      await pumpEventQueue();
      gate.complete();
      await pumpEventQueue();
      bloc.completeLoad('first');
      await pumpEventQueue();
      expect(bloc.done, isEmpty);

      bloc.streams.single.add(1);
      await pumpEventQueue();
      expect(bloc.transitions.last, 'Handled: data 1');
      expect(bloc.added, hasLength(1));

      await bloc.streams.single.close();
      await pumpEventQueue();
      expect(bloc.done, hasLength(1));
    });

    test('can start after an await', () async {
      final ItemsBloc bloc = closeAfterTest(ItemsBloc());
      final Completer<void> gate = Completer();

      bloc.handle((_) async {
        await gate.future;
        await bloc.itemsTask.refresh();
      });
      await pumpEventQueue();
      expect(bloc.loads, isEmpty);

      gate.complete();
      await pumpEventQueue();
      bloc.completeLoad('first');
      await pumpEventQueue();
      expect(bloc.transitions, ['Handled: loading', 'Handled: data first']);
    });

    test('can start in code that nothing awaits', () async {
      final ItemsBloc bloc = closeAfterTest(ItemsBloc());

      bloc.handle((_) async {
        scheduleMicrotask(bloc.itemsTask.refresh);
        await pumpEventQueue();
      });
      await pumpEventQueue();
      expect(bloc.done, isEmpty);

      bloc.completeLoad('first');
      await pumpEventQueue();
      expect(bloc.added, hasLength(1));
      expect(bloc.transitions, ['Handled: loading', 'Handled: data first']);
      expect(bloc.done, hasLength(1));
    });

    test('keeps the data while it refreshes', () async {
      final ItemsBloc bloc = await withItems(ItemsBloc());

      bloc.add(const ItemsRequested());
      await pumpEventQueue();
      expect(bloc.transitions, isEmpty);

      bloc.completeLoad('second');
      await pumpEventQueue();
      expect(bloc.transitions, ['ItemsRequested: data second']);
    });

    test('joins the build that is running', () async {
      final ItemsBloc bloc = closeAfterTest(ItemsBloc())
        ..add(const ItemsRequested());
      await pumpEventQueue();
      bloc.handle((_) => bloc.itemsTask.refresh());
      await pumpEventQueue();
      expect(bloc.done, isEmpty);

      bloc.completeLoad('first');
      await pumpEventQueue();

      expect(bloc.loads, hasLength(1));
      expect(bloc.done, hasLength(2));
      expect(bloc.transitions, [
        'ItemsRequested: loading',
        'ItemsRequested: data first',
      ]);
    });

    test('drops the result of the build that a rebuild replaced', () async {
      final ItemsBloc bloc = closeAfterTest(ItemsBloc())
        ..add(const FilterChanged('a'));
      await pumpEventQueue();
      bloc.add(const FilterChanged('b'));
      await pumpEventQueue();

      bloc.loads.first.result.complete('old');
      await pumpEventQueue();
      expect(bloc.state.items, const AsyncLoading<String>());

      bloc.completeLoad('new');
      await pumpEventQueue();
      expect(bloc.state.items, const AsyncData<String>('new'));
      expect(bloc.loads.map((load) => load.filter), ['a', 'b']);
      expect(bloc.done, hasLength(2));
    });

    test('starts once for several rebuilds in a row', () async {
      final ItemsBloc bloc = await withItems(ItemsBloc());

      bloc.handle((_) {
        bloc.itemsTask
          ..rebuild()
          ..rebuild();
      });
      await pumpEventQueue();
      expect(bloc.loads, hasLength(2));

      bloc.completeLoad('second');
      await pumpEventQueue();
      expect(bloc.transitions, ['Handled: loading', 'Handled: data second']);
    });

    test('shows the loading message', () async {
      final ItemsBloc bloc = closeAfterTest(ItemsBloc(loadingMessage: 'items'))
        ..add(const ItemsRequested());

      await pumpEventQueue();

      expect(bloc.transitions, ['ItemsRequested: loading items']);
    });

    test('works beside the emits of the handler', () async {
      final ItemsBloc bloc = await withItems(ItemsBloc());

      bloc.handle((emit) async {
        final Future<void> refresh = bloc.itemsTask.refresh();
        emit(bloc.state.copyWith(filter: 'during'));
        await refresh;
        emit(bloc.state.copyWith(filter: 'after'));
      });
      await pumpEventQueue();
      bloc.completeLoad('second');
      await pumpEventQueue();

      expect(bloc.transitions, [
        'Handled: during',
        'Handled: data second',
        'Handled: after',
      ]);
    });

    test('works beside the loads of another task', () async {
      final ItemsBloc bloc = closeAfterTest(ItemsBloc());

      bloc.handle((_) {
        return AsyncOperations.combine([bloc.itemsTask, bloc.liveTask])
            .refresh();
      });
      await pumpEventQueue();
      expect(bloc.state.items.isLoading, isTrue);
      expect(bloc.state.live.isLoading, isTrue);

      bloc.streams.single.add(1);
      await pumpEventQueue();
      await bloc.streams.single.close();
      await pumpEventQueue();
      expect(bloc.state.live, const AsyncData<int>(1));
      expect(bloc.done, isEmpty);

      bloc.completeLoad('first');
      await pumpEventQueue();
      expect(bloc.state.items, const AsyncData<String>('first'));
      expect(bloc.done, hasLength(1));
    });

    test('reloads after a write, with invalidate and refresh', () async {
      final ItemsBloc bloc = await withItems(ItemsBloc());
      final Completer<void> written = Completer();

      bloc.handle((_) async {
        await written.future;
        bloc.itemsTask.invalidate();
        await bloc.itemsTask.refresh();
      });
      // A refresh from before the write, which may miss it.
      bloc.add(const ItemsRequested());
      await pumpEventQueue();
      written.complete();
      await pumpEventQueue();
      expect(bloc.loads, hasLength(3));

      bloc.loads[1].result.complete('without the write');
      bloc.completeLoad('with the write');
      await pumpEventQueue();
      expect(bloc.transitions, ['Handled: data with the write']);
      expect(bloc.done, hasLength(2));
    });

    test('ends the handler of a build that is invalidated', () async {
      final ItemsBloc bloc = closeAfterTest(ItemsBloc())
        ..add(const ItemsRequested());
      await pumpEventQueue();

      bloc.itemsTask.invalidate();
      await pumpEventQueue();
      expect(bloc.done, hasLength(1));

      bloc.completeLoad('ignored');
      await pumpEventQueue();
      expect(bloc.transitions, ['ItemsRequested: loading']);
      expect(bloc.added, hasLength(1));
    });
  });

  test('A handler without a load is done at once', () async {
    final ItemsBloc bloc = closeAfterTest(ItemsBloc())
      ..handle((emit) => emit(const ItemsState(filter: 'b')));

    await pumpEventQueue();

    expect(bloc.transitions, ['Handled: b']);
    expect(bloc.done, hasLength(1));
  });
}
