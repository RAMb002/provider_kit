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

  test('invalidate drops the running build without starting another', () async {
    final Completer<int> result = Completer<int>();
    final TestFutureNotifier<int> notifier = TestFutureNotifier<int>(
      () => result.future,
    );
    addTearDown(notifier.dispose);
    await pumpEventQueue();

    notifier.invalidate();
    result.complete(1);
    await pumpEventQueue();

    expect(notifier.builds, 1);
    expect(notifier.state, const AsyncLoading<int>());

    notifier.load = () async => 2;
    await notifier.refresh();

    expect(notifier.state, const AsyncData<int>(2));
  });
}
