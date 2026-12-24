// ignore_for_file: invalid_use_of_protected_member

import 'package:cubit_kit/cubit_kit.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/test_cubits.dart';

/// Does something of its own on every refresh.
mixin _CountsRefreshes<T> on AsyncCubit<T> {
  int refreshes = 0;

  @override
  Future<void> refresh() {
    refreshes++;
    return super.refresh();
  }
}

class _FutureCubit = TestFutureCubit<int> with _CountsRefreshes<int>;

class _StreamCubit = TestStreamCubit<int> with _CountsRefreshes<int>;

void main() {
  group('An overridden refresh', () {
    test('is used once by refresh, and still loads', () async {
      final _FutureCubit cubit = _FutureCubit(
        () async => 1,
        startInitialBuild: false,
      );
      addTearDown(cubit.close);

      await cubit.refresh();

      expect(cubit.refreshes, 1);
      expect(cubit.builds, 1);
      expect(cubit.state, const AsyncData<int>(1));
    });

    test('is not used by the initial build or rebuild', () async {
      final _FutureCubit cubit = _FutureCubit(() async => 1);
      addTearDown(cubit.close);
      await pumpEventQueue();

      await cubit.rebuild();
      cubit
        ..stopBuild()
        ..startBuild();
      await pumpEventQueue();

      expect(cubit.refreshes, 0);
      expect(cubit.builds, 3);
    });

    test('is used once by invalidate', () async {
      final _FutureCubit cubit = _FutureCubit(() async => 1);
      addTearDown(cubit.close);
      await pumpEventQueue();

      cubit.load = () async => 2;
      await cubit.invalidate();

      expect(cubit.refreshes, 1);
      expect(cubit.builds, 2);
      expect(cubit.state, const AsyncData<int>(2));
    });

    test('is used by the retry of a failed build', () async {
      final _FutureCubit cubit = _FutureCubit(
        () async => throw StateError('offline'),
      );
      addTearDown(cubit.close);
      await pumpEventQueue();

      cubit.load = () async => 1;
      (cubit.state as AsyncError<int>).onRetry!();
      await pumpEventQueue();

      expect(cubit.refreshes, 1);
      expect(cubit.state, const AsyncData<int>(1));
    });

    test('is used by the retry of setError', () async {
      final _FutureCubit cubit = _FutureCubit(() async => 1);
      addTearDown(cubit.close);
      await pumpEventQueue();

      cubit.setError(StateError('failed'), StackTrace.empty);
      (cubit.state as AsyncError<int>).onRetry!();
      await pumpEventQueue();

      expect(cubit.refreshes, 1);
      expect(cubit.state, const AsyncData<int>(1));
    });

    test('is used by ensureLoaded', () async {
      final _FutureCubit cubit = _FutureCubit(
        () async => 1,
        startInitialBuild: false,
      );
      addTearDown(cubit.close);

      expect(await cubit.ensureLoaded(), 1);
      expect(cubit.refreshes, 1);
      expect(cubit.builds, 1);
    });

    test('is used by the retry of a StreamCubit', () async {
      final _StreamCubit cubit = _StreamCubit(
        () => Stream.error(StateError('offline')),
      );
      addTearDown(cubit.close);
      await pumpEventQueue();

      cubit.open = () => Stream.value(1);
      (cubit.state as AsyncError<int>).onRetry!();
      await pumpEventQueue();

      expect(cubit.refreshes, 1);
      expect(cubit.state, const AsyncData<int>(1));
    });
  });
}
