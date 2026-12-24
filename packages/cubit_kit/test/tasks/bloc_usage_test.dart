import 'dart:async';

import 'package:cubit_kit/cubit_kit.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/items_bloc.dart';

/// Loads in its constructor, like a Cubit does.
class _EagerBloc extends ItemsBloc {
  _EagerBloc() {
    itemsTask.refresh();
  }
}

/// Reloads the items whenever a handler emits another filter.
class _FollowingBloc extends ItemsBloc {
  @override
  void onChange(Change<ItemsState> change) {
    super.onChange(change);
    if (change.nextState.filter != change.currentState.filter) {
      itemsTask.rebuild();
    }
  }
}

/// Loads its task with [loadTask] in the handler of its load event.
class _NumberBloc extends SourceBloc<ItemsRequested, AsyncState<int>> {
  _NumberBloc(this.loadTask) : super(const AsyncInitial()) {
    on<ItemsRequested>((event, emit) => loadTask(task));
  }

  final Future<void> Function(FutureTask<int> task) loadTask;

  bool isOffline = true;
  int builds = 0;

  late final FutureTask<int> task = futureTask(
    build: () async {
      builds++;
      return isOffline ? throw 'Offline' : builds;
    },
    loadEvent: const ItemsRequested(),
  );
}

void main() {
  test('refresh in the constructor adds the load event', () async {
    final ItemsBloc bloc = closeAfterTest(_EagerBloc());
    await pumpEventQueue();
    bloc.completeLoad('first');
    await pumpEventQueue();

    expect(bloc.added, [const ItemsRequested()]);
    expect(bloc.transitions, [
      'ItemsRequested: loading',
      'ItemsRequested: data first',
    ]);
  });

  test('rebuild in onChange loads in the handler of the change', () async {
    final ItemsBloc bloc = closeAfterTest(_FollowingBloc())
      ..handle((emit) => emit(const ItemsState(filter: 'open')));
    await pumpEventQueue();
    bloc.completeLoad('first');
    await pumpEventQueue();

    expect(bloc.loads.single.filter, 'open');
    expect(bloc.added, hasLength(1));
    expect(bloc.transitions, [
      'Handled: open',
      'Handled: loading',
      'Handled: data first',
    ]);
  });

  test('a subscription made in a handler reloads after it', () async {
    final ItemsBloc bloc = await withItems(ItemsBloc());
    final StreamController<void> changes = StreamController();
    addTearDown(changes.close);
    bloc.handle((_) {
      final StreamSubscription<void> subscription = changes.stream.listen(
        (_) => bloc.itemsTask.refresh(),
      );
      addTearDown(subscription.cancel);
    });
    await pumpEventQueue();
    expect(bloc.done, hasLength(1));
    bloc.clearRecords();

    changes.add(null);
    await pumpEventQueue();
    bloc.completeLoad('second');
    await pumpEventQueue();

    expect(bloc.added, [const ItemsRequested()]);
    expect(bloc.transitions, ['ItemsRequested: data second']);
  });

  test('a handler waits for the load of another Bloc', () async {
    final ItemsBloc bloc = closeAfterTest(ItemsBloc());
    final ItemsBloc other = closeAfterTest(ItemsBloc());
    AsyncState<String>? seen;
    bloc.handle((_) async {
      await other.itemsTask.refresh();
      seen = other.state.items;
    });
    await pumpEventQueue();
    expect(other.added, [const ItemsRequested()]);
    expect(bloc.done, isEmpty);

    other.completeLoad('first');
    await pumpEventQueue();

    expect(seen, const AsyncData<String>('first'));
    expect(bloc.done, hasLength(1));
    expect(bloc.transitions, isEmpty);
    expect(other.transitions, [
      'ItemsRequested: loading',
      'ItemsRequested: data first',
    ]);
  });

  final Map<String, Future<void> Function(FutureTask<int> task)> loads = {
    'rebuild': (task) => task.rebuild(),
    'ensureLoaded': (task) => task.ensureLoaded(),
  };
  loads.forEach((name, loadTask) {
    test('a retry works when the load event calls $name', () async {
      final _NumberBloc bloc = _NumberBloc(loadTask)
        ..add(const ItemsRequested());
      addTearDown(bloc.close);
      await pumpEventQueue();
      final AsyncError<int> error = bloc.state as AsyncError<int>;

      bloc.isOffline = false;
      error.onRetry!();
      await pumpEventQueue();

      expect(bloc.state, const AsyncData<int>(2));
      expect(bloc.builds, 2);
    });
  });
}
