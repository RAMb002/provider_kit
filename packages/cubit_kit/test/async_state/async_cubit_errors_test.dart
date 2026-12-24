import 'dart:async';

import 'package:cubit_kit/cubit_kit.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/recording_observer.dart';
import '../helpers/test_cubits.dart';
import '../helpers/uncaught_errors.dart';

class _ThrowingHookCubit extends TestFutureCubit<int> {
  _ThrowingHookCubit(super.load);

  @override
  void onError(Object error, StackTrace stackTrace) {
    super.onError(error, stackTrace);
    throw StateError('hook failed');
  }
}

void main() {
  late RecordingObserver observer;
  late StateError error;

  setUp(() {
    observer = recordObserver();
    error = StateError('failed');
  });

  group('FutureCubit', () {
    test('a failure without data becomes an error that retries', () async {
      final TestFutureCubit<int> cubit = TestFutureCubit(
        () async => throw error,
      );
      addTearDown(cubit.close);
      await pumpEventQueue();

      final AsyncError<int> state = cubit.state as AsyncError<int>;
      expect(state.error, same(error));
      expect(cubit.errors, [error]);
      expect(observer.errors, [error]);

      cubit.load = () async => 1;
      state.onRetry!();
      await pumpEventQueue();

      expect(cubit.state, const AsyncData<int>(1));
    });

    test('a failure with data keeps the data, and is reported', () async {
      final TestFutureCubit<int> cubit = TestFutureCubit(() async => 1);
      addTearDown(cubit.close);
      await pumpEventQueue();
      cubit.load = () async => throw error;

      await expectLater(cubit.refresh(), throwsA(same(error)));

      expect(cubit.state, const AsyncData<int>(1));
      expect(cubit.errors, [error]);
      expect(observer.errors, [error]);
    });

    test('an error state that the build sets itself is kept', () async {
      void signIn() {}
      late final TestFutureCubit<int> cubit;
      cubit = TestFutureCubit(() async {
        cubit.emit(AsyncError(error, StackTrace.empty, onRetry: signIn));
        throw error;
      }, initialState: const AsyncData(1));
      addTearDown(cubit.close);

      await pumpEventQueue();

      final AsyncError<int> state = cubit.state as AsyncError<int>;
      expect(state.onRetry, same(signIn));
      expect(cubit.errors, [error]);
      expect(observer.errors, [error]);
    });

    test('a refresh of an error shows loading, then the new error', () async {
      final TestFutureCubit<int> cubit = TestFutureCubit(
        () async => throw error,
        loadingMessage: 'Loading',
      );
      addTearDown(cubit.close);
      await pumpEventQueue();
      final List<AsyncState<int>> states = [];
      cubit.subscribe(states.add);

      await expectLater(cubit.refresh(), throwsA(same(error)));
      await pumpEventQueue();

      expect(states.first, const AsyncLoading<int>('Loading'));
      expect(states.last.isError, isTrue);
      expect(states, hasLength(2));
      expect(cubit.errors, [error, error]);
    });

    test('a failure that nobody awaits is not an uncaught error', () async {
      final List<Object> uncaught = await runCatchingUncaught(() async {
        final TestFutureCubit<int> cubit = TestFutureCubit(
          () async => throw error,
        );
        await pumpEventQueue();
        cubit.refresh();
        await pumpEventQueue();
        cubit.rebuild();
        await pumpEventQueue();
        await cubit.close();
      });

      expect(uncaught, isEmpty);
      expect(observer.errors, [error, error, error]);
    });

    test(
      'an error of onError itself is uncaught, and keeps the state',
      () async {
        late final _ThrowingHookCubit cubit;

        final List<Object> uncaught = await runCatchingUncaught(() async {
          cubit = _ThrowingHookCubit(() async => throw error);
          await pumpEventQueue();
        });
        addTearDown(cubit.close);

        expect(cubit.state.isError, isTrue);
        expect(
          uncaught.single,
          isA<StateError>().having(
            (error) => error.message,
            'message',
            'hook failed',
          ),
        );
      },
    );
  });

  group('StreamCubit', () {
    test('an error before data becomes the error state', () async {
      final TestStreamCubit<int> cubit = TestStreamCubit(
        () => Stream.error(error),
      );
      addTearDown(cubit.close);
      await pumpEventQueue();

      expect((cubit.state as AsyncError<int>).error, same(error));
      expect(cubit.errors, [error]);
      expect(observer.errors, [error]);
    });

    test('an error after data keeps the data, and is reported', () async {
      final StreamController<int> events = StreamController();
      addTearDown(events.close);
      final TestStreamCubit<int> cubit = TestStreamCubit(() => events.stream);
      addTearDown(cubit.close);
      await pumpEventQueue();

      events
        ..add(1)
        ..addError(error)
        ..add(2);
      await pumpEventQueue();

      expect(cubit.state, const AsyncData<int>(2));
      expect(cubit.errors, [error]);
      expect(observer.errors, [error]);
    });

    test('a failing build becomes the error state', () async {
      final TestStreamCubit<int> cubit = TestStreamCubit(() => throw error);
      addTearDown(cubit.close);
      await pumpEventQueue();

      expect((cubit.state as AsyncError<int>).error, same(error));
      expect(cubit.errors, [error]);
    });
  });
}
