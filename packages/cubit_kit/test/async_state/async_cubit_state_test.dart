// ignore_for_file: invalid_use_of_protected_member
// ignore_for_file: invalid_use_of_visible_for_testing_member

import 'dart:async';

import 'package:cubit_kit/cubit_kit.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/recording_observer.dart';
import '../helpers/test_cubits.dart';
import '../helpers/uncaught_errors.dart';

/// Creates a Cubit that has finished its first build with [initial].
Future<TestFutureCubit<int>> _loaded([int initial = 0]) async {
  final TestFutureCubit<int> cubit = TestFutureCubit(
    () async => initial,
    loadingMessage: 'Loading',
  );
  addTearDown(cubit.close);
  await pumpEventQueue();

  return cubit;
}

/// Sees every state that goes through [emit], and can replace it.
mixin _EmitLog on Cubit<AsyncState<int>> {
  final List<AsyncState<int>> emitted = [];
  AsyncState<int> Function(AsyncState<int> state)? replace;

  @override
  void emit(AsyncState<int> state) {
    emitted.add(state);
    super.emit(replace?.call(state) ?? state);
  }
}

class _LoggedCubit = TestFutureCubit<int> with _EmitLog;

/// Answers one state with another one, while the first is being set.
class _ReactingCubit extends TestFutureCubit<int> {
  _ReactingCubit(super.load);

  @override
  void onChange(Change<AsyncState<int>> change) {
    super.onChange(change);
    if (change.nextState == const AsyncData<int>(1)) setData(100);
  }
}

/// Rejects every state while [isStrict] is set.
class _StrictCubit extends TestFutureCubit<int> {
  _StrictCubit(super.load);

  bool isStrict = false;

  @override
  void onChange(Change<AsyncState<int>> change) {
    super.onChange(change);
    if (isStrict) throw StateError('rejected');
  }
}

