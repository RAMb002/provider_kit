import 'package:change_notifier_kit/change_notifier_kit.dart';
import 'package:flutter_test/flutter_test.dart';

class TestExCachedProvider extends FutureNotifier<List<String>>
    with ExViewStateCacheMixin<List<String>> {
  List<String>? dataToReturn;
  Exception? exceptionToThrow;

  TestExCachedProvider({
    this.dataToReturn = const ['Item A', 'Item B'],
    this.exceptionToThrow,
    super.initialState,
    super.enableEmptyState,
  });

  @override
  Future<List<String>> build() async {
    if (exceptionToThrow != null) {
      throw exceptionToThrow!;
    }
    return dataToReturn ?? [];
  }
}

// -----------------------------------------------------------------------------
// Test Suite
// -----------------------------------------------------------------------------
void main() {
  group(
    'ExViewStateCacheMixin with FutureNotifier Tests (Previous State Cache)',
    () {
      late TestExCachedProvider provider;

      tearDown(() {
        try {
          provider.dispose();
        } catch (_) {}
      });

      test(
        'caches InitialState when transitioning away from InitialState',
        () async {
          provider = TestExCachedProvider(
            initialState: const InitialState<List<String>>(),
            dataToReturn: ['Apple'],
          );

          await pumpEventQueue();

          expect(provider.exInitialState, isA<InitialState<List<String>>>());
        },
      );

      test(
        'caches LoadingState when transitioning away to DataState',
        () async {
          provider = TestExCachedProvider(dataToReturn: ['Apple']);

          await pumpEventQueue();

          expect(provider.exLoadingState, isA<LoadingState<List<String>>>());
        },
      );

      test(
        'caches DataState and exDataStateObject when transitioning away to another state',
        () async {
          provider = TestExCachedProvider(dataToReturn: ['Apple', 'Banana']);

          await pumpEventQueue();

          final originalDataState = provider.state as DataState<List<String>>;

          // Explicitly transition away from DataState.
          provider.state = ErrorState<List<String>>(
            Exception('Transition to error state'),
            StackTrace.current,
          );

          expect(provider.state, isA<ErrorState<List<String>>>());
          expect(provider.exDataState, equals(originalDataState));
          expect(provider.exDataStateObject, equals(['Apple', 'Banana']));
        },
      );

      test(
        'caches EmptyState when transitioning away after empty fetch',
        () async {
          provider = TestExCachedProvider(dataToReturn: []);

          await pumpEventQueue();

          provider.dataToReturn = ['New Data'];
          final refreshFuture = provider.refresh();
          await pumpEventQueue();
          await refreshFuture;

          expect(provider.exEmptyState, isA<EmptyState<List<String>>>());
        },
      );

      test('caches ErrorState when transitioning away after error', () async {
        provider = TestExCachedProvider(
          exceptionToThrow: Exception('Initial error'),
        );

        await pumpEventQueue();

        provider.exceptionToThrow = null;
        provider.dataToReturn = ['Recovered Data'];
        final refreshFuture = provider.refresh();
        await pumpEventQueue();
        await refreshFuture;

        expect(provider.exErrorState, isA<ErrorState<List<String>>>());
      });

      test('clearCache purges all previous state references', () async {
        provider = TestExCachedProvider(dataToReturn: ['Data']);
        await pumpEventQueue();

        provider.state = ErrorState<List<String>>(
          Exception('Transition to error state'),
          StackTrace.current,
        );

        expect(provider.exDataState, isNotNull);

        expect(provider.exDataState, isNotNull);

        provider.clearCache();

        expect(provider.exInitialState, isNull);
        expect(provider.exLoadingState, isNull);
        expect(provider.exEmptyState, isNull);
        expect(provider.exErrorState, isNull);
        expect(provider.exDataState, isNull);
        expect(provider.exDataStateObject, isNull);
      });

      test(
        'dispose automatically purges cache in FutureNotifier lifecycle',
        () async {
          provider = TestExCachedProvider(dataToReturn: ['Data']);
          await pumpEventQueue();

          provider.state = ErrorState<List<String>>(
            Exception('Transition to error state'),
            StackTrace.current,
          );

          expect(provider.exDataState, isNotNull);

          provider.dispose();

          expect(provider.exInitialState, isNull);
          expect(provider.exLoadingState, isNull);
          expect(provider.exEmptyState, isNull);
          expect(provider.exErrorState, isNull);
          expect(provider.exDataState, isNull);
          expect(provider.exDataStateObject, isNull);
        },
      );
    },
  );
}
