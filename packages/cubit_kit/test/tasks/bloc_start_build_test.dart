import 'dart:async';

import 'package:cubit_kit/cubit_kit.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/items_bloc.dart';

/// Starts both tasks in its constructor, before it registers its handlers.
class _EagerBloc extends SourceBloc<ItemsEvent, ItemsState> {
  _EagerBloc() : super(const ItemsState()) {
    itemsTask.startBuild();
    liveTask.startBuild();
    on<ItemsRequested>((event, emit) => itemsTask.refresh());
    on<LiveRequested>((event, emit) => liveTask.refresh());
  }

  final List<ItemsEvent> added = [];

  late final FutureTask<String> itemsTask = futureTask(
    build: () async => 'first',
    loadEvent: const ItemsRequested(),
    select: (state) => state.items,
    update: (state, items) => state.copyWith(items: items),
  );

  late final StreamTask<int> liveTask = streamTask(
    build: () => Stream.value(1),
    loadEvent: const LiveRequested(),
    select: (state) => state.live,
    update: (state, live) => state.copyWith(live: live),
  );

  @override
  void onEvent(ItemsEvent event) {
    super.onEvent(event);
    added.add(event);
  }
}

void main() {
  group('startBuild in the constructor of a Bloc', () {
    test('adds the load event of each task', () async {
      final _EagerBloc bloc = _EagerBloc();
      addTearDown(bloc.close);
      expect(bloc.added, isEmpty);

      await pumpEventQueue();

      expect(bloc.added, [const ItemsRequested(), const LiveRequested()]);
      expect(show(bloc.state.items), 'data first');
      expect(show(bloc.state.live), 'data 1');
    });

    test('adds nothing when the Bloc closes at once', () async {
      final _EagerBloc bloc = _EagerBloc();

      await bloc.close();
      await pumpEventQueue();

      expect(bloc.added, isEmpty);
    });
  });

  group('startBuild outside a handler', () {
    test('adds the load event once, and emits in its handler', () async {
      final ItemsBloc bloc = closeAfterTest(ItemsBloc());
      bloc.itemsTask
        ..startBuild()
        ..startBuild();
      await pumpEventQueue();
      bloc.itemsTask.startBuild();
      await pumpEventQueue();
      bloc.completeLoad('first');
      await pumpEventQueue();

      expect(bloc.added, [const ItemsRequested()]);
      expect(bloc.transitions, [
        'ItemsRequested: loading',
        'ItemsRequested: data first',
      ]);
    });

    test('adds nothing after a handler has loaded the task', () async {
      final ItemsBloc bloc = await withItems(ItemsBloc());

      bloc.itemsTask.startBuild();
      await pumpEventQueue();

      expect(bloc.added, isEmpty);
      expect(bloc.loads, hasLength(1));
    });

    test('adds one event together with a refresh', () async {
      final ItemsBloc bloc = closeAfterTest(ItemsBloc());
      bloc.itemsTask
        ..startBuild()
        ..refresh().ignore();
      await pumpEventQueue();

      expect(bloc.added, [const ItemsRequested()]);
      expect(bloc.loads, hasLength(1));
    });

    test('adds no second event while the handler has not loaded yet', () async {
      final ItemsBloc bloc = closeAfterTest(ItemsBloc());
      final Completer<void> gate = Completer();
      bloc.beforeLoad = () => gate.future;
      bloc.itemsTask.refresh().ignore();
      await pumpEventQueue();

      bloc.itemsTask.startBuild();
      await pumpEventQueue();
      gate.complete();
      await pumpEventQueue();

      expect(bloc.added, [const ItemsRequested()]);
      expect(bloc.loads, hasLength(1));
    });

    test('loads once together with an event added by the creator', () async {
      final ItemsBloc bloc = closeAfterTest(ItemsBloc())
        ..itemsTask.startBuild()
        ..add(const ItemsRequested());
      await pumpEventQueue();

      expect(bloc.loads, hasLength(1));
    });

    test('adds the load event again after stopBuild', () async {
      final ItemsBloc bloc = await withItems(ItemsBloc());

      bloc.itemsTask
        ..stopBuild()
        ..startBuild();
      await pumpEventQueue();
      bloc.completeLoad('second');
      await pumpEventQueue();

      expect(bloc.added, [const ItemsRequested()]);
      expect(bloc.transitions, ['ItemsRequested: data second']);
    });

    test('leaves the load to an event that was added before '
        'stopBuild', () async {
      final ItemsBloc bloc = await withItems(ItemsBloc());

      bloc.itemsTask
        ..refresh().ignore()
        ..stopBuild()
        ..startBuild();
      await pumpEventQueue();

      expect(bloc.added, [const ItemsRequested()]);
      expect(bloc.loads, hasLength(2));
    });

    test('is cancelled by stopBuild', () async {
      final ItemsBloc bloc = closeAfterTest(ItemsBloc());
      bloc.itemsTask
        ..startBuild()
        ..stopBuild();
      await pumpEventQueue();

      expect(bloc.added, isEmpty);
    });

    test('leaves the retry of a failed load to refresh', () async {
      final ItemsBloc bloc = closeAfterTest(ItemsBloc());
      bloc.itemsTask.startBuild();
      await pumpEventQueue();
      bloc.failLoad('Offline');
      await pumpEventQueue();

      bloc.itemsTask.startBuild();
      await pumpEventQueue();
      expect(bloc.loads, hasLength(1));

      (bloc.state.items as AsyncError<String>).onRetry!();
      await pumpEventQueue();
      bloc.completeLoad('second');
      await pumpEventQueue();

      expect(show(bloc.state.items), 'data second');
    });

    test('works in a subscription that outlives its handler', () async {
      final ItemsBloc bloc = closeAfterTest(ItemsBloc());
      final StreamController<void> changes = StreamController();
      addTearDown(changes.close);
      bloc.handle((emit) {
        changes.stream.listen((_) => bloc.itemsTask.startBuild());
      });
      await pumpEventQueue();

      changes.add(null);
      await pumpEventQueue();

      expect(bloc.added.last, const ItemsRequested());
      expect(bloc.loads, hasLength(1));
    });
  });

  group('startBuild in a handler', () {
    final Matcher throwsUsefulError = throwsA(
      isStateError.having(
        (error) => error.message,
        'message',
        allOf(contains('in an event handler'), contains('Call refresh()')),
      ),
    );

    test('throws, and loads nothing', () async {
      final ItemsBloc bloc = closeAfterTest(ItemsBloc());
      bloc.handle((emit) async {
        expect(bloc.itemsTask.startBuild, throwsUsefulError);
        expect(bloc.liveTask.startBuild, throwsUsefulError);
        await null;
        expect(bloc.itemsTask.startBuild, throwsUsefulError);
      });
      await pumpEventQueue();

      expect(bloc.errors, isEmpty);
      expect(bloc.done, hasLength(1));
      expect(bloc.added, hasLength(1));
      expect(bloc.loads, isEmpty);
    });

    test('throws on every event, not only on the second one', () async {
      final ItemsBloc bloc = await withItems(ItemsBloc());
      bloc.handle(
        (emit) => expect(bloc.itemsTask.startBuild, throwsUsefulError),
      );
      await pumpEventQueue();

      expect(bloc.errors, isEmpty);
      expect(bloc.done, hasLength(1));
    });
  });
}
