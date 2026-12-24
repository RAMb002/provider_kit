import 'dart:async';

import 'package:cubit_kit/cubit_kit.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/test_cubits.dart';
import '../helpers/uncaught_errors.dart';

void main() {
  test('sets the result as data, even an empty list', () async {
    final TestFutureCubit<List<int>> cubit = TestFutureCubit(() async => []);
    addTearDown(cubit.close);

    await pumpEventQueue();

    expect(cubit.state, isA<AsyncData<List<int>>>());
    expect(cubit.state.data, isEmpty);
  });

  test('refresh keeps the data until the new result arrives', () async {
    final TestFutureCubit<int> cubit = TestFutureCubit(() async => 1);
    addTearDown(cubit.close);
    await pumpEventQueue();
    final Completer<int> result = Completer();
    cubit.load = () => result.future;

    final Future<void> refresh = cubit.refresh();
    await pumpEventQueue();
    expect(cubit.state, const AsyncData<int>(1));

    result.complete(2);
    await refresh;
    expect(cubit.state, const AsyncData<int>(2));
  });

  test('refresh joins a build that is running', () async {
    final Completer<int> result = Completer();
    final TestFutureCubit<int> cubit = TestFutureCubit(() => result.future);
    addTearDown(cubit.close);
    await pumpEventQueue();

    final Future<void> refresh = cubit.refresh();
    result.complete(1);
    await refresh;

    expect(cubit.builds, 1);
    expect(cubit.state, const AsyncData<int>(1));
  });

  test('rebuild shows loading and drops the replaced result', () async {
    final Completer<int> first = Completer();
    final TestFutureCubit<int> cubit = TestFutureCubit(
      () => first.future,
      initialState: const AsyncData(0),
      loadingMessage: 'Loading',
    );
    addTearDown(cubit.close);
    await pumpEventQueue();
    final Completer<int> second = Completer();
    cubit.load = () => second.future;

    final Future<void> rebuild = cubit.rebuild();
    await pumpEventQueue();
    expect(cubit.state, const AsyncLoading<int>('Loading'));

    first.complete(1);
    second.complete(2);
    await rebuild;

    expect(cubit.builds, 2);
    expect(cubit.state, const AsyncData<int>(2));
  });

  test('stopBuild drops the running build without starting another', () async {
    final Completer<int> result = Completer();
    final TestFutureCubit<int> cubit = TestFutureCubit(() => result.future);
    addTearDown(cubit.close);
    await pumpEventQueue();

    cubit.stopBuild();
    result.complete(1);
    await pumpEventQueue();

    expect(cubit.builds, 1);
    expect(cubit.state, const AsyncLoading<int>());

    cubit.load = () async => 2;
    await cubit.refresh();

    expect(cubit.state, const AsyncData<int>(2));
  });

  test('invalidate replaces the running build and keeps the data', () async {
    final Completer<int> first = Completer();
    final TestFutureCubit<int> cubit = TestFutureCubit(
      () => first.future,
      initialState: const AsyncData(0),
    );
    addTearDown(cubit.close);
    final List<AsyncState<int>> states = [];
    cubit.stream.listen(states.add);
    await pumpEventQueue();
    cubit.load = () async => 2;

    final Future<void> refresh = cubit.refresh();
    final Future<void> invalidate = cubit.invalidate();
    first.complete(1);
    await Future.wait([refresh, invalidate]);
    await pumpEventQueue();

    expect(cubit.builds, 2);
    expect(states, const [AsyncData<int>(2)]);
  });

  test('invalidate fails with the error of the new build', () async {
    final List<Object> uncaught = await runCatchingUncaught(() async {
      final TestFutureCubit<int> cubit = TestFutureCubit(() async => 1);
      await pumpEventQueue();
      cubit.load = () async => throw StateError('offline');

      await expectLater(cubit.invalidate(), throwsStateError);

      expect(cubit.state, const AsyncData<int>(1));
      expect(cubit.errors.single, isStateError);
      await cubit.close();
    });

    expect(uncaught, isEmpty);
  });

  test('invalidate loads nothing before the first build', () async {
    final TestFutureCubit<int> cubit = TestFutureCubit(
      () async => 1,
      startInitialBuild: false,
    );
    addTearDown(cubit.close);

    await cubit.invalidate();
    await pumpEventQueue();

    expect(cubit.builds, 0);
    expect(cubit.state, const AsyncInitial<int>());
  });

  test('startBuild loads once when startInitialBuild is false', () async {
    final TestFutureCubit<int> cubit = TestFutureCubit(
      () async => 1,
      startInitialBuild: false,
      loadingMessage: 'Loading',
    );
    addTearDown(cubit.close);
    final List<AsyncState<int>> states = [];
    cubit.stream.listen(states.add);
    await pumpEventQueue();

    cubit.startBuild();
    await pumpEventQueue();
    cubit.startBuild();
    await pumpEventQueue();

    expect(cubit.builds, 1);
    expect(states, const [AsyncLoading<int>('Loading'), AsyncData<int>(1)]);
  });

  test('startBuild does nothing after the initial build', () async {
    final TestFutureCubit<int> cubit = TestFutureCubit(() async => 1)
      ..startBuild();
    addTearDown(cubit.close);
    await pumpEventQueue();

    cubit.startBuild();
    await pumpEventQueue();

    expect(cubit.builds, 1);
  });

  test('startBuild loads again after stopBuild', () async {
    final TestFutureCubit<int> cubit = TestFutureCubit(() async => 1);
    addTearDown(cubit.close);
    await pumpEventQueue();
    final List<AsyncState<int>> states = [];
    cubit.stream.listen(states.add);

    cubit
      ..load = (() async => 2)
      ..stopBuild()
      ..startBuild();
    await pumpEventQueue();

    expect(cubit.builds, 2);
    expect(states, const [AsyncData<int>(2)]);
  });

  test('emits each state once, through the stream', () async {
    final TestFutureCubit<int> cubit = TestFutureCubit(() async => 1);
    final List<AsyncState<int>> states = [];
    cubit.stream.listen(states.add);
    await pumpEventQueue();

    cubit.load = () async => 2;
    await cubit.rebuild();
    await cubit.close();

    expect(states, const [
      AsyncData<int>(1),
      AsyncLoading<int>(),
      AsyncData<int>(2),
    ]);
  });
}
