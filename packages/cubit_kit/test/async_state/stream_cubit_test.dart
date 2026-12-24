import 'dart:async';

import 'package:cubit_kit/cubit_kit.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/test_cubits.dart';

void main() {
  test('sets each event as data', () async {
    final StreamController<int> events = StreamController();
    addTearDown(events.close);
    final TestStreamCubit<int> cubit = TestStreamCubit(() => events.stream);
    addTearDown(cubit.close);
    final List<AsyncState<int>> states = [];
    cubit.subscribe(states.add);

    events
      ..add(1)
      ..add(2);
    await pumpEventQueue();

    expect(states, const [AsyncData<int>(1), AsyncData<int>(2)]);
  });

  test('shows its loading message at the start, and on a rebuild', () async {
    final TestStreamCubit<int> cubit = TestStreamCubit(
      () => Stream.value(1),
      loadingMessage: 'Connecting',
    );
    addTearDown(cubit.close);
    final List<AsyncState<int>> states = [cubit.state];
    cubit.subscribe(states.add);
    await pumpEventQueue();

    await cubit.rebuild();
    await pumpEventQueue();

    expect(states, const [
      AsyncLoading<int>('Connecting'),
      AsyncData<int>(1),
      AsyncLoading<int>('Connecting'),
      AsyncData<int>(1),
    ]);
  });

  test('waits for refresh when startInitialBuild is false', () async {
    final TestStreamCubit<int> cubit = TestStreamCubit(
      () => Stream.value(1),
      startInitialBuild: false,
    );
    addTearDown(cubit.close);
    await pumpEventQueue();
    expect(cubit.builds, 0);
    expect(cubit.state, const AsyncInitial<int>());

    await cubit.refresh();
    await pumpEventQueue();
    expect(cubit.state, const AsyncData<int>(1));
  });

  test('keeps loading when the stream ends without data', () async {
    final TestStreamCubit<int> cubit = TestStreamCubit(
      () => const Stream.empty(),
    );
    addTearDown(cubit.close);

    await pumpEventQueue();

    expect(cubit.state, const AsyncLoading<int>());
  });

  test('keeps the data when the stream ends', () async {
    final TestStreamCubit<int> cubit = TestStreamCubit(() => Stream.value(1));
    addTearDown(cubit.close);

    await pumpEventQueue();

    expect(cubit.state, const AsyncData<int>(1));
  });

  test('rebuild cancels the previous stream and drops its events', () async {
    bool isFirstCancelled = false;
    final StreamController<int> first = StreamController(
      onCancel: () => isFirstCancelled = true,
    );
    final StreamController<int> second = StreamController();
    addTearDown(first.close);
    addTearDown(second.close);
    final TestStreamCubit<int> cubit = TestStreamCubit(() => first.stream);
    addTearDown(cubit.close);
    await pumpEventQueue();
    cubit.open = () => second.stream;

    await cubit.rebuild();
    first.add(1);
    second.add(2);
    await pumpEventQueue();

    expect(isFirstCancelled, isTrue);
    expect(cubit.state, const AsyncData<int>(2));
  });

  test('refresh starts the stream again and keeps the data', () async {
    final List<StreamController<int>> streams = [];
    final TestStreamCubit<int> cubit = TestStreamCubit(() {
      final StreamController<int> stream = StreamController();
      addTearDown(stream.close);
      streams.add(stream);
      return stream.stream;
    });
    addTearDown(cubit.close);
    await pumpEventQueue();
    streams.single.add(1);
    await pumpEventQueue();

    await cubit.refresh();

    expect(cubit.state, const AsyncData<int>(1));
    expect(streams.first.hasListener, isFalse);

    streams.last.add(2);
    await pumpEventQueue();

    expect(cubit.state, const AsyncData<int>(2));
  });

  test('stopBuild pauses the stream, and startBuild resumes it', () async {
    final StreamController<int> events = StreamController.broadcast();
    addTearDown(events.close);
    final TestStreamCubit<int> cubit = TestStreamCubit(() => events.stream);
    addTearDown(cubit.close);
    await pumpEventQueue();
    events.add(1);
    await pumpEventQueue();
    final List<AsyncState<int>> states = [];
    cubit.stream.listen(states.add);

    cubit.stopBuild();
    expect(events.hasListener, isFalse);
    events.add(2);
    await pumpEventQueue();
    cubit.startBuild();
    await pumpEventQueue();
    events.add(3);
    await pumpEventQueue();

    expect(cubit.builds, 2);
    expect(states, const [AsyncData<int>(3)]);
  });

  test('invalidate opens the stream again and keeps the data', () async {
    final List<StreamController<int>> streams = [];
    final TestStreamCubit<int> cubit = TestStreamCubit(() {
      streams.add(StreamController());
      return streams.last.stream;
    });
    addTearDown(cubit.close);
    await pumpEventQueue();
    streams.single.add(1);
    await pumpEventQueue();

    await cubit.invalidate();

    expect(streams, hasLength(2));
    expect(streams.first.hasListener, isFalse);
    expect(cubit.state, const AsyncData<int>(1));
  });

  test('stopBuild and close cancel the stream', () async {
    int cancellations = 0;
    final TestStreamCubit<int> cubit = TestStreamCubit(
      () => StreamController<int>(onCancel: () => cancellations++).stream,
    );
    await pumpEventQueue();

    cubit.stopBuild();
    await pumpEventQueue();
    expect(cancellations, 1);

    await cubit.refresh();
    await cubit.close();

    expect(cubit.builds, 2);
    expect(cancellations, 2);
  });

  test('states set inside an async* build are protected too', () async {
    final Completer<void> gate = Completer();
    late final TestStreamCubit<int> cubit;
    cubit = TestStreamCubit(() async* {
      final int build = cubit.builds;
      if (build == 1) await gate.future;
      // ignore: invalid_use_of_protected_member
      cubit.setLoading(message: 'Build $build');
      yield build;
    });
    addTearDown(cubit.close);
    final List<AsyncState<int>> states = [];
    cubit.subscribe(states.add);
    await pumpEventQueue();

    // Cancelling the first stream waits for its generator.
    final Future<void> rebuild = cubit.rebuild();
    await pumpEventQueue();
    gate.complete();
    await rebuild;
    await pumpEventQueue();

    expect(states, const [AsyncLoading<int>('Build 2'), AsyncData<int>(2)]);
  });
}
