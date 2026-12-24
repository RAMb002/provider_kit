import 'dart:async';

import 'package:async_state/async_state.dart';
import 'package:test/test.dart';

import '../support/test_error.dart';
import '../support/test_owner.dart';

const TestError _ownerError = TestError('owner');
const TestError _buildError = TestError('build');

void main() {
  group('A setState that throws', () {
    late TestOwner<int> owner;
    late List<Object> failures;
    late List<Object> uncaught;

    setUp(() {
      owner = TestOwner<int>();
      failures = <Object>[];
      uncaught = <Object>[];
    });

    /// Makes the owner throw, before it stores the state, for each state that
    /// [test] accepts.
    void Function(AsyncState<int> next) throwing(
      bool Function(AsyncState<int> next) test,
    ) {
      return (AsyncState<int> next) {
        if (test(next)) throw _ownerError;
        owner.setState(next);
      };
    }

    FutureTask<int> createFuture(
      Future<int> Function() build, {
      required void Function(AsyncState<int> next) setState,
    }) {
      final FutureTask<int> task = FutureTask<int>(
        build: build,
        getState: owner.getState,
        setState: setState,
        onError: (error, _) => failures.add(error),
      );
      addTearDown(task.dispose);
      return task;
    }

    StreamTask<int> createStream(
      Stream<int> Function() build, {
      required void Function(AsyncState<int> next) setState,
      bool hasOnError = true,
    }) {
      final StreamTask<int> task = StreamTask<int>(
        build: build,
        getState: owner.getState,
        setState: setState,
        onError: hasOnError ? (error, _) => failures.add(error) : null,
      );
      addTearDown(task.dispose);
      return task;
    }

    /// Runs [body], and records the errors that nothing catches.
    Future<void> recordUncaught(Future<void> Function() body) async {
      final Completer<void> done = Completer<void>();
      runZonedGuarded(() async {
        try {
          await body();
          await pumpEventQueue();
          done.complete();
        } on TestFailure catch (failure, stackTrace) {
          done.completeError(failure, stackTrace);
        }
      }, (error, _) => uncaught.add(error));
      await done.future;
    }

    for (final (
          String name,
          AsyncTask<int> Function(void Function(AsyncState<int> next) setState)
          create,
        )
        in <
          (
            String,
            AsyncTask<int> Function(
              void Function(AsyncState<int> next) setState,
            ),
          )
        >[
          (
            'FutureTask',
            (setState) => createFuture(() async => 1, setState: setState),
          ),
          (
            'StreamTask',
            (setState) =>
                createStream(() => Stream<int>.value(1), setState: setState),
          ),
        ]) {
      group('in a $name', () {
        test('for the data shows the error, and a retry loads again', () async {
          bool isBroken = true;

          await recordUncaught(() async {
            create(throwing((next) => isBroken && next.isData)).startBuild();
          });

          expect(
            owner.state,
            isA<AsyncError<int>>().having(
              (state) => state.error,
              'error',
              _ownerError,
            ),
          );
          expect(failures, <Object>[_ownerError]);
          expect(uncaught, isEmpty);

          isBroken = false;
          (owner.state as AsyncError<int>).onRetry!();
          await pumpEventQueue();

          expect(owner.state, const AsyncData<int>(1));
        });

        test('for the data keeps the data on screen', () async {
          owner.state = const AsyncData<int>(0);

          await recordUncaught(() async {
            create(throwing((next) => next.isData)).refresh().ignore();
          });

          expect(owner.state, const AsyncData<int>(0));
          expect(owner.published, isEmpty);
          expect(failures, <Object>[_ownerError]);
          expect(uncaught, isEmpty);
        });

        test('for every state is reported', () async {
          Object? refreshError;

          await recordUncaught(() async {
            await create(throwing((_) => true))
                .refresh()
                .catchError((Object error) {
                  refreshError = error;
                });
          });

          expect(owner.published, isEmpty);
          expect(refreshError, _ownerError);
          expect(failures, <Object>[_ownerError]);
          expect(uncaught, <Object>[_ownerError]);
        });

        test('for every state is reported when the first build starts by '
            'itself', () async {
          await recordUncaught(() async {
            create(throwing((_) => true)).startBuild();
          });

          expect(failures, <Object>[_ownerError]);
          expect(uncaught, <Object>[_ownerError]);
        });
      });
    }

    test('for the error still reports the failure of the build', () async {
      Object? refreshError;

      await recordUncaught(() async {
        final FutureTask<int> task = createFuture(
          () async => throw _buildError,
          setState: throwing((next) => next.isError),
        );
        await task.refresh().catchError((Object error) {
          refreshError = error;
        });
      });

      expect(owner.state, const AsyncLoading<int>());
      expect(refreshError, _buildError);
      expect(failures, <Object>[_buildError]);
      expect(uncaught, <Object>[_ownerError]);
    });

    for (final (String action, void Function(FutureTask<int> task) end)
        in <(String, void Function(FutureTask<int> task))>[
          ('invalidated', (task) => task.invalidate()),
          ('disposed', (task) => task.dispose()),
        ]) {
      test('for the error, after it $action a FutureTask, ends '
          'silently', () async {
        await recordUncaught(() async {
          late final FutureTask<int> task;
          task = createFuture(
            () async => throw _buildError,
            setState: (next) {
              if (next.isError) {
                end(task);
                throw _ownerError;
              }
              owner.setState(next);
            },
          )..startBuild();
        });

        expect(owner.state, const AsyncLoading<int>());
        expect(failures, isEmpty);
        expect(uncaught, isEmpty);
      });
    }

    group('in a StreamTask', () {
      test('for the error still reports the error of the stream', () async {
        await recordUncaught(() async {
          createStream(
            () => Stream<int>.error(_buildError),
            setState: throwing((next) => next.isError),
          ).startBuild();
        });

        expect(owner.state, const AsyncLoading<int>());
        expect(failures, <Object>[_buildError]);
        expect(uncaught, <Object>[_ownerError]);
      });

      test('keeps listening to the stream', () async {
        final StreamController<int> events = StreamController<int>();
        addTearDown(events.close);

        await recordUncaught(() async {
          createStream(
            () => events.stream,
            setState: throwing((next) => next.dataOrNull == 1),
          ).startBuild();
          await pumpEventQueue();

          events.add(1);
          await pumpEventQueue();
          expect(owner.state.isError, isTrue);

          events.add(2);
        });

        expect(owner.state, const AsyncData<int>(2));
        expect(failures, <Object>[_ownerError]);
        expect(uncaught, isEmpty);
      });

      test('without onError shows the error', () async {
        await recordUncaught(() async {
          createStream(
            () => Stream<int>.value(1),
            setState: throwing((next) => next.isData),
            hasOnError: false,
          ).startBuild();
        });

        expect(owner.state.isError, isTrue);
        expect(uncaught, isEmpty);
      });

      for (final AsyncState<int> shown in <AsyncState<int>>[
        const AsyncData<int>(0),
        AsyncError<int>(_buildError, StackTrace.empty),
      ]) {
        test('without onError is uncaught when an ${shown.runtimeType} is '
            'kept', () async {
          final StreamController<int> events = StreamController<int>();
          addTearDown(events.close);

          await recordUncaught(() async {
            createStream(
              () => events.stream,
              setState: throwing((next) => next.isData),
              hasOnError: false,
            ).startBuild();
            await pumpEventQueue();

            owner.state = shown;
            events.add(1);
          });

          expect(owner.state, same(shown));
          expect(uncaught, <Object>[_ownerError]);
        });
      }

      for (final (String action, void Function(StreamTask<int> task) end)
          in <(String, void Function(StreamTask<int> task))>[
            ('invalidated', (task) => task.invalidate()),
            ('disposed', (task) => task.dispose()),
          ]) {
        for (final bool isData in <bool>[true, false]) {
          test('for ${isData ? 'the data' : 'the error'}, after it $action '
              'the task, is uncaught', () async {
            await recordUncaught(() async {
              late final StreamTask<int> task;
              task = createStream(
                () => isData
                    ? Stream<int>.value(1)
                    : Stream<int>.error(_buildError),
                setState: (next) {
                  if (next.isData || next.isError) {
                    end(task);
                    throw _ownerError;
                  }
                  owner.setState(next);
                },
              )..startBuild();
            });

            expect(owner.state, const AsyncLoading<int>());
            expect(failures, isEmpty);
            expect(uncaught, <Object>[_ownerError]);
          });
        }
      }

      test('ends a waiting ensureLoaded with the error', () async {
        Object? loadError;

        await recordUncaught(() async {
          await createStream(
            () => Stream<int>.value(1),
            setState: throwing((next) => next.isData),
          ).ensureLoaded().then<void>(
            (_) {},
            onError: (Object error) => loadError = error,
          );
        });

        expect(loadError, _ownerError);
        expect(uncaught, isEmpty);
      });
    });
  });
}