void main() {
  group('state helpers', () {
    test('setInitial sets AsyncInitial', () async {
      final TestFutureCubit<int> cubit = await _loaded();

      cubit.setInitial();

      expect(cubit.state, const AsyncInitial<int>());
    });

    test('setLoading uses the loading message by default', () async {
      final TestFutureCubit<int> cubit = await _loaded();

      cubit.setLoading();
      expect(cubit.state, const AsyncLoading<int>('Loading'));

      cubit.setLoading(message: 'Saving', progress: 0.5);
      expect(cubit.state, const AsyncLoading<int>('Saving', 0.5));
    });

    test('setData sets AsyncData', () async {
      final TestFutureCubit<int> cubit = await _loaded();

      cubit.setData(2);

      expect(cubit.state, const AsyncData<int>(2));
    });

    test('setError sets an error that retries, and reports it', () async {
      final RecordingObserver observer = recordObserver();
      final TestFutureCubit<int> cubit = await _loaded();
      final StateError error = StateError('failed');

      cubit.setError(error, StackTrace.empty);

      final AsyncError<int> state = cubit.state as AsyncError<int>;
      expect(state.error, same(error));
      expect(cubit.errors, [error]);
      expect(observer.errors, [error]);

      cubit.load = () async => 3;
      state.onRetry!();
      await pumpEventQueue();

      expect(cubit.builds, 2);
      expect(cubit.state, const AsyncData<int>(3));
    });

    test('setError reports the same error every time', () async {
      final TestFutureCubit<int> cubit = await _loaded();
      final StateError error = StateError('failed');

      cubit
        ..setError(error, StackTrace.empty)
        ..setError(error, StackTrace.empty);

      expect(cubit.errors, [error, error]);
    });

    test('do nothing once the Cubit is closed', () async {
      final TestFutureCubit<int> cubit = await _loaded();
      await cubit.close();

      cubit
        ..setInitial()
        ..setLoading()
        ..setData(1)
        ..setError(StateError('failed'), StackTrace.empty);

      expect(cubit.state, const AsyncData<int>(0));
      expect(cubit.errors, isEmpty);
    });
  });

  group('emit', () {
    test('sets the state', () async {
      final TestFutureCubit<int> cubit = await _loaded();
      final List<AsyncState<int>> states = [];
      cubit.subscribe(states.add);

      cubit.emit(const AsyncData(5));
      await pumpEventQueue();

      expect(states, const [AsyncData<int>(5)]);
    });

    test('an error state set directly is not reported', () async {
      final TestFutureCubit<int> cubit = await _loaded();

      cubit.emit(AsyncError(StateError('set'), StackTrace.empty));

      expect(cubit.state.isError, isTrue);
      expect(cubit.errors, isEmpty);
    });

    test('shows cached data from inside the build', () async {
      final Completer<int> result = Completer();
      late final TestFutureCubit<int> cubit;
      cubit = TestFutureCubit(() {
        cubit.emit(const AsyncData(1));
        return result.future;
      });
      addTearDown(cubit.close);
      await pumpEventQueue();

      expect(cubit.state, const AsyncData<int>(1));

      result.complete(2);
      await pumpEventQueue();

      expect(cubit.state, const AsyncData<int>(2));
    });

    test('is ignored inside an outdated build', () async {
      final Completer<void> gate = Completer();
      late final TestFutureCubit<int> cubit;
      cubit = TestFutureCubit(() async {
        if (cubit.builds == 1) {
          await gate.future;
          cubit
            ..emit(const AsyncData(-1))
            ..setData(-2)
            ..setError(StateError('outdated'), StackTrace.empty);
        }
        return cubit.builds;
      });
      addTearDown(cubit.close);
      await pumpEventQueue();

      await cubit.rebuild();
      gate.complete();
      await pumpEventQueue();

      expect(cubit.state, const AsyncData<int>(2));
      expect(cubit.errors, isEmpty);
    });

    test('is ignored there, even for a state that failed before', () async {
      const AsyncState<int> state = AsyncData(-1);
      final Completer<void> gate = Completer();
      late final _StrictCubit cubit;
      cubit = _StrictCubit(() async {
        if (cubit.builds == 1) {
          await gate.future;
          cubit.emit(state);
        }
        return cubit.builds;
      });
      addTearDown(cubit.close);
      await pumpEventQueue();
      await cubit.rebuild();

      cubit.isStrict = true;
      expect(() => cubit.emit(state), throwsStateError);
      cubit.isStrict = false;
      gate.complete();
      await pumpEventQueue();

      expect(cubit.state, const AsyncData<int>(2));
    });

    test('throws once the Cubit is closed, like in every Cubit', () async {
      final TestFutureCubit<int> cubit = await _loaded();
      await cubit.close();

      expect(() => cubit.emit(const AsyncData(1)), throwsStateError);
      expect(cubit.state, const AsyncData<int>(0));
    });

    test('is still ignored inside a build once the Cubit is closed', () async {
      final Completer<void> gate = Completer();
      bool isDone = false;
      late final TestFutureCubit<int> cubit;
      cubit = TestFutureCubit(() async {
        // Not awaited, so nothing would catch an error of it.
        unawaited(
          gate.future.then((_) {
            cubit.emit(const AsyncData(-1));
            isDone = true;
          }),
        );
        return 1;
      });
      await pumpEventQueue();

      final List<Object> uncaught = await runCatchingUncaught(() async {
        await cubit.close();
        gate.complete();
        await pumpEventQueue();
      });

      expect(isDone, isTrue);
      expect(uncaught, isEmpty);
      expect(cubit.state, const AsyncData<int>(1));
    });

    test('mixins that override it see every state once', () async {
      final _LoggedCubit cubit = _LoggedCubit(() async => 1);
      addTearDown(cubit.close);
      await pumpEventQueue();

      cubit.setData(2);
      await cubit.rebuild();

      expect(cubit.emitted, const [
        AsyncData<int>(1),
        AsyncData<int>(2),
        AsyncLoading<int>(),
        AsyncData<int>(1),
      ]);
    });

    test('mixins that override it can replace every state', () async {
      final _LoggedCubit cubit = _LoggedCubit(() async => 1)
        ..replace = (state) => state.mapData((data) => data * 10);
      addTearDown(cubit.close);
      final List<AsyncState<int>> states = [];
      cubit.subscribe(states.add);
      await pumpEventQueue();

      cubit.setData(2);
      await pumpEventQueue();

      expect(states, const [AsyncData<int>(10), AsyncData<int>(20)]);
    });

    test('a state set while another one is applied is not lost', () async {
      final _ReactingCubit cubit = _ReactingCubit(() async => 1);
      addTearDown(cubit.close);
      final List<AsyncState<int>> states = [];
      cubit.subscribe(states.add);
      await pumpEventQueue();

      // Bloc applies the state of onChange first.
      expect(states, const [AsyncData<int>(100), AsyncData<int>(1)]);

      states.clear();
      cubit.setData(2);
      await pumpEventQueue();

      expect(states, const [AsyncData<int>(2)]);
    });
  });

  group('token', () {
    test('stays current until the next build operation', () async {
      final TestFutureCubit<int> cubit = await _loaded();

      expect(cubit.token().isOutdated, isFalse);
    });

    test('is outdated by every call that reloads or stops the '
        'Cubit', () async {
      final TestFutureCubit<int> cubit = await _loaded();

      final AsyncTaskToken beforeRefresh = cubit.token();
      await cubit.refresh();
      final AsyncTaskToken beforeRebuild = cubit.token();
      await cubit.rebuild();
      final AsyncTaskToken beforeInvalidate = cubit.token();
      await cubit.invalidate();
      final AsyncTaskToken beforeStop = cubit.token();
      cubit.stopBuild();
      final AsyncTaskToken beforeClose = cubit.token();
      await cubit.close();

      expect(beforeRefresh.isOutdated, isTrue);
      expect(beforeRebuild.isOutdated, isTrue);
      expect(beforeInvalidate.isOutdated, isTrue);
      expect(beforeStop.isOutdated, isTrue);
      expect(beforeClose.isOutdated, isTrue);
    });
  });

  group('whenOutdated', () {
    test('completes when a running build is replaced', () async {
      final Completer<int> result = Completer();
      bool isCancelled = false;
      late final TestFutureCubit<int> cubit;
      cubit = TestFutureCubit(() {
        if (cubit.builds > 1) return Future.value(2);

        cubit.whenOutdated.then((_) => isCancelled = true);
        return result.future;
      });
      addTearDown(cubit.close);
      await pumpEventQueue();
      expect(isCancelled, isFalse);

      await cubit.rebuild();

      expect(isCancelled, isTrue);
      expect(cubit.state, const AsyncData<int>(2));
    });

    test('completes when the Cubit closes', () async {
      bool isCancelled = false;
      late final TestFutureCubit<int> cubit;
      cubit = TestFutureCubit(() {
        cubit.whenOutdated.then((_) => isCancelled = true);
        return Completer<int>().future;
      });
      await pumpEventQueue();

      await cubit.close();

      expect(isCancelled, isTrue);
    });

    test('throws outside the build', () async {
      final TestFutureCubit<int> cubit = await _loaded();

      expect(() => cubit.whenOutdated, throwsStateError);
    });
  });
}
