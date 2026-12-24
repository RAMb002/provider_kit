// ignore_for_file: invalid_use_of_protected_member

import 'dart:async';

import 'package:cubit_kit/cubit_kit.dart';
import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:state_core/state_core.dart' show Disposable;

import '../helpers/recording_observer.dart';
import '../helpers/test_cubits.dart';

/// Records its disposal, and can fail.
class _Resource implements Disposable {
  _Resource(this.name, this.log, {this.error});

  final String name;
  final List<String> log;
  final Object? error;

  @override
  void dispose() {
    log.add(name);
    if (error case final Object error) throw error;
  }
}

void main() {
  group('mutation', () {
    test('is disposed when the Cubit closes', () async {
      final CounterCubit cubit = CounterCubit();
      final Mutation<int> mutation = cubit.mutation();

      final MutationResult<int> result = await mutation.run(() async => 1);
      expect(result, isA<MutationSucceeded<int>>());

      await cubit.close();

      expect(mutation.isDisposed, isTrue);
    });

    test('takes its own concurrency', () async {
      final CounterCubit cubit = CounterCubit();
      addTearDown(cubit.close);
      final Mutation<int> mutation = cubit.mutation(
        concurrency: MutationConcurrency.ignoreIfBusy,
      );

      final Future<MutationResult<int>> first = mutation.run(() async => 1);
      final Future<MutationResult<int>> second = mutation.run(() async => 2);

      expect(await first, isA<MutationSucceeded<int>>());
      expect(await second, isA<MutationIgnored<int>>());
    });
  });

  group('mutationGroup', () {
    test('is disposed with every mutation in it', () async {
      final CounterCubit cubit = CounterCubit();
      final MutationGroup<int> group = cubit.mutationGroup();
      final Mutation<int> first = group('first');
      final Mutation<int> second = group('second');

      await cubit.close();

      expect(first.isDisposed, isTrue);
      expect(second.isDisposed, isTrue);
    });

    test('forwards its options', () {
      final CounterCubit cubit = CounterCubit();
      addTearDown(cubit.close);

      final MutationGroup<int> group = cubit.mutationGroup(
        keepAliveStates: const {KeepAliveState.error},
        concurrency: MutationConcurrency.queue,
      );

      expect(group.keepAliveStates, {KeepAliveState.error});
      expect(group.concurrency, MutationConcurrency.queue);
    });
  });

  group('debounce', () {
    test('takes its own duration, leading, and trailing', () {
      fakeAsync((async) {
        final CounterCubit cubit = CounterCubit();
        final Debounce debounce = cubit.debounce(
          duration: const Duration(seconds: 1),
          leading: true,
          trailing: true,
        );
        int calls = 0;

        debounce.run(() => calls++);
        expect(calls, 1);

        debounce.run(() => calls++);
        async.elapse(const Duration(milliseconds: 999));
        expect(calls, 1);
        async.elapse(const Duration(milliseconds: 1));
        expect(calls, 2);

        cubit.close();
      });
    });

    test('takes its own maxWait', () {
      fakeAsync((async) {
        final CounterCubit cubit = CounterCubit();
        final Debounce debounce = cubit.debounce(
          duration: const Duration(seconds: 2),
          maxWait: const Duration(seconds: 3),
        );
        int calls = 0;

        // The calls never stop for the whole duration.
        for (int second = 0; second < 3; second++) {
          debounce.run(() => calls++);
          expect(calls, 0);
          async.elapse(const Duration(seconds: 1));
        }
        expect(calls, 1);

        cubit.close();
      });
    });

    test('waits for 300 milliseconds by default', () {
      fakeAsync((async) {
        final CounterCubit cubit = CounterCubit();
        int calls = 0;

        cubit.debounce().run(() => calls++);
        async.elapse(const Duration(milliseconds: 299));
        expect(calls, 0);
        async.elapse(const Duration(milliseconds: 1));
        expect(calls, 1);

        cubit.close();
      });
    });

    test('drops a waiting call on close', () {
      fakeAsync((async) {
        final CounterCubit cubit = CounterCubit();
        final Debounce debounce = cubit.debounce();
        int calls = 0;

        debounce.run(() => calls++);
        expect(debounce.isPending(), isTrue);
        cubit.close();
        async.elapse(const Duration(seconds: 1));

        expect(calls, 0);
        expect(debounce.isPending(), isFalse);
      });
    });
  });

  group('throttle', () {
    test('takes its own duration', () {
      fakeAsync((async) {
        final CounterCubit cubit = CounterCubit();
        final Throttle throttle = cubit.throttle(
          duration: const Duration(seconds: 1),
        );
        int calls = 0;

        throttle.run(() => calls++);
        async.elapse(const Duration(milliseconds: 999));
        throttle.run(() => calls++);
        expect(calls, 1);

        async.elapse(const Duration(milliseconds: 1));
        throttle.run(() => calls++);
        expect(calls, 2);

        cubit.close();
      });
    });

    test('takes its own leading and trailing', () {
      fakeAsync((async) {
        final CounterCubit cubit = CounterCubit();
        final Throttle throttle = cubit.throttle(leading: true, trailing: true);
        final List<String> calls = [];

        throttle
          ..run(() => calls.add('first'))
          ..run(() => calls.add('last'));
        expect(calls, ['first']);
        async.elapse(const Duration(milliseconds: 300));
        expect(calls, ['first', 'last']);

        cubit.close();
      });
    });

    test('drops a waiting call on close', () {
      fakeAsync((async) {
        final CounterCubit cubit = CounterCubit();
        final Throttle throttle = cubit.throttle(trailing: true);
        int calls = 0;

        throttle.run(() => calls++);
        expect(throttle.isTrailingPending(), isTrue);
        cubit.close();
        async.elapse(const Duration(seconds: 1));

        expect(calls, 0);
        expect(throttle.isTrailingPending(), isFalse);
      });
    });
  });

  group('debounceRun', () {
    test('runs once the calls have stopped, separately for each key', () {
      fakeAsync((async) {
        final CounterCubit cubit = CounterCubit();
        final List<String> calls = [];

        cubit
          ..debounceRun(() => calls.add('dropped'))
          ..debounceRun(() => calls.add('last'))
          ..debounceRun(
            () => calls.add('key'),
            key: 'key',
            duration: const Duration(milliseconds: 500),
          );

        async.elapse(const Duration(milliseconds: 300));
        expect(calls, ['last']);

        async.elapse(const Duration(milliseconds: 200));
        expect(calls, ['last', 'key']);

        cubit.close();
      });
    });

    test('drops a waiting call on close', () {
      fakeAsync((async) {
        final CounterCubit cubit = CounterCubit();
        int calls = 0;

        cubit
          ..debounceRun(() => calls++)
          ..close();
        async.elapse(const Duration(seconds: 1));

        expect(calls, 0);
      });
    });
  });

  group('throttleRun', () {
    test('drops the calls in between, separately for each key', () {
      fakeAsync((async) {
        final CounterCubit cubit = CounterCubit();
        final List<String> calls = [];

        cubit
          ..throttleRun(() => calls.add('first'))
          ..throttleRun(() => calls.add('dropped'))
          ..throttleRun(() => calls.add('key'), key: 'key');
        expect(calls, ['first', 'key']);

        async.elapse(const Duration(milliseconds: 300));
        cubit.throttleRun(() => calls.add('second'));
        expect(calls, ['first', 'key', 'second']);

        cubit.close();
      });
    });
  });

  group('disposeWith', () {
    test('disposes a mutation, a group, and a task of your own', () async {
      final CounterCubit cubit = CounterCubit();
      final Mutation<int> mutation = Mutation<int>().disposeWith(cubit);
      final MutationGroup<int> group = MutationGroup<int>().disposeWith(cubit);
      final Mutation<int> grouped = group('item');
      final FutureTask<int> task = FutureTask<int>(
        build: () async => 1,
        getState: AsyncInitial<int>.new,
        setState: (_) {},
      ).disposeWith(cubit);

      await cubit.close();

      expect(mutation.isDisposed, isTrue);
      expect(grouped.isDisposed, isTrue);
      expect(task.isDisposed, isTrue);
    });

    test('cancels a subscription and a timer', () async {
      final CounterCubit cubit = CounterCubit();
      final StreamController<int> events = StreamController();
      addTearDown(events.close);
      events.stream.listen((_) {}).disposeWith(cubit);
      final Timer timer = Timer(
        const Duration(days: 1),
        () {},
      ).disposeWith(cubit);

      expect(events.hasListener, isTrue);
      expect(timer.isActive, isTrue);

      await cubit.close();

      expect(events.hasListener, isFalse);
      expect(timer.isActive, isFalse);
    });
  });

  group('close', () {
    test('disposes the resources in reverse order, before it returns', () {
      final List<String> log = [];
      final CounterCubit cubit = CounterCubit();
      _Resource('first', log).disposeWith(cubit);
      _Resource('second', log).disposeWith(cubit);

      cubit.close();

      expect(log, ['second', 'first']);
    });

    test('disposes them only once', () async {
      final List<String> log = [];
      final CounterCubit cubit = CounterCubit();
      _Resource('only', log).disposeWith(cubit);

      await cubit.close();
      await cubit.close();

      expect(log, ['only']);
    });

    test(
      'still closes when a resource fails, and passes the error on',
      () async {
        final RecordingObserver observer = recordObserver();
        final List<String> log = [];
        final StateError error = StateError('dispose failed');
        final CounterCubit cubit = CounterCubit();
        _Resource('first', log).disposeWith(cubit);
        _Resource('failing', log, error: error).disposeWith(cubit);

        await expectLater(cubit.close(), throwsA(same(error)));

        expect(log, ['failing', 'first']);
        expect(cubit.isClosed, isTrue);
        expect(observer.log, ['create', 'close']);
      },
    );
  });

  group('A closed Cubit', () {
    test('creates nothing', () async {
      final CounterCubit cubit = CounterCubit();
      await cubit.close();

      expect(cubit.mutation<int>, throwsStateError);
      expect(cubit.mutationGroup<int>, throwsStateError);
      expect(cubit.debounce, throwsStateError);
      expect(cubit.throttle, throwsStateError);
      expect(() => cubit.debounceRun(() {}), throwsStateError);
      expect(() => cubit.throttleRun(() {}), throwsStateError);
      expect(
        () => cubit.futureTask(
          build: () async => 1,
          getState: AsyncInitial<int>.new,
          setState: (_) {},
        ),
        throwsStateError,
      );
      expect(
        () => cubit.streamTask(
          build: () => Stream.value(1),
          getState: AsyncInitial<int>.new,
          setState: (_) {},
        ),
        throwsStateError,
      );
    });

    test('disposes a resource it is given at once', () async {
      final List<String> log = [];
      final CounterCubit cubit = CounterCubit();
      await cubit.close();

      expect(() => _Resource('late', log).disposeWith(cubit), throwsStateError);
      expect(log, ['late']);
    });
  });
}
