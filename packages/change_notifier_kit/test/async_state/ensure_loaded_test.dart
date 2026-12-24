import 'dart:async';

import 'package:flutter_test/flutter_test.dart';

import '../helpers/test_async_notifiers.dart';

void main() {
  test('returns the current data without loading again', () async {
    final TestFutureNotifier<int> notifier = TestFutureNotifier(() async => 1);
    addTearDown(notifier.dispose);
    await pumpEventQueue();

    expect(await notifier.ensureLoaded(), 1);
    expect(notifier.builds, 1);
  });

  test('waits for the initial build of a new notifier', () async {
    final TestFutureNotifier<int> notifier = TestFutureNotifier(() async => 1);
    addTearDown(notifier.dispose);

    expect(await notifier.ensureLoaded(), 1);
    expect(notifier.builds, 1);
  });

  test('loads when nothing has loaded yet', () async {
    final TestFutureNotifier<int> notifier = TestFutureNotifier(
      () async => 1,
      startInitialBuild: false,
    );
    addTearDown(notifier.dispose);
    await pumpEventQueue();

    expect(await notifier.ensureLoaded(), 1);
    expect(notifier.builds, 1);
  });

  test('loads once for calls at the same time', () async {
    final TestFutureNotifier<int> notifier = TestFutureNotifier(
      () async => 1,
      startInitialBuild: false,
    );
    addTearDown(notifier.dispose);

    expect(
      await Future.wait([notifier.ensureLoaded(), notifier.ensureLoaded()]),
      [1, 1],
    );
    expect(notifier.builds, 1);
  });

  test('follows a rebuild that replaces the running build', () async {
    final TestFutureNotifier<int> notifier = TestFutureNotifier(
      () => Completer<int>().future,
    );
    addTearDown(notifier.dispose);
    await pumpEventQueue();

    final Future<int> data = notifier.ensureLoaded();
    notifier.load = () async => 2;
    unawaited(notifier.rebuild());

    expect(await data, 2);
  });

  test('tries once more after an error, and fails with the new one', () async {
    final TestFutureNotifier<int> notifier = TestFutureNotifier(
      () async => throw StateError('first'),
    );
    addTearDown(notifier.dispose);
    await pumpEventQueue();
    final StateError second = StateError('second');
    notifier.load = () async => throw second;

    await expectLater(notifier.ensureLoaded(), throwsA(same(second)));
    expect(notifier.builds, 2);
  });

  test('waits for the first event of a stream', () async {
    final StreamController<int> events = StreamController();
    addTearDown(events.close);
    final TestStreamNotifier<int> notifier = TestStreamNotifier(
      () => events.stream,
    );
    addTearDown(notifier.dispose);
    final Future<int> data = notifier.ensureLoaded();
    await pumpEventQueue();

    events.add(1);

    expect(await data, 1);
    expect(notifier.builds, 1);
  });

  test('fails when the notifier is disposed before there is data', () async {
    final TestFutureNotifier<int> notifier = TestFutureNotifier(
      () => Completer<int>().future,
    );
    final Future<int> data = notifier.ensureLoaded();
    await pumpEventQueue();

    final Future<void> expectation = expectLater(data, throwsStateError);
    notifier.dispose();

    await expectation;
  });
}
