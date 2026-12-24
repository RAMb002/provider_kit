// ignore_for_file: invalid_use_of_protected_member

import 'dart:async';

import 'package:change_notifier_kit/change_notifier_kit.dart';
import 'package:fake_async/fake_async.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/spy_observer.dart';
import '../helpers/test_async_notifiers.dart';
import '../helpers/test_notifiers.dart';

/// Records its disposal, and can fail.
class _Resource extends ChangeNotifier {
  _Resource(this.name, this.log, {this.error});

  final String name;
  final List<String> log;
  final Object? error;

  @override
  void dispose() {
    log.add(name);
    super.dispose();
    if (error case final Object error) throw error;
  }
}

FutureTask<int> _futureTask(StateNotifier<Object?> notifier) {
  return notifier.futureTask(
    build: () async => 1,
    getState: AsyncInitial<int>.new,
    setState: (_) {},
  );
}

StreamTask<int> _streamTask(StateNotifier<Object?> notifier) {
  return notifier.streamTask(
    build: () => Stream.value(1),
    getState: AsyncInitial<int>.new,
    setState: (_) {},
  );
}

void main() {
  tearDown(ChangeNotifierKit.resetForTesting);

  final Map<String, StateNotifier<Object?> Function()> notifiers = {
    'StateNotifier': () => TestStateNotifier<int>(0),
    'AsyncStateNotifier': TestAsyncStateNotifier<int>.new,
    'FutureNotifier': () => TestFutureNotifier<int>(() async => 1),
    'StreamNotifier': () => TestStreamNotifier<int>(() => Stream.value(1)),
  };

  for (final MapEntry(key: String type, value: create) in notifiers.entries) {
    group('A $type', () {
      test('disposes every resource it creates', () {
        fakeAsync((async) {
          final StateNotifier<Object?> notifier = create();
          final StateField<int> field = notifier.stateField(0);
          final Mutation<int> mutation = notifier.mutation();
          final Mutation<int> grouped = notifier.mutationGroup<int>()('item');
          final FutureTask<int> futureTask = _futureTask(notifier);
          final StreamTask<int> streamTask = _streamTask(notifier);
          int calls = 0;
          final Debounce debounce = notifier.debounce()..run(() => calls++);
          final Throttle throttle = notifier.throttle(trailing: true)
            ..run(() => calls++);
          notifier.debounceRun(() => calls++);

          notifier.dispose();
          async.elapse(const Duration(seconds: 1));

          expect(field.mounted, isFalse);
          expect(mutation.isDisposed, isTrue);
          expect(grouped.isDisposed, isTrue);
          expect(futureTask.isDisposed, isTrue);
          expect(streamTask.isDisposed, isTrue);
          expect(debounce.isPending(), isFalse);
          expect(throttle.isTrailingPending(), isFalse);
          expect(calls, 0);
        });
      });

      test('disposes the objects given to it with disposeWith', () async {
        final StateNotifier<Object?> notifier = create();
        final List<String> log = [];
        final StreamController<int> events = StreamController();
        addTearDown(events.close);
        _Resource('own', log).disposeWith(notifier);
        events.stream.listen((_) {}).disposeWith(notifier);

        notifier.dispose();

        expect(log, ['own']);
        expect(events.hasListener, isFalse);
      });

      test('creates nothing after its disposal', () {
        final StateNotifier<Object?> notifier = create()..dispose();

        expect(() => notifier.stateField(0), throwsStateError);
        expect(notifier.mutation<int>, throwsStateError);
        expect(notifier.mutationGroup<int>, throwsStateError);
        expect(() => _futureTask(notifier), throwsStateError);
        expect(() => _streamTask(notifier), throwsStateError);
        expect(notifier.debounce, throwsStateError);
        expect(notifier.throttle, throwsStateError);
        expect(() => notifier.debounceRun(() {}), throwsStateError);
        expect(() => notifier.throttleRun(() {}), throwsStateError);
      });
    });
  }

  test('debounceRun and throttleRun use one shared resource each', () {
    fakeAsync((async) {
      final TestStateNotifier<int> notifier = TestStateNotifier(0);
      final List<String> calls = [];

      notifier
        ..debounceRun(() => calls.add('replaced'))
        ..debounceRun(() => calls.add('debounced'))
        ..throttleRun(() => calls.add('throttled'))
        ..throttleRun(() => calls.add('dropped'));
      async.elapse(const Duration(milliseconds: 300));

      expect(calls, ['throttled', 'debounced']);
      notifier.dispose();
    });
  });

  group('Disposing a StateNotifier', () {
    test('disposes the newest resource first, and the notifier last', () {
      final SpyObserver observer = SpyObserver();
      ChangeNotifierKit.configure(observer: observer);
      final TestStateNotifier<int> notifier = TestStateNotifier(0);
      final Mutation<int> first = notifier.mutation();
      final Mutation<int> second = notifier.mutation();

      notifier.dispose();

      expect(
        [
          for (final (String event, StateSource<Object?> source, _)
              in observer.events)
            if (event == 'dispose') source,
        ],
        [second, first, notifier],
      );
    });

    test('twice disposes the resources only once', () {
      final TestStateNotifier<int> notifier = TestStateNotifier(0);
      final List<String> log = [];
      _Resource('only', log).disposeWith(notifier);

      notifier
        ..dispose()
        ..dispose();

      expect(log, ['only']);
    });

    test('still finishes when a resource fails, and throws its error', () {
      final SpyObserver observer = SpyObserver();
      ChangeNotifierKit.configure(observer: observer);
      final TestStateNotifier<int> notifier = TestStateNotifier(0);
      final List<String> log = [];
      final StateError error = StateError('dispose failed');
      _Resource('first', log).disposeWith(notifier);
      _Resource('failing', log, error: error).disposeWith(notifier);

      expect(notifier.dispose, throwsA(same(error)));

      expect(log, ['failing', 'first']);
      expect(notifier.mounted, isFalse);
      expect(observer.events.last, ('dispose', notifier, null));
    });
  });

  test('a failing resource does not keep a build running', () async {
    final StreamController<int> events = StreamController();
    addTearDown(events.close);
    final TestStreamNotifier<int> notifier = TestStreamNotifier(
      () => events.stream,
    );
    await pumpEventQueue();
    expect(events.hasListener, isTrue);
    _Resource('failing', [], error: 'failed').disposeWith(notifier);

    expect(notifier.dispose, throwsA('failed'));

    expect(events.hasListener, isFalse);
    expect(notifier.mounted, isFalse);
  });
}
