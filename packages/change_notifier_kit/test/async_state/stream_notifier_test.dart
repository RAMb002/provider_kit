import 'dart:async';

import 'package:change_notifier_kit/change_notifier_kit.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/test_async_notifiers.dart';

void main() {
  setUp(ChangeNotifierKit.resetForTesting);

  test('publishes each event as data', () async {
    final StreamController<int> events = StreamController<int>();
    addTearDown(events.close);
    final TestStreamNotifier<int> notifier = TestStreamNotifier<int>(
      () => events.stream,
    );
    addTearDown(notifier.dispose);
    final List<AsyncState<int>> states = <AsyncState<int>>[];
    notifier.subscribe(states.add);

    events
      ..add(1)
      ..add(2);
    await pumpEventQueue();

    expect(states, <AsyncState<int>>[
      const AsyncData<int>(1),
      const AsyncData<int>(2),
    ]);
  });

  test('rebuild shows its loading message', () async {
    final StreamController<int> events = StreamController();
    addTearDown(events.close);
    final TestStreamNotifier<int> notifier = TestStreamNotifier(
      () => events.stream,
      initialState: const AsyncData<int>(0),
      loadingMessage: 'Connecting',
    );
    addTearDown(notifier.dispose);
    await pumpEventQueue();
    expect(notifier.state, const AsyncData<int>(0));
    notifier.open = () => const Stream.empty();

    notifier.rebuild().ignore();
    await pumpEventQueue();

    expect(notifier.state, const AsyncLoading<int>('Connecting'));
  });

  test('keeps loading when the stream ends without data', () async {
    final TestStreamNotifier<int> notifier = TestStreamNotifier<int>(
      () => const Stream<int>.empty(),
    );
    addTearDown(notifier.dispose);

    await pumpEventQueue();

    expect(notifier.state, const AsyncLoading<int>());
  });

  test('keeps the data when the stream ends', () async {
    final TestStreamNotifier<int> notifier = TestStreamNotifier<int>(
      () => Stream<int>.value(1),
    );
    addTearDown(notifier.dispose);

    await pumpEventQueue();

    expect(notifier.state, const AsyncData<int>(1));
  });

  test(
    'rebuild cancels the previous subscription and drops its events',
    () async {
      bool isFirstCancelled = false;
      final StreamController<int> first = StreamController<int>(
        onCancel: () => isFirstCancelled = true,
      );
      final StreamController<int> second = StreamController<int>();
      addTearDown(first.close);
      addTearDown(second.close);
      final TestStreamNotifier<int> notifier = TestStreamNotifier<int>(
        () => first.stream,
      );
      addTearDown(notifier.dispose);
      await pumpEventQueue();
      notifier.open = () => second.stream;

      await notifier.rebuild();
      second.add(2);
      await pumpEventQueue();

      expect(isFirstCancelled, isTrue);
      expect(notifier.state, const AsyncData<int>(2));
    },
  );

  test('stopBuild pauses the stream, and startBuild resumes it', () async {
    final StreamController<int> events = StreamController<int>.broadcast();
    addTearDown(events.close);
    final TestStreamNotifier<int> notifier = TestStreamNotifier<int>(
      () => events.stream,
    );
    addTearDown(notifier.dispose);
    await pumpEventQueue();
    events.add(1);
    await pumpEventQueue();
    final List<AsyncState<int>> states = <AsyncState<int>>[];
    notifier
      ..addListener(() => states.add(notifier.state))
      ..stopBuild();
    expect(events.hasListener, isFalse);
    events.add(2);
    await pumpEventQueue();

    notifier.startBuild();
    await pumpEventQueue();
    events.add(3);
    await pumpEventQueue();

    expect(notifier.builds, 2);
    expect(states, <AsyncState<int>>[const AsyncData<int>(3)]);
  });

  test('invalidate opens the stream again and keeps the data', () async {
    final List<StreamController<int>> streams = <StreamController<int>>[];
    final TestStreamNotifier<int> notifier = TestStreamNotifier<int>(() {
      streams.add(StreamController<int>());
      return streams.last.stream;
    });
    addTearDown(notifier.dispose);
    await pumpEventQueue();
    streams.single.add(1);
    await pumpEventQueue();

    await notifier.invalidate();

    expect(streams, hasLength(2));
    expect(streams.first.hasListener, isFalse);
    expect(notifier.state, const AsyncData<int>(1));
  });

  test('stopBuild and dispose cancel the subscription', () async {
    int cancellations = 0;
    final TestStreamNotifier<int> notifier = TestStreamNotifier<int>(
      () => StreamController<int>(onCancel: () => cancellations++).stream,
    );
    await pumpEventQueue();

    notifier.stopBuild();
    await pumpEventQueue();
    await notifier.refresh();
    notifier.dispose();
    await pumpEventQueue();

    expect(notifier.builds, 2);
    expect(cancellations, 2);
  });
}
