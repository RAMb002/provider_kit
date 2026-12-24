import 'dart:async';

import 'package:change_notifier_kit/change_notifier_kit.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/test_async_notifiers.dart';

void main() {
  setUp(ChangeNotifierKit.resetForTesting);

  test('publishes the result as data, even an empty list', () async {
    final TestFutureNotifier<List<int>> notifier =
        TestFutureNotifier<List<int>>(() async => <int>[]);
    addTearDown(notifier.dispose);

    await pumpEventQueue();

    expect(notifier.state, isA<AsyncData<List<int>>>());
    expect(notifier.data, isEmpty);
  });

  test('refresh keeps the data until the new result arrives', () async {
    final TestFutureNotifier<int> notifier = TestFutureNotifier<int>(
      () async => 1,
    );
    addTearDown(notifier.dispose);
    await pumpEventQueue();
    final Completer<int> result = Completer<int>();
    notifier.load = () => result.future;

    final Future<void> refresh = notifier.refresh();
    await pumpEventQueue();

    expect(notifier.state, const AsyncData<int>(1));

    result.complete(2);
    await refresh;

    expect(notifier.state, const AsyncData<int>(2));
  });

  test('refresh joins a build that is running', () async {
    final Completer<int> result = Completer<int>();
    final TestFutureNotifier<int> notifier = TestFutureNotifier<int>(
      () => result.future,
    );
    addTearDown(notifier.dispose);
    await pumpEventQueue();

    final Future<void> refresh = notifier.refresh();
    result.complete(1);
    await refresh;

    expect(notifier.builds, 1);
    expect(notifier.state, const AsyncData<int>(1));
  });

  test('rebuild shows loading and drops the replaced result', () async {
    final Completer<int> first = Completer<int>();
    final TestFutureNotifier<int> notifier = TestFutureNotifier<int>(
      () => first.future,
      initialState: const AsyncData<int>(0),
      loadingMessage: 'Loading',
    );
    addTearDown(notifier.dispose);
    await pumpEventQueue();
    final Completer<int> second = Completer<int>();
    notifier.load = () => second.future;

    final Future<void> rebuild = notifier.rebuild();
    await pumpEventQueue();

    expect(notifier.state, const AsyncLoading<int>('Loading'));

    first.complete(1);
    second.complete(2);
    await rebuild;

    expect(notifier.builds, 2);
    expect(notifier.state, const AsyncData<int>(2));
  });

  test('invalidate replaces the running build and keeps the data', () async {
    final Completer<int> first = Completer<int>();
    final TestFutureNotifier<int> notifier = TestFutureNotifier<int>(
      () => first.future,
      initialState: const AsyncData<int>(0),
    );
    addTearDown(notifier.dispose);
    final List<AsyncState<int>> states = <AsyncState<int>>[];
    notifier.addListener(() => states.add(notifier.state));
    await pumpEventQueue();
    notifier.load = () async => 2;

    final Future<void> refresh = notifier.refresh();
    final Future<void> invalidate = notifier.invalidate();
    first.complete(1);
    await Future.wait(<Future<void>>[refresh, invalidate]);

    expect(notifier.builds, 2);
    expect(states, <AsyncState<int>>[const AsyncData<int>(2)]);
  });

  test('invalidate fails with the error of the new build', () async {
    final TestFutureNotifier<int> notifier = TestFutureNotifier<int>(
      () async => 1,
    );
    addTearDown(notifier.dispose);
    await pumpEventQueue();
    notifier.load = () async => throw StateError('offline');

    await expectLater(notifier.invalidate(), throwsStateError);

    expect(notifier.state, const AsyncData<int>(1));
    expect(notifier.hookErrors, isEmpty);
  });

  test('invalidate loads nothing before the first build', () async {
    final TestFutureNotifier<int> notifier = TestFutureNotifier<int>(
      () async => 1,
      startInitialBuild: false,
    );
    addTearDown(notifier.dispose);

    await notifier.invalidate();
    await pumpEventQueue();

    expect(notifier.builds, 0);
    expect(notifier.state, const AsyncInitial<int>());
  });

  test('startBuild loads once when startInitialBuild is false', () async {
    final TestFutureNotifier<int> notifier = TestFutureNotifier<int>(
      () async => 1,
      startInitialBuild: false,
      loadingMessage: 'Loading',
    );
    addTearDown(notifier.dispose);
    final List<AsyncState<int>> states = <AsyncState<int>>[];
    notifier.addListener(() => states.add(notifier.state));
    await pumpEventQueue();

    notifier.startBuild();
    await pumpEventQueue();
    notifier.startBuild();
    await pumpEventQueue();

    expect(notifier.builds, 1);
    expect(states, <AsyncState<int>>[
      const AsyncLoading<int>('Loading'),
      const AsyncData<int>(1),
    ]);
  });

  test('startBuild does nothing after the initial build', () async {
    final TestFutureNotifier<int> notifier = TestFutureNotifier<int>(
      () async => 1,
    )..startBuild();
    addTearDown(notifier.dispose);
    await pumpEventQueue();

    notifier.startBuild();
    await pumpEventQueue();

    expect(notifier.builds, 1);
  });

  test('startBuild loads again after stopBuild', () async {
    final TestFutureNotifier<int> notifier = TestFutureNotifier<int>(
      () async => 1,
    );
    addTearDown(notifier.dispose);
    await pumpEventQueue();
    final List<AsyncState<int>> states = <AsyncState<int>>[];
    notifier
      ..addListener(() => states.add(notifier.state))
      ..load = (() async => 2)
      ..stopBuild()
      ..startBuild();
    await pumpEventQueue();

    expect(notifier.builds, 2);
    expect(states, <AsyncState<int>>[const AsyncData<int>(2)]);
  });

  test('stopBuild drops the running build without starting another', () async {
    final Completer<int> result = Completer<int>();
    final TestFutureNotifier<int> notifier = TestFutureNotifier<int>(
      () => result.future,
    );
    addTearDown(notifier.dispose);
    await pumpEventQueue();

    notifier.stopBuild();
    result.complete(1);
    await pumpEventQueue();

    expect(notifier.builds, 1);
    expect(notifier.state, const AsyncLoading<int>());

    notifier.load = () async => 2;
    await notifier.refresh();

    expect(notifier.state, const AsyncData<int>(2));
  });
}
