import 'dart:async';

import 'package:bloc_concurrency/bloc_concurrency.dart';
import 'package:cubit_kit/cubit_kit.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/items_bloc.dart';
import '../helpers/uncaught_errors.dart';

/// Matches the error of an `emit` whose handler is already done.
final Matcher _isLateEmit = isAssertionError.having(
  (error) => '${error.message}',
  'message',
  contains('emit was called after an event handler completed'),
);

void main() {
  group('publish', () {
    test('shows cached data while the build goes on', () async {
      final ItemsBloc bloc = closeAfterTest(ItemsBloc());
      final Completer<String> remote = Completer();
      bloc
        ..load = () async {
          await null;
          bloc.itemsTask.publish(const AsyncData('cached'));
          return remote.future;
        }
        ..add(const ItemsRequested());
      await pumpEventQueue();
      expect(bloc.transitions, [
        'ItemsRequested: loading',
        'ItemsRequested: data cached',
      ]);

      remote.complete('remote');
      await pumpEventQueue();
      expect(bloc.transitions.last, 'ItemsRequested: data remote');
    });

    test('emits for the event of the handler that calls it', () async {
      final ItemsBloc bloc = await withItems(ItemsBloc());

      bloc.handle((_) => bloc.itemsTask.publish(const AsyncData('edited')));
      await pumpEventQueue();

      expect(bloc.transitions, ['Handled: data edited']);
    });

    test('is ignored in a build that was replaced', () async {
      final ItemsBloc bloc = closeAfterTest(ItemsBloc());
      final Completer<void> cache = Completer();
      bloc
        ..load = () async {
          await cache.future;
          bloc.itemsTask.publish(const AsyncData('old cache'));
          return 'old';
        }
        ..add(const FilterChanged('a'));
      await pumpEventQueue();

      bloc
        ..load = (() => Completer<String>().future)
        ..add(const FilterChanged('b'));
      await pumpEventQueue();
      cache.complete();
      await pumpEventQueue();

      expect(bloc.state.items, const AsyncLoading<String>());
      expect(bloc.added, hasLength(2));
    });

    test('throws outside an event handler', () async {
      final ItemsBloc bloc = await withItems(ItemsBloc());

      expect(
        () => bloc.itemsTask.publish(const AsyncData('edited')),
        throwsA(
          isStateError.having(
            (error) => error.message,
            'message',
            startsWith('publish() was called outside an event handler.'),
          ),
        ),
      );
      expect(bloc.state.items, const AsyncData<String>('first'));
    });

    test('fails like emit once the handler is done', () async {
      late final ItemsBloc bloc;

      final List<Object> uncaught = await runCatchingUncaught(() async {
        bloc = await withItems(ItemsBloc());
        bloc.handle((_) {
          Timer.run(() => bloc.itemsTask.publish(const AsyncData('late')));
        });
        await pumpEventQueue();
      });

      expect(uncaught.single, _isLateEmit);
      expect(bloc.state.items, const AsyncData<String>('first'));
    });

    test('fails like emit in a build that outlives its handler', () async {
      late final ItemsBloc bloc;

      final List<Object> uncaught = await runCatchingUncaught(() async {
        bloc = closeAfterTest(ItemsBloc());
        bloc
          ..load = () async {
            Timer.run(() => bloc.itemsTask.publish(const AsyncData('late')));
            return 'first';
          }
          ..add(const ItemsRequested());
        await pumpEventQueue();
      });

      expect(uncaught.single, _isLateEmit);
      expect(bloc.state.items, const AsyncData<String>('first'));
      expect(bloc.added, hasLength(1));
    });

    test('is ignored like emit in a cancelled handler', () async {
      final ItemsBloc bloc = await withItems(
        ItemsBloc(onHandled: restartable()),
      );
      final Completer<void> gate = Completer();
      bloc.handle((emit) async {
        await gate.future;
        emit(bloc.state.copyWith(filter: 'late'));
        bloc.itemsTask.publish(const AsyncData('late'));
      });
      await pumpEventQueue();
      bloc.handle((_) {});
      await pumpEventQueue();

      gate.complete();
      await pumpEventQueue();

      expect(bloc.transitions, isEmpty);
      expect(bloc.added, hasLength(2));
      expect(bloc.done, hasLength(2));
    });

    test('to another task never loads that task', () async {
      final ItemsBloc bloc = closeAfterTest(
        ItemsBloc(onHandled: restartable()),
      );
      final Completer<void> gate = Completer();
      bloc
        ..load = () async {
          await gate.future;
          bloc.liveTask.publish(const AsyncData(7));
          return 'first';
        }
        ..handle((_) => bloc.itemsTask.refresh());
      await pumpEventQueue();
      bloc.handle((_) {});
      await pumpEventQueue();

      // The handler of the build was cancelled, so the build runs again.
      gate.complete();
      await pumpEventQueue();

      expect(bloc.added.last, const ItemsRequested());
      expect(bloc.added, hasLength(3));
      expect(bloc.streams, isEmpty);
      expect(bloc.state.live, const AsyncData<int>(7));
    });
  });

  group('token', () {
    /// Returns a token that a handler captured.
    Future<AsyncTaskToken> capture(ItemsBloc bloc) async {
      late AsyncTaskToken token;
      bloc.handle((_) => token = bloc.itemsTask.token());
      await pumpEventQueue();

      return token;
    }

    test('drops a late page after the filter changed', () async {
      final ItemsBloc bloc = await withItems(ItemsBloc());
      final List<Completer<String>> pages = [];

      Future<void> loadNextPage(Emitter<ItemsState> emit) async {
        final AsyncTaskToken token = bloc.itemsTask.token();
        pages.add(Completer());
        final String page = await pages.last.future;
        if (token.isOutdated) return;

        final String items = '${bloc.state.items.data}+$page';
        emit(bloc.state.copyWith(items: AsyncData(items)));
      }

      bloc.handle(loadNextPage);
      await pumpEventQueue();
      pages.last.complete('second');
      await pumpEventQueue();
      expect(bloc.state.items, const AsyncData<String>('first+second'));

      bloc
        ..handle(loadNextPage)
        ..add(const FilterChanged('b'));
      await pumpEventQueue();
      bloc.completeLoad('new');
      await pumpEventQueue();
      pages.last.complete('late');
      await pumpEventQueue();
      expect(bloc.state.items, const AsyncData<String>('new'));
    });

    test('is outdated by a reload, but not by a requested one', () async {
      final ItemsBloc bloc = await withItems(ItemsBloc());
      final AsyncTaskToken token = await capture(bloc);

      unawaited(bloc.itemsTask.refresh());
      expect(token.isOutdated, isFalse);

      await pumpEventQueue();
      expect(bloc.loads, hasLength(2));
      expect(token.isOutdated, isTrue);
    });

    test('is outdated by stopBuild and close', () async {
      final ItemsBloc bloc = await withItems(ItemsBloc());

      final AsyncTaskToken first = await capture(bloc);
      bloc.itemsTask.stopBuild();
      expect(first.isOutdated, isTrue);

      final AsyncTaskToken second = await capture(bloc);
      expect(second.isOutdated, isFalse);
      unawaited(bloc.close());
      expect(second.isOutdated, isTrue);
    });

    test('is outdated by an invalidate at once', () async {
      final ItemsBloc bloc = await withItems(ItemsBloc());
      final AsyncTaskToken token = await capture(bloc);

      unawaited(bloc.itemsTask.invalidate());

      expect(token.isOutdated, isTrue);
    });
  });

  group('whenOutdated', () {
    /// Starts a build of [bloc] that waits, and returns whether it is outdated.
    Future<bool Function()> startBuild(ItemsBloc bloc) async {
      bool isOutdated = false;
      bloc
        ..load = () {
          bloc.itemsTask.whenOutdated.then((_) => isOutdated = true);
          return Completer<String>().future;
        }
        ..add(const ItemsRequested());
      await pumpEventQueue();
      bloc.load = null;

      return () => isOutdated;
    }

    test('waits while the build is current', () async {
      final ItemsBloc bloc = closeAfterTest(ItemsBloc());
      final bool Function() isOutdated = await startBuild(bloc);

      // A refresh joins the build.
      bloc.add(const ItemsRequested());
      await pumpEventQueue();

      expect(isOutdated(), isFalse);
    });

    final Map<String, void Function(ItemsBloc bloc)> replacements = {
      'an event rebuilds': (bloc) => bloc.add(const FilterChanged('b')),
      'a rebuild is requested': (bloc) => bloc.itemsTask.rebuild(),
      'an invalidate is requested': (bloc) => bloc.itemsTask.invalidate(),
      'the task is stopped': (bloc) => bloc.itemsTask.stopBuild(),
      'the Bloc closes': (bloc) => bloc.close(),
    };

    for (final MapEntry(key: String name, value: replace)
        in replacements.entries) {
      test('completes when $name', () async {
        final ItemsBloc bloc = closeAfterTest(ItemsBloc());
        final bool Function() isOutdated = await startBuild(bloc);

        replace(bloc);
        await pumpEventQueue();

        expect(isOutdated(), isTrue);
      });
    }

    test('throws in a handler, which is no build', () async {
      final ItemsBloc bloc = closeAfterTest(ItemsBloc());
      Object? error;

      bloc.handle((_) {
        try {
          bloc.itemsTask.whenOutdated;
        } catch (caught) {
          error = caught;
        }
      });
      await pumpEventQueue();

      expect(error, isStateError);
    });
  });

  group('invalidate', () {
    test('in a handler replaces the running load', () async {
      final ItemsBloc bloc = await withItems(ItemsBloc());
      bloc.add(const ItemsRequested());
      await pumpEventQueue();

      bloc.handle((_) => bloc.itemsTask.invalidate());
      await pumpEventQueue();
      expect(bloc.loads, hasLength(3));
      expect(bloc.added, hasLength(2));

      bloc.loads[1].result.complete('old');
      bloc.completeLoad('new');
      await pumpEventQueue();
      expect(bloc.transitions, ['Handled: data new']);
      expect(bloc.done, hasLength(2));
    });

    test('outside a handler adds the load event, and replaces the running '
        'load', () async {
      final ItemsBloc bloc = await withItems(ItemsBloc());
      bloc.add(const ItemsRequested());
      await pumpEventQueue();
      bool isDone = false;

      unawaited(bloc.itemsTask.invalidate().whenComplete(() => isDone = true));
      await pumpEventQueue();
      expect(bloc.added, hasLength(2));
      expect(bloc.loads, hasLength(3));

      bloc.loads[1].result.complete('old');
      await pumpEventQueue();
      expect(bloc.transitions, isEmpty);
      expect(isDone, isFalse);

      bloc.completeLoad('new');
      await pumpEventQueue();
      expect(bloc.transitions, ['ItemsRequested: data new']);
      expect(bloc.done, hasLength(2));
      expect(isDone, isTrue);
    });

    test('adds one event for several calls in a row', () async {
      final ItemsBloc bloc = await withItems(ItemsBloc());

      bloc.itemsTask
        ..invalidate().ignore()
        ..invalidate().ignore()
        ..refresh().ignore();
      await pumpEventQueue();

      expect(bloc.added, hasLength(1));
      expect(bloc.loads, hasLength(2));
    });

    test('completes normally outside a handler when the load '
        'fails', () async {
      final ItemsBloc bloc = await withItems(ItemsBloc());

      final Future<void> invalidate = bloc.itemsTask.invalidate();
      await pumpEventQueue();
      bloc.failLoad('offline');

      await expectLater(invalidate, completes);
      expect(bloc.state.items, const AsyncData<String>('first'));
      expect(bloc.errors, ['offline']);
    });

    test('stops a handler that awaits it when the load fails', () async {
      final ItemsBloc bloc = await withItems(ItemsBloc());
      bool isAfter = false;
      bloc.handle((_) async {
        await bloc.itemsTask.invalidate();
        isAfter = true;
      });
      await pumpEventQueue();
      bloc.failLoad('offline');
      await pumpEventQueue();

      expect(isAfter, isFalse);
      expect(bloc.errors, ['offline']);
      expect(bloc.done, hasLength(1));
    });

    test('adds no event before the first load, or after stopBuild', () async {
      final ItemsBloc bloc = closeAfterTest(ItemsBloc());

      await bloc.itemsTask.invalidate();
      await pumpEventQueue();
      expect(bloc.added, isEmpty);

      bloc.add(const ItemsRequested());
      await pumpEventQueue();
      bloc.itemsTask.stopBuild();
      await bloc.itemsTask.invalidate();
      await pumpEventQueue();
      expect(bloc.added, hasLength(1));
    });

    test('still loads after a state was lost, and its load event '
        'skipped', () async {
      final ItemsBloc bloc = closeAfterTest(
        ItemsBloc(onHandled: restartable()),
      );
      bloc.handle((_) => bloc.itemsTask.refresh());
      await pumpEventQueue();
      bloc
        ..isSkipped = true
        ..handle((_) {});
      await pumpEventQueue();
      bloc.completeLoad('lost');
      await pumpEventQueue();
      bloc
        ..isSkipped = false
        ..clearRecords();

      bloc.itemsTask.startBuild();
      await pumpEventQueue();
      expect(bloc.added, isEmpty);

      bloc.itemsTask.invalidate().ignore();
      await pumpEventQueue();
      expect(bloc.added, [const ItemsRequested()]);
      expect(bloc.loads, hasLength(2));
    });
  });

  group('stopBuild', () {
    test('ignores the running build, and needs no event', () async {
      final ItemsBloc bloc = await withItems(ItemsBloc());
      bloc.add(const ItemsRequested());
      await pumpEventQueue();
      bool isDone = false;
      unawaited(bloc.itemsTask.refresh().whenComplete(() => isDone = true));
      await pumpEventQueue();

      bloc.itemsTask.stopBuild();
      await pumpEventQueue();
      expect(isDone, isTrue);
      expect(bloc.done, hasLength(2));

      bloc.completeLoad('ignored');
      await pumpEventQueue();
      expect(bloc.transitions, isEmpty);
      expect(bloc.added, hasLength(2));
    });

    test('lets a later event load again', () async {
      final ItemsBloc bloc = closeAfterTest(ItemsBloc())
        ..add(const ItemsRequested());
      await pumpEventQueue();
      bloc.itemsTask.stopBuild();

      bloc.add(const ItemsRequested());
      await pumpEventQueue();
      bloc.completeLoad('second');
      await pumpEventQueue();

      expect(bloc.loads, hasLength(2));
      expect(bloc.state.items, const AsyncData<String>('second'));
    });
  });
}
