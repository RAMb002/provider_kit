import 'dart:async';

import 'package:flutter_test/flutter_test.dart';

import '../helpers/test_cubits.dart';

void main() {
  test('returns the current data without loading again', () async {
    final TestFutureCubit<int> cubit = TestFutureCubit(() async => 1);
    addTearDown(cubit.close);
    await pumpEventQueue();

    expect(await cubit.ensureLoaded(), 1);
    expect(cubit.builds, 1);
  });

  test('waits for the initial build of a new Cubit', () async {
    final TestFutureCubit<int> cubit = TestFutureCubit(() async => 1);
    addTearDown(cubit.close);

    expect(await cubit.ensureLoaded(), 1);
    expect(cubit.builds, 1);
  });

  test('loads when nothing has loaded yet', () async {
    final TestFutureCubit<int> cubit = TestFutureCubit(
      () async => 1,
      startInitialBuild: false,
    );
    addTearDown(cubit.close);
    await pumpEventQueue();

    expect(await cubit.ensureLoaded(), 1);
    expect(cubit.builds, 1);
  });

  test('follows a rebuild that replaces the running build', () async {
    final TestFutureCubit<int> cubit = TestFutureCubit(
      () => Completer<int>().future,
    );
    addTearDown(cubit.close);
    await pumpEventQueue();

    final Future<int> data = cubit.ensureLoaded();
    cubit.load = () async => 2;
    cubit.rebuild();

    expect(await data, 2);
  });

  test('tries once more after an error, and fails with the new one', () async {
    final TestFutureCubit<int> cubit = TestFutureCubit(
      () async => throw StateError('first'),
    );
    addTearDown(cubit.close);
    await pumpEventQueue();
    final StateError second = StateError('second');
    cubit.load = () async => throw second;

    await expectLater(cubit.ensureLoaded(), throwsA(same(second)));
    expect(cubit.builds, 2);
  });

  test('waits for the first event of a stream', () async {
    final StreamController<int> events = StreamController();
    addTearDown(events.close);
    final TestStreamCubit<int> cubit = TestStreamCubit(() => events.stream);
    addTearDown(cubit.close);
    final Future<int> data = cubit.ensureLoaded();
    await pumpEventQueue();

    events.add(1);

    expect(await data, 1);
    expect(cubit.builds, 1);
  });

  test('fails when the Cubit closes before there is data', () async {
    final TestFutureCubit<int> cubit = TestFutureCubit(
      () => Completer<int>().future,
    );
    final Future<int> data = cubit.ensureLoaded();
    await pumpEventQueue();

    final Future<void> expectation = expectLater(data, throwsStateError);
    await cubit.close();

    await expectation;
  });
}
