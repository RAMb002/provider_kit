import 'dart:async';

import 'package:bloc_concurrency/bloc_concurrency.dart';
import 'package:cubit_kit/cubit_kit.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/items_bloc.dart';
import '../helpers/uncaught_errors.dart';

/// Forgets to register a handler for the load event of its task.
class _IncompleteBloc extends SourceBloc<ItemsEvent, AsyncState<int>> {
  _IncompleteBloc() : super(const AsyncInitial());

  late final FutureTask<int> task = futureTask(
    build: () async => 1,
    loadEvent: const ItemsRequested(),
  );
}

/// An event with value equality, like those of the equatable package.
final class _NumbersRequested {
  const _NumbersRequested(this.page);

  final int page;

  @override
  bool operator ==(Object other) {
    return other is _NumbersRequested && other.page == page;
  }

  @override
  int get hashCode => page.hashCode;
}

/// Waits for [gate] before it loads, and drops the events in between.
class _NumbersBloc extends SourceBloc<_NumbersRequested, AsyncState<int>> {
  _NumbersBloc() : super(const AsyncInitial()) {
    on<_NumbersRequested>((event, emit) async {
      await gate.future;
      await task.refresh();
    }, transformer: droppable());
  }

  final Completer<void> gate = Completer();
  int builds = 0;

  late final FutureTask<int> task = futureTask(
    build: () async => ++builds,
    loadEvent: const _NumbersRequested(1),
  );
}

/// Passes an event on after a pause without new events.
EventTransformer<E> _debounced<E>(Duration duration) {
  return (events, mapper) {
    Timer? timer;
    return restartable<E>()(
      events.transform(
        StreamTransformer.fromHandlers(
          handleData: (event, sink) {
            timer?.cancel();
            timer = Timer(duration, () => sink.add(event));
          },
        ),
      ),
      mapper,
    );
  };
}

/// Sets the returned value once [future] is done.
bool Function() _track(Future<void> future) {
  bool isDone = false;
  future.whenComplete(() => isDone = true);
  return () => isDone;
}

