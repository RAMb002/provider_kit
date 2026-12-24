import 'package:bloc_concurrency/bloc_concurrency.dart';
import 'package:cubit_kit/cubit_kit.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/items_bloc.dart';
import '../helpers/uncaught_errors.dart';

/// Returns [bloc] with an open live stream that delivered 1.
Future<ItemsBloc> _withLive(ItemsBloc bloc) async {
  closeAfterTest(bloc).add(const LiveRequested());
  await pumpEventQueue();
  bloc.streams.single.add(1);
  await pumpEventQueue();
  bloc.clearRecords();

  return bloc;
}

void main() {
  group('A stream in an event handler', () {
    test('emits every event, and keeps the handler open', () async {
      final ItemsBloc bloc = closeAfterTest(ItemsBloc())
        ..add(const LiveRequested());
      await pumpEventQueue();

      bloc.streams.single
        ..add(1)
        ..add(2);
      await pumpEventQueue();
      expect(bloc.transitions, [
        'LiveRequested: loading',
        'LiveRequested: data 1',
        'LiveRequested: data 2',
      ]);
      expect(bloc.done, isEmpty);

      await bloc.streams.single.close();
      await pumpEventQueue();
      expect(bloc.done, hasLength(1));
    });

    test('lets the handler go on once it is open', () async {
      final ItemsBloc bloc = closeAfterTest(ItemsBloc());

      bloc.handle((emit) async {
        await bloc.liveTask.refresh();
        emit(bloc.state.copyWith(filter: 'connected'));
      });
      await pumpEventQueue();
      bloc.streams.single.add(1);
      await pumpEventQueue();

      expect(bloc.transitions, [
        'Handled: loading',
        'Handled: connected',
        'Handled: data 1',
      ]);
    });

    test('moves to the handler that restarts it', () async {
      final ItemsBloc bloc = await _withLive(ItemsBloc());

      bloc.handle((_) => bloc.liveTask.refresh());
      await pumpEventQueue();
      expect(bloc.streams, hasLength(2));
      expect(bloc.streams.first.hasListener, isFalse);
      expect(bloc.done, [const LiveRequested()]);

      bloc.streams.last.add(2);
      await pumpEventQueue();
      expect(bloc.transitions, ['Handled: data 2']);
    });

    test('keeps the data after an error, and goes on', () async {
      final ItemsBloc bloc = await _withLive(ItemsBloc());

      bloc.streams.single.addError('offline');
      await pumpEventQueue();
      expect(bloc.transitions, isEmpty);
      expect(bloc.errors, ['offline']);
      expect(bloc.taskErrors, ['offline']);
      expect(bloc.done, isEmpty);

      bloc.streams.single.add(2);
      await pumpEventQueue();
      expect(bloc.transitions, ['LiveRequested: data 2']);
    });

    test('opens again on a retry', () async {
      final ItemsBloc bloc = closeAfterTest(ItemsBloc())
        ..add(const LiveRequested());
      await pumpEventQueue();
      bloc.streams.single.addError('offline');
      await pumpEventQueue();
      expect(show(bloc.state.live), 'error offline');

      (bloc.state.live as AsyncError<int>).onRetry!();
      await pumpEventQueue();
      expect(bloc.streams, hasLength(2));
      expect(bloc.streams.first.hasListener, isFalse);

      bloc.streams.last.add(2);
      await pumpEventQueue();
      expect(bloc.state.live, const AsyncData<int>(2));
      expect(bloc.added, [const LiveRequested(), const LiveRequested()]);
    });

    test('emits what an async* build publishes and yields', () async {
      final ItemsBloc bloc = closeAfterTest(ItemsBloc());
      bloc
        ..open = () async* {
          await null;
          bloc.liveTask.publish(const AsyncLoading('connecting'));
          yield 1;
        }
        ..add(const LiveRequested());

      await pumpEventQueue();

      expect(bloc.transitions, [
        'LiveRequested: loading',
        'LiveRequested: loading connecting',
        'LiveRequested: data 1',
      ]);
      expect(bloc.done, hasLength(1));
    });

    test('is paused in a handler, and resumed in another one', () async {
      final ItemsBloc bloc = await _withLive(ItemsBloc());

      bloc.handle((_) => bloc.liveTask.stopBuild());
      await pumpEventQueue();
      expect(bloc.streams.single.hasListener, isFalse);
      expect(bloc.done, hasLength(2));

      bloc.handle((_) => bloc.liveTask.refresh());
      await pumpEventQueue();
      bloc.streams.last.add(2);
      await pumpEventQueue();
      expect(bloc.transitions, ['Handled: data 2']);
    });

    test('is paused and resumed outside a handler', () async {
      final ItemsBloc bloc = await _withLive(ItemsBloc());

      bloc.liveTask.stopBuild();
      await pumpEventQueue();
      bloc.liveTask.startBuild();
      await pumpEventQueue();
      expect(bloc.streams, hasLength(2));
      expect(bloc.streams.first.hasListener, isFalse);

      bloc.streams.last.add(2);
      await pumpEventQueue();
      expect(bloc.transitions, ['LiveRequested: data 2']);
    });

    test('moves to the load event of an invalidate', () async {
      final ItemsBloc bloc = await _withLive(ItemsBloc());

      bloc.liveTask.invalidate().ignore();
      await pumpEventQueue();
      expect(bloc.streams, hasLength(2));
      expect(bloc.streams.first.hasListener, isFalse);
      expect(bloc.done, hasLength(1));

      bloc.streams.last.add(2);
      await pumpEventQueue();
      expect(bloc.transitions, ['LiveRequested: data 2']);
    });

    test('stops, and ends the handler, when it is stopped', () async {
      final ItemsBloc bloc = await _withLive(ItemsBloc());

      bloc.liveTask.stopBuild();
      await pumpEventQueue();

      expect(bloc.streams.single.hasListener, isFalse);
      expect(bloc.done, hasLength(1));
      expect(bloc.state.live, const AsyncData<int>(1));
    });

    test('reports a bug in the handler at once, and goes on', () async {
      final List<Object> uncaught = await runCatchingUncaught(() async {
        final ItemsBloc bloc = ItemsBloc();
        bloc.handle((_) async {
          await bloc.liveTask.refresh();
          throw 'bug';
        });
        await pumpEventQueue();
        expect(bloc.errors, ['bug']);

        bloc.streams.single.add(1);
        await pumpEventQueue();
        expect(bloc.state.live, const AsyncData<int>(1));
        await bloc.close();
      });

      expect(uncaught, ['bug']);
    });
  });

  group('A stream requested outside an event handler', () {
    test('completes the call once it is open', () async {
      final ItemsBloc bloc = await _withLive(ItemsBloc());

      await bloc.liveTask.refresh();

      expect(bloc.streams, hasLength(2));
      expect(bloc.state.live, const AsyncData<int>(1));
      expect(bloc.added, [const LiveRequested()]);
    });

    test('is loaded for ensureLoaded with its first event', () async {
      final ItemsBloc bloc = closeAfterTest(ItemsBloc());
      final Future<int> live = bloc.liveTask.ensureLoaded();
      await pumpEventQueue();

      bloc.streams.single
        ..add(1)
        ..add(2);

      expect(await live, 1);
    });
  });

  group('A stream whose handler a transformer cancels', () {
    test('moves to the handler that replaces it', () async {
      final ItemsBloc bloc = await _withLive(
        ItemsBloc(onLiveRequested: restartable()),
      );

      bloc.add(const LiveRequested());
      await pumpEventQueue();
      expect(bloc.streams.first.hasListener, isFalse);

      bloc.streams.last.add(2);
      await pumpEventQueue();
      expect(bloc.transitions, ['LiveRequested: data 2']);
      expect(bloc.done, hasLength(1));
    });

    test('opens again, when no other handler can emit its states', () async {
      final ItemsBloc bloc = closeAfterTest(
        ItemsBloc(onHandled: restartable()),
      );
      bloc.handle((_) => bloc.liveTask.refresh());
      await pumpEventQueue();
      bloc.handle((_) {});
      await pumpEventQueue();

      bloc.streams.single.add(1);
      await pumpEventQueue();
      expect(bloc.streams, hasLength(2));
      expect(bloc.streams.first.hasListener, isFalse);
      expect(bloc.added.last, const LiveRequested());

      bloc.streams.last.add(2);
      await pumpEventQueue();
      expect(bloc.transitions.last, 'LiveRequested: data 2');
    });
  });
}
