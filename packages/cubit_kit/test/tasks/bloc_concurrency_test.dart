import 'dart:async';

import 'package:bloc_concurrency/bloc_concurrency.dart';
import 'package:cubit_kit/cubit_kit.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/items_bloc.dart';

void main() {
  group('droppable', () {
    test('drops the events during a load', () async {
      final ItemsBloc bloc =
          closeAfterTest(ItemsBloc(onItemsRequested: droppable()))
            ..add(const ItemsRequested())
            ..add(const ItemsRequested());
      await pumpEventQueue();
      bloc.add(const ItemsRequested());
      await pumpEventQueue();
      bloc.completeLoad('first');
      await pumpEventQueue();
      expect(bloc.loads, hasLength(1));
      expect(bloc.done, hasLength(1));

      bloc.add(const ItemsRequested());
      await pumpEventQueue();
      expect(bloc.loads, hasLength(2));
    });

    test('drops them during a load that the handler does not await', () async {
      final ItemsBloc bloc = await withItems(
        ItemsBloc(onFilterChanged: droppable()),
      );

      bloc.add(const FilterChanged('a'));
      await pumpEventQueue();
      bloc.add(const FilterChanged('b'));
      await pumpEventQueue();

      expect(bloc.state.filter, 'a');
      expect(bloc.loads, hasLength(2));
    });
  });

  group('sequential', () {
    test('starts the next load after this one', () async {
      final ItemsBloc bloc = closeAfterTest(
        ItemsBloc(onFilterChanged: sequential()),
      )..add(const FilterChanged('a'));
      await pumpEventQueue();
      bloc.add(const FilterChanged('b'));
      await pumpEventQueue();
      expect(bloc.state.filter, 'a');
      expect(bloc.loads, hasLength(1));

      bloc.completeLoad('of a');
      await pumpEventQueue();
      expect(bloc.state.filter, 'b');
      bloc.completeLoad('of b');
      await pumpEventQueue();

      expect(bloc.transitions, [
        'FilterChanged: a',
        'FilterChanged: loading',
        'FilterChanged: data of a',
        'FilterChanged: b',
        'FilterChanged: loading',
        'FilterChanged: data of b',
      ]);
    });

    test('starts it after a failed load too', () async {
      final ItemsBloc bloc =
          closeAfterTest(ItemsBloc(onItemsRequested: sequential()))
            ..add(const ItemsRequested())
            ..add(const ItemsRequested());
      await pumpEventQueue();

      bloc.failLoad('offline');
      await pumpEventQueue();
      bloc.completeLoad('second');
      await pumpEventQueue();

      expect(bloc.loads, hasLength(2));
      expect(bloc.state.items, const AsyncData<String>('second'));
    });
  });

  group('restartable', () {
    test('lets the newest handler emit the load that they share', () async {
      final ItemsBloc bloc = closeAfterTest(
        ItemsBloc(onItemsRequested: restartable()),
      )..add(const ItemsRequested());
      await pumpEventQueue();
      bloc.add(const ItemsRequested());
      await pumpEventQueue();

      bloc.completeLoad('first');
      await pumpEventQueue();

      expect(bloc.loads, hasLength(1));
      expect(bloc.state.items, const AsyncData<String>('first'));
      expect(bloc.done, hasLength(2));
      expect(bloc.added, hasLength(2));
    });

    test('keeps only the result of the newest rebuild', () async {
      final ItemsBloc bloc = closeAfterTest(
        ItemsBloc(onFilterChanged: restartable()),
      )..add(const FilterChanged('a'));
      await pumpEventQueue();
      bloc.add(const FilterChanged('b'));
      await pumpEventQueue();

      bloc.loads.first.result.complete('of a');
      bloc.completeLoad('of b');
      await pumpEventQueue();

      expect(bloc.transitions, [
        'FilterChanged: a',
        'FilterChanged: loading',
        'FilterChanged: b',
        'FilterChanged: data of b',
      ]);
    });

    test('ignores the loads of a cancelled handler', () async {
      final ItemsBloc bloc = await withItems(
        ItemsBloc(onHandled: restartable()),
      );

      // A search that waits until the typing stops.
      for (final String query in ['a', 'ab', 'abc']) {
        bloc.handle((emit) async {
          emit(bloc.state.copyWith(filter: query));
          await Future<void>.delayed(const Duration(milliseconds: 10));
          await bloc.itemsTask.rebuild();
        });
      }
      await Future<void>.delayed(const Duration(milliseconds: 40));
      await pumpEventQueue();

      expect(bloc.loads.map((load) => load.filter), ['all', 'abc']);
      expect(bloc.added, hasLength(3));
      expect(bloc.done, hasLength(2));
    });

    test('never repeats a load event whose handler waits first', () async {
      final List<Completer<void>> gates = [];
      final ItemsBloc bloc =
          closeAfterTest(ItemsBloc(onItemsRequested: restartable()))
            ..beforeLoad = () {
              gates.add(Completer());
              return gates.last.future;
            }
            ..add(const ItemsRequested());
      await pumpEventQueue();
      bloc.add(const ItemsRequested());
      await pumpEventQueue();

      gates.first.complete();
      await pumpEventQueue();
      expect(bloc.added, hasLength(2));
      expect(bloc.loads, isEmpty);

      gates.last.complete();
      await pumpEventQueue();
      bloc.completeLoad('first');
      await pumpEventQueue();
      expect(bloc.state.items, const AsyncData<String>('first'));
      expect(bloc.added, hasLength(2));
    });

    test('lets a cancelled handler wait for the running load', () async {
      final ItemsBloc bloc = closeAfterTest(
        ItemsBloc(onHandled: restartable()),
      );
      final Completer<void> gate = Completer();
      final List<String> steps = [];
      bloc.handle((_) async {
        await gate.future;
        await bloc.itemsTask.refresh();
        steps.add('after ${show(bloc.state.items)}');
      });
      await pumpEventQueue();
      bloc.handle((_) => bloc.itemsTask.refresh());
      await pumpEventQueue();

      gate.complete();
      await pumpEventQueue();
      expect(steps, isEmpty);

      bloc.completeLoad('first');
      await pumpEventQueue();
      expect(steps, ['after data first']);
      expect(bloc.loads, hasLength(1));
    });

    test('lets any handler that waits for a load emit its states', () async {
      final ItemsBloc bloc = closeAfterTest(ItemsBloc(onHandled: restartable()))
        ..isSkipped = true;
      bloc
        ..beforeLoad = bloc.itemsTask.ensureLoaded
        ..handle((_) => bloc.itemsTask.refresh());
      await pumpEventQueue();
      // Its handler only waits for the data, see beforeLoad.
      bloc.add(const ItemsRequested());
      await pumpEventQueue();
      bloc.handle((_) {});
      await pumpEventQueue();

      bloc.completeLoad('first');
      await pumpEventQueue();

      expect(bloc.transitions, [
        'Handled: loading',
        'ItemsRequested: data first',
      ]);
      expect(bloc.loads, hasLength(1));
      expect(bloc.added, hasLength(3));
    });

    test('lets the newest of the waiting handlers emit its states', () async {
      final ItemsBloc bloc = closeAfterTest(
        ItemsBloc(onHandled: restartable()),
      );
      bloc
        ..open = () async* {
          yield (await bloc.itemsTask.ensureLoaded()).length;
        }
        ..handle((_) => bloc.itemsTask.refresh());
      await pumpEventQueue();
      // Both wait for the items, the second one in the build of its stream.
      bloc
        ..add(const ItemsRequested())
        ..add(const LiveRequested());
      await pumpEventQueue();
      bloc.handle((_) {});
      await pumpEventQueue();

      bloc.completeLoad('first');
      await pumpEventQueue();

      expect(bloc.transitions, [
        'Handled: loading',
        'LiveRequested: loading',
        'LiveRequested: data first',
        'LiveRequested: data 5',
      ]);
      expect(bloc.loads, hasLength(1));
    });

    test('lets a build that changed hands load another task', () async {
      final ItemsBloc bloc = closeAfterTest(
        ItemsBloc(onItemsRequested: restartable()),
      );
      final Completer<void> gate = Completer();
      bloc
        ..load = () async {
          await gate.future;
          return 'with ${await bloc.liveTask.ensureLoaded()}';
        }
        ..add(const ItemsRequested());
      await pumpEventQueue();
      bloc.add(const ItemsRequested());
      await pumpEventQueue();

      gate.complete();
      await pumpEventQueue();
      bloc.streams.single.add(1);
      await pumpEventQueue();

      expect(bloc.state.items, const AsyncData<String>('with 1'));
      expect(bloc.added, [const ItemsRequested(), const ItemsRequested()]);
      expect(bloc.errors, isEmpty);
    });

    test('moves the load inside a build with that build', () async {
      final ItemsBloc bloc = closeAfterTest(
        ItemsBloc(onItemsRequested: restartable()),
      );
      bloc
        ..load = () async {
          return 'with ${await bloc.liveTask.ensureLoaded()}';
        }
        ..add(const ItemsRequested());
      await pumpEventQueue();
      bloc.add(const ItemsRequested());
      await pumpEventQueue();

      bloc.streams.single.add(1);
      await pumpEventQueue();

      expect(bloc.state.items, const AsyncData<String>('with 1'));
      expect(bloc.added, [const ItemsRequested(), const ItemsRequested()]);
      expect(bloc.streams, hasLength(1));
      expect(bloc.errors, isEmpty);
    });

    test('lets a build without a handler load another task', () async {
      final ItemsBloc bloc = closeAfterTest(
        ItemsBloc(onHandled: restartable()),
      );
      final Completer<void> gate = Completer();
      bloc
        ..load = () async {
          await gate.future;
          return 'with ${await bloc.liveTask.ensureLoaded()}';
        }
        ..handle((_) => bloc.itemsTask.refresh());
      await pumpEventQueue();
      bloc.handle((_) {});
      await pumpEventQueue();

      gate.complete();
      await pumpEventQueue();
      expect(bloc.added.last, const LiveRequested());
      bloc.streams.single.add(1);
      await pumpEventQueue();

      expect(bloc.state.items, const AsyncData<String>('with 1'));
      expect(bloc.added.last, const ItemsRequested());
      expect(bloc.streams, hasLength(1));
      expect(bloc.errors, isEmpty);
    });

    test('loads again when no other handler can emit the result', () async {
      final ItemsBloc bloc = closeAfterTest(
        ItemsBloc(onHandled: restartable()),
      );
      bloc.handle((_) => bloc.itemsTask.refresh());
      await pumpEventQueue();
      bloc.handle((_) {});
      await pumpEventQueue();
      expect(bloc.state.items, const AsyncLoading<String>());

      bloc.completeLoad('lost');
      await pumpEventQueue();
      expect(bloc.added.last, const ItemsRequested());
      expect(bloc.loads, hasLength(2));

      bloc.completeLoad('second');
      await pumpEventQueue();
      expect(bloc.transitions.last, 'ItemsRequested: data second');
      expect(bloc.done, hasLength(3));
    });

    test('loads again with a rebuild when a rebuild was lost', () async {
      final ItemsBloc bloc = await withItems(
        ItemsBloc(onHandled: restartable()),
      );

      bloc.handle((_) async {
        await null;
        // Cancels this handler before its rebuild starts.
        bloc.handle((_) {});
        await bloc.itemsTask.rebuild();
      });
      await pumpEventQueue();
      expect(bloc.transitions, ['ItemsRequested: loading']);

      bloc.completeLoad('second');
      await pumpEventQueue();
      expect(bloc.transitions.last, 'ItemsRequested: data second');
      expect(bloc.loads, hasLength(2));
    });

    test('reports a failure once to a cancelled handler', () async {
      final ItemsBloc bloc =
          closeAfterTest(ItemsBloc(onItemsRequested: restartable()))
            ..add(const ItemsRequested())
            ..add(const ItemsRequested())
            ..add(const ItemsRequested());
      await pumpEventQueue();

      bloc.failLoad('offline');
      await pumpEventQueue();

      expect(bloc.errors, ['offline']);
      expect(bloc.done, hasLength(3));
    });
  });

  test('A task belongs only to the handlers of its own Bloc', () async {
    final ItemsBloc cart = closeAfterTest(ItemsBloc());
    final ItemsBloc shop = closeAfterTest(ItemsBloc());

    shop.handle((_) async {
      await cart.itemsTask.refresh();
      await shop.itemsTask.refresh();
    });
    await pumpEventQueue();
    expect(cart.transitions, ['ItemsRequested: loading']);
    expect(shop.loads, isEmpty);

    cart.completeLoad('cart');
    await pumpEventQueue();
    shop.completeLoad('shop');
    await pumpEventQueue();
    expect(cart.transitions.last, 'ItemsRequested: data cart');
    expect(shop.transitions, ['Handled: loading', 'Handled: data shop']);
  });
}