void main() {
  group('A load requested outside an event handler', () {
    test('adds the load event, and loads in its handler', () async {
      final ItemsBloc bloc = closeAfterTest(ItemsBloc());

      final bool Function() isDone = _track(bloc.itemsTask.refresh());
      expect(bloc.added, [const ItemsRequested()]);
      expect(bloc.loads, isEmpty);

      await pumpEventQueue();
      expect(bloc.transitions, ['ItemsRequested: loading']);
      expect(isDone(), isFalse);

      bloc.completeLoad('first');
      await pumpEventQueue();
      expect(bloc.transitions.last, 'ItemsRequested: data first');
      expect(isDone(), isTrue);
    });

    test('completes normally when the load fails', () async {
      final ItemsBloc bloc = await withItems(ItemsBloc());

      final Future<void> refresh = bloc.itemsTask.refresh();
      await pumpEventQueue();
      bloc.failLoad('offline');

      await expectLater(refresh, completes);
      expect(bloc.state.items, const AsyncData<String>('first'));
      expect(bloc.errors, ['offline']);
    });

    test('keeps the data for a refresh, and clears it for a rebuild', () async {
      final ItemsBloc bloc = await withItems(ItemsBloc());

      unawaited(bloc.itemsTask.refresh());
      await pumpEventQueue();
      expect(bloc.transitions, isEmpty);
      bloc.completeLoad('second');
      await pumpEventQueue();

      final Future<void> rebuild = bloc.itemsTask.rebuild();
      await pumpEventQueue();
      bloc.completeLoad('third');
      await rebuild;

      expect(bloc.added, [const ItemsRequested(), const ItemsRequested()]);
      expect(bloc.transitions, [
        'ItemsRequested: data second',
        'ItemsRequested: loading',
        'ItemsRequested: data third',
      ]);
    });

    test('shares one event with the requests before it is handled', () async {
      final ItemsBloc bloc = await withItems(ItemsBloc());

      final List<bool Function()> calls = [
        _track(bloc.itemsTask.refresh()),
        _track(bloc.itemsTask.rebuild()),
        _track(bloc.itemsTask.refresh()),
      ];
      await pumpEventQueue();
      expect(bloc.added, hasLength(1));
      expect(bloc.state.items.isLoading, isTrue);

      bloc.completeLoad('second');
      await pumpEventQueue();
      expect(bloc.loads, hasLength(2));
      expect(calls.map((isDone) => isDone()), everyElement(isTrue));
    });

    test('joins the running load with a refresh', () async {
      final ItemsBloc bloc = closeAfterTest(ItemsBloc())
        ..add(const ItemsRequested());
      await pumpEventQueue();

      final bool Function() isDone = _track(bloc.itemsTask.refresh());
      await pumpEventQueue();
      expect(bloc.loads, hasLength(1));
      expect(isDone(), isFalse);

      bloc.completeLoad('first');
      await pumpEventQueue();
      expect(isDone(), isTrue);
      expect(bloc.done, hasLength(2));
    });

    test('replaces the running load with a rebuild', () async {
      final ItemsBloc bloc = closeAfterTest(ItemsBloc())
        ..add(const ItemsRequested());
      await pumpEventQueue();

      final bool Function() isDone = _track(bloc.itemsTask.rebuild());
      await pumpEventQueue();
      expect(bloc.loads, hasLength(2));

      bloc.loads.first.result.complete('old');
      await pumpEventQueue();
      expect(bloc.state.items.isLoading, isTrue);
      expect(isDone(), isFalse);

      bloc.completeLoad('new');
      await pumpEventQueue();
      expect(bloc.state.items, const AsyncData<String>('new'));
      expect(isDone(), isTrue);
    });

    test('is a retry, when the error state is shown', () async {
      final ItemsBloc bloc = closeAfterTest(ItemsBloc())
        ..add(const ItemsRequested());
      await pumpEventQueue();
      bloc.failLoad('offline');
      await pumpEventQueue();
      bloc.clearRecords();

      final AsyncError<String> error = bloc.state.items as AsyncError<String>;
      error.onRetry!();
      expect(bloc.added, [const ItemsRequested()]);
      await pumpEventQueue();
      bloc.completeLoad('second');
      await pumpEventQueue();

      expect(bloc.transitions, [
        'ItemsRequested: loading',
        'ItemsRequested: data second',
      ]);
    });

    test('starts in any handler that loads the task first', () async {
      final ItemsBloc bloc = await withItems(ItemsBloc());

      bloc.handle((_) => bloc.itemsTask.refresh());
      final bool Function() isDone = _track(bloc.itemsTask.rebuild());
      await pumpEventQueue();

      // The rebuild was requested, so the refresh of the handler does it.
      expect(bloc.transitions, ['Handled: loading']);
      expect(bloc.loads, hasLength(2));

      bloc.completeLoad('second');
      await pumpEventQueue();
      expect(bloc.transitions.last, 'Handled: data second');
      expect(isDone(), isTrue);
    });

    test('is a request too in code that outlives its handler', () async {
      final ItemsBloc bloc = await withItems(ItemsBloc());
      final StreamController<void> signals = StreamController();
      addTearDown(signals.close);

      bloc.handle((_) {
        signals.stream.listen((_) => bloc.itemsTask.refresh());
      });
      await pumpEventQueue();
      expect(bloc.done, hasLength(1));

      signals.add(null);
      await pumpEventQueue();
      bloc.completeLoad('second');
      await pumpEventQueue();
      expect(bloc.transitions, ['ItemsRequested: data second']);
    });

    test('works with a load event without value equality', () async {
      final ItemsBloc bloc = closeAfterTest(ItemsBloc());

      // A new instance on purpose, which equals no other event.
      // ignore: prefer_const_constructors
      bloc.add(ItemsRequested());
      final bool Function() isDone = _track(bloc.itemsTask.refresh());
      await pumpEventQueue();
      bloc.completeLoad('first');
      await pumpEventQueue();

      expect(isDone(), isTrue);
      expect(bloc.loads, hasLength(1));
    });

    test('waits for the handler of an equal event before it', () async {
      final _NumbersBloc bloc = _NumbersBloc();
      addTearDown(bloc.close);

      // A new instance on purpose, which only equals the load event.
      // ignore: prefer_const_constructors
      bloc.add(_NumbersRequested(1));
      // The event of this request is dropped.
      final bool Function() isDone = _track(bloc.task.refresh());
      await pumpEventQueue();
      expect(isDone(), isFalse);

      bloc.gate.complete();
      await pumpEventQueue();
      expect(isDone(), isTrue);
      expect(bloc.builds, 1);
    });

    test('fails like add when the load event has no handler', () {
      final _IncompleteBloc bloc = _IncompleteBloc();
      addTearDown(bloc.close);

      expect(
        bloc.task.refresh,
        throwsA(
          isStateError.having(
            (error) => error.message,
            'message',
            contains('add(ItemsRequested) was called without a registered'),
          ),
        ),
      );
    });
  });

  group('A requested load that does not start', () {
    test('releases its callers when the handler does not load', () async {
      final ItemsBloc bloc = await withItems(ItemsBloc())
        ..isSkipped = true;
      final Completer<void> gate = Completer();
      bloc.beforeLoad = () => gate.future;

      final bool Function() isDone = _track(bloc.itemsTask.refresh());
      await pumpEventQueue();
      expect(isDone(), isFalse);

      gate.complete();
      await pumpEventQueue();
      expect(isDone(), isTrue);
      expect(bloc.loads, hasLength(1));
      expect(bloc.transitions, isEmpty);
    });

    test('releases its callers when the handler fails first', () async {
      final List<Object> uncaught = await runCatchingUncaught(() async {
        final ItemsBloc bloc = ItemsBloc()
          ..beforeLoad = () async => throw 'bug';

        final bool Function() isDone = _track(bloc.itemsTask.refresh());
        await pumpEventQueue();

        expect(isDone(), isTrue);
        expect(bloc.errors, ['bug']);
        expect(bloc.loads, isEmpty);
        await bloc.close();
      });

      expect(uncaught, ['bug']);
    });

    test('lets its callers wait for a later request', () async {
      final ItemsBloc bloc = await withItems(ItemsBloc());
      final List<Completer<void>> gates = [];
      bloc.beforeLoad = () {
        gates.add(Completer());
        return gates.last.future;
      };

      final bool Function() isFirstDone = _track(bloc.itemsTask.refresh());
      await pumpEventQueue();
      // The first request is being handled, so this one adds another event.
      final bool Function() isSecondDone = _track(bloc.itemsTask.refresh());
      await pumpEventQueue();
      expect(bloc.added, hasLength(2));

      bloc.isSkipped = true;
      gates.first.complete();
      await pumpEventQueue();
      expect(bloc.done, hasLength(1));
      expect(isFirstDone(), isFalse);

      bloc.isSkipped = false;
      gates.last.complete();
      await pumpEventQueue();
      bloc.completeLoad('second');
      await pumpEventQueue();
      expect(isFirstDone(), isTrue);
      expect(isSecondDone(), isTrue);
      expect(bloc.loads, hasLength(2));
    });

    test('waits for the running load when its event is dropped', () async {
      final ItemsBloc bloc = closeAfterTest(
        ItemsBloc(onItemsRequested: droppable()),
      )..add(const ItemsRequested());
      await pumpEventQueue();

      final bool Function() isDone = _track(bloc.itemsTask.refresh());
      await pumpEventQueue();
      expect(bloc.added, hasLength(2));
      expect(isDone(), isFalse);

      bloc.completeLoad('first');
      await pumpEventQueue();
      expect(isDone(), isTrue);
      expect(bloc.done, hasLength(1));
      expect(bloc.loads, hasLength(1));
    });

    test('leaves the running load as it is when the event of an invalidate '
        'is dropped', () async {
      final ItemsBloc bloc = closeAfterTest(
        ItemsBloc(onItemsRequested: droppable()),
      )..add(const ItemsRequested());
      await pumpEventQueue();

      final bool Function() isDone = _track(bloc.itemsTask.invalidate());
      await pumpEventQueue();
      bloc.completeLoad('first');
      await pumpEventQueue();
      expect(isDone(), isTrue);
      expect(bloc.loads, hasLength(1));
      expect(show(bloc.state.items), 'data first');

      // A handler that invalidates needs no event, so nothing is dropped.
      bloc.handle((_) => bloc.itemsTask.invalidate());
      await pumpEventQueue();
      expect(bloc.loads, hasLength(2));
    });

    test('is not lost when its event is delayed', () async {
      final ItemsBloc bloc = closeAfterTest(
        ItemsBloc(
          onItemsRequested: _debounced(const Duration(milliseconds: 20)),
        ),
      )..add(const FilterChanged('a'));
      await pumpEventQueue();

      // The build for the new inputs, not the one that is already running.
      unawaited(bloc.itemsTask.rebuild());
      await Future<void>.delayed(const Duration(milliseconds: 60));
      await pumpEventQueue();
      expect(bloc.loads, hasLength(2));

      bloc.loads.first.result.complete('old');
      bloc.completeLoad('new');
      await pumpEventQueue();
      expect(bloc.state.items, const AsyncData<String>('new'));
    });
  });
}
